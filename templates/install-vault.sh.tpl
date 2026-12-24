#! /bin/bash
set -Eeuo pipefail
trap 'log "ERROR" "Command failed at line $LINENO (exit $?)"' ERR

LOGFILE="/var/log/vault-cloud-init.log"
MAINTENANCE_LOGFILE="/var/log/vault-maintenance.log"
SYSTEMD_DIR="${systemd_dir}"

VAULT_DIR_CONFIG="${vault_dir_config}"
VAULT_DIR_TLS="${vault_dir_config}/tls"
VAULT_DIR_SEAL="${vault_dir_config}/seal"
VAULT_DIR_DATA="${vault_dir_home}/data"
VAULT_DIR_LICENSE="${vault_dir_home}/license"
VAULT_DIR_PLUGINS="${vault_dir_home}/plugins"
VAULT_DIR_LOGS="${vault_dir_logs}"
# Vault rotates its own log; logrotate handles the files directly in VAULT_DIR_LOGS, such as the audit log.
VAULT_DIR_SERVER_LOGS="${vault_dir_logs}/server"
VAULT_DIR_BIN="${vault_dir_bin}"
VAULT_USER="${vault_user_name}"
VAULT_GROUP="${vault_group_name}"
PRODUCT="vault"
VAULT_VERSION="${vault_version}"
VERSION=$VAULT_VERSION
REQUIRED_PACKAGES="unzip openssl jq curl"
ADDITIONAL_PACKAGES="${additional_package_names}"
METADATA_URL="http://api.metadata.cloud.ibm.com"
METADATA_VERSION="2025-08-26"
IAM_TOKEN_REQUEST="/etc/vault-iam-token-request"
SM_URL="https://${sm_instance_guid}.private.${sm_region}.secrets-manager.appdomain.cloud"

function log {
  local level="$1"
  local message="$2"
  local timestamp=$(date +"%Y-%m-%d %H:%M:%S")
  local log_entry="$timestamp [$level] - $message"

  echo "$log_entry" | tee -a "$LOGFILE"

}

function detect_architecture {
  local ARCHITECTURE=""
  local OS_ARCH_DETECTED=$(uname -m)

  case "$OS_ARCH_DETECTED" in
    "x86_64"*)
      ARCHITECTURE="linux_amd64"
      ;;
    *)
      # The IBM Key Protect PKCS #11 library is published for Linux amd64 only.
      log "ERROR" "Unsupported architecture detected: '$OS_ARCH_DETECTED'. "
      exit_script 1
      ;;
  esac

  echo "$ARCHITECTURE"

}

function detect_os_distro {
  local OS_DISTRO_NAME=$(grep "^NAME=" /etc/os-release | cut -d"\"" -f2)
  local OS_DISTRO_DETECTED

  case "$OS_DISTRO_NAME" in
    "Ubuntu"*)
      OS_DISTRO_DETECTED="ubuntu"
      ;;
    "Red Hat"*)
      OS_DISTRO_DETECTED="rhel"
      ;;
    *)
      log "ERROR" "'$OS_DISTRO_NAME' is not a supported Linux OS distro for Vault."
      exit_script 1
  esac

  echo "$OS_DISTRO_DETECTED"
}

function install_packages() {
  local os_distro="$1"

  if [[ "$os_distro" == "ubuntu" ]]; then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -y
    apt-get install -y $REQUIRED_PACKAGES gnupg%{ if vault_seal_type == "pkcs11" } libltdl7%{ endif } $ADDITIONAL_PACKAGES
  elif [[ "$os_distro" == "rhel" ]]; then
    dnf install -y $REQUIRED_PACKAGES gnupg2%{ if vault_seal_type == "pkcs11" } libtool-ltdl%{ endif } $ADDITIONAL_PACKAGES
  else
    log "ERROR" "Unable to determine package manager"
  fi
}

# configure_sshd refuses password logins, whatever the image's own setting. The first value sshd reads wins,
# so the file sorts before the image's and cloud-init's drop-ins.
function configure_sshd() {
  cat > /etc/ssh/sshd_config.d/00-key-only.conf <<EOF
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin prohibit-password
EOF
  chmod 0600 /etc/ssh/sshd_config.d/00-key-only.conf
  sshd -t
  systemctl reload-or-restart ssh 2>/dev/null || systemctl reload-or-restart sshd
}

# install_logs_agent installs the IBM Cloud Logs agent and sends this script's log and the files in the Vault
# log directory: Vault's own log and its audit log. Files only: the agent's journal input is not supported by
# IBM and stops the agent on RHEL 10. It runs before anything that can fail, so that a failed start is visible
# outside the node.
function install_logs_agent() {
  local os_distro="$1"
  local bucket="https://logs-router-agent-install-packages.s3.us.cloud-object-storage.appdomain.cloud"
  local package work_dir

  if [[ "$os_distro" == "ubuntu" ]]; then
    package="logs-router-agent-ubuntu$(. /etc/os-release && echo "$VERSION_ID" | cut -d. -f1)-${cloud_logs_agent_version}.deb"
  else
    # IBM publishes no package for RHEL 10; the RHEL 9 package is used.
    package="logs-router-agent-${cloud_logs_agent_version}.rpm"
  fi

  work_dir=$(mktemp -d)
  curl -sSL --fail --output-dir "$work_dir" -O "$bucket/$package" -O "$bucket/$package.sha256"
  (cd "$work_dir" && sha256sum -c "$package.sha256")
  if [[ "$os_distro" == "ubuntu" ]]; then
    apt-get install -y "$work_dir/$package"
  else
    # IBM does not sign the package, and dnf on RHEL 9 refuses an unsigned one. Its checksum was verified above.
    rpm -i "$work_dir/$package"
  fi
  rm -rf "$work_dir"

  # The agent's health endpoint listens on every address by default.
  sed -i 's/^\(  HTTP_Listen  *\).*/\1127.0.0.1/' /etc/fluent-bit/fluent-bit.conf

  cat > /etc/fluent-bit/inputs.conf <<EOF
[INPUT]
  Name              tail
  Tag               host.*
  Path              $LOGFILE,$MAINTENANCE_LOGFILE,$VAULT_DIR_LOGS/*.log,$VAULT_DIR_SERVER_LOGS/*.log
  Path_Key          file
  DB                /var/lib/fluent-bit/fluent-bit.DB
  Buffer_Chunk_Size 32KB
  Buffer_Max_Size   256KB
  Skip_Long_Lines   On
  Refresh_Interval  10
  Read_from_Head    On
  storage.type      filesystem
  storage.pause_on_chunks_overlimit on
EOF

  cat > /etc/fluent-bit/outputs.conf <<EOF
[OUTPUT]
  Name                logger-icl-output-plugin
  Id                  icl-output-plugin
  Match               *
  Retry_Limit         False
  Target_Host         ${cloud_logs_ingress_host}
  Target_Port         3443
  Target_Path         /logs/v1/singles
  Authentication_Mode IAMAPIKey
  IAM_Environment     PrivateProduction
  Logging_Level       info
EOF

  # The agent takes its API key from the environment. It is the node's key, copied from the token request.
  (
    umask 077
    {
      echo "APPLICATION_NAME=${friendly_name_prefix}-vault"
      echo "SUBSYSTEM_NAME=$NODE_NAME"
      sed -n 's/^data-urlencode = "apikey=\(.*\)"$/IAM_API_KEY=\1/p' "$IAM_TOKEN_REQUEST"
    } > /etc/fluent-bit/env.conf
  )

  systemctl daemon-reload
  systemctl enable fluent-bit
  systemctl restart fluent-bit
}

function scrape_vm_info {
  echo "[INFO] Scraping virtual machine information..."

  # https://cloud.ibm.com/docs/vpc?topic=vpc-imd-get-metadata
  local metadata_token
  metadata_token="$(curl -sS --fail -X PUT "$METADATA_URL/identity/v1/token?version=$METADATA_VERSION" -H "Metadata-Flavor: ibm" -d '{"expires_in": 300}' | jq -r .access_token)"
  curl -sS --fail --config - "$METADATA_URL/metadata/v1/instance?version=$METADATA_VERSION" > /run/vault-instance.json <<EOF
header = "Authorization: Bearer $metadata_token"
EOF
  curl -sS --fail --config - "$METADATA_URL/metadata/v1/instance/volume_attachments?version=$METADATA_VERSION" > /run/vault-volume-attachments.json <<EOF
header = "Authorization: Bearer $metadata_token"
EOF
  NODE_NAME="$(jq -r .name /run/vault-instance.json)"
  AVAILABILITY_ZONE="$(jq -r .zone.name /run/vault-instance.json)"
  PRIVATE_IP="$(hostname -I | awk '{print $1}')"

  echo "[INFO] Done scraping virtual machine information."
}

# user_create creates a dedicated linux user for Vault
function user_group_create {
  # Create the dedicated as a system group
  sudo groupadd --system $VAULT_GROUP

  # Create a dedicated user as a system user
  sudo useradd --system -m -d $VAULT_DIR_CONFIG -g $VAULT_GROUP $VAULT_USER
}

# directory_creates creates the necessary directories for Vault
function directory_create {
  # Define all directories needed as an array
  directories=( $VAULT_DIR_CONFIG $VAULT_DIR_DATA $VAULT_DIR_PLUGINS $VAULT_DIR_TLS $VAULT_DIR_SEAL $VAULT_DIR_LICENSE $VAULT_DIR_LOGS $VAULT_DIR_SERVER_LOGS )

  # Loop through each item in the array; create the directory and configure permissions
  for directory in "$${directories[@]}"; do
    mkdir -p $directory
    sudo chown $VAULT_USER:$VAULT_GROUP $directory
    sudo chmod 750 $directory
  done
}

function checksum_verify {
  local os_arch="$1"

  # https://www.hashicorp.com/en/trust/security
  # checksum_verify downloads the $$PRODUCT binary and verifies its integrity
  log "INFO" "Verifying the integrity of the $${PRODUCT} binary."
  export GNUPGHOME=./.gnupg
  log "INFO" "Importing HashiCorp GPG key."
  sudo curl -s https://www.hashicorp.com/.well-known/pgp-key.txt | gpg --import

  log "INFO" "Downloading $${PRODUCT} binary"
  sudo curl -Os https://releases.hashicorp.com/"$${PRODUCT}"/"$${VERSION}"/"$${PRODUCT}"_"$${VERSION}"_"$${OS_ARCH}".zip
  log "INFO" "Downloading Vault Enterprise binary checksum files"
  sudo curl -Os https://releases.hashicorp.com/"$${PRODUCT}"/"$${VERSION}"/"$${PRODUCT}"_"$${VERSION}"_SHA256SUMS
  log "INFO" "Downloading Vault Enterprise binary checksum signature file"
  sudo curl -Os https://releases.hashicorp.com/"$${PRODUCT}"/"$${VERSION}"/"$${PRODUCT}"_"$${VERSION}"_SHA256SUMS.sig
  log "INFO" "Verifying the signature file is untampered."
  gpg --verify "$${PRODUCT}"_"$${VERSION}"_SHA256SUMS.sig "$${PRODUCT}"_"$${VERSION}"_SHA256SUMS
  if [[ $? -ne 0 ]]; then
    log "ERROR" "Gpg verification failed for SHA256SUMS."
    exit_script 1
  fi
  if [ -x "$(command -v sha256sum)" ]; then
    log "INFO" "Using sha256sum to verify the checksum of the $${PRODUCT} binary."
    sha256sum -c "$${PRODUCT}"_"$${VERSION}"_SHA256SUMS --ignore-missing
  else
    log "INFO" "Using shasum to verify the checksum of the $${PRODUCT} binary."
    shasum -a 256 -c "$${PRODUCT}"_"$${VERSION}"_SHA256SUMS --ignore-missing
	fi
  if [[ $? -ne 0 ]]; then
    log "ERROR" "Checksum verification failed for the $${PRODUCT} binary."
    exit_script 1
  fi
  log "INFO" "Checksum verification passed for the $${PRODUCT} binary."

  log "INFO" "Removing the downloaded files to clean up"
  sudo rm -f "$${PRODUCT}"_"$${VERSION}"_SHA256SUMS "$${PRODUCT}"_"$${VERSION}"_SHA256SUMS.sig
}

# install_vault_binary downloads the Vault binary and puts it in dedicated bin directory
function install_vault_binary {
  local os_arch="$1"
  log "INFO" "Deploying Vault Enterprise binary to $VAULT_DIR_BIN unzip and set permissions"
  sudo unzip -o "$${PRODUCT}"_"$${VAULT_VERSION}"_"$${OS_ARCH}".zip  vault -d $VAULT_DIR_BIN
  sudo unzip -o "$${PRODUCT}"_"$${VAULT_VERSION}"_"$${OS_ARCH}".zip -x vault -d $VAULT_DIR_LICENSE
  sudo rm -f "$${PRODUCT}"_"$${VAULT_VERSION}"_"$${OS_ARCH}".zip

	# Set the permissions for the Vault binary
  sudo chmod 0755 $VAULT_DIR_BIN/vault
  sudo chown $VAULT_USER:$VAULT_GROUP $VAULT_DIR_BIN/vault

	# Create a symlink to the Vault binary in /usr/local/bin
  sudo ln -sf $VAULT_DIR_BIN/vault /usr/local/bin/vault

  log "INFO" "Vault binary installed successfully at $VAULT_DIR_BIN/vault"
}

function install_vault_plugins {
  %{ for p in vault_plugin_urls ~}
  sudo curl -s --output-dir $VAULT_DIR_PLUGINS -O ${p}
  sudo unzip -o $VAULT_DIR_PLUGINS/$(basename ${p}) -d $VAULT_DIR_PLUGINS
  rm $VAULT_DIR_PLUGINS/$(basename ${p})
  chown 0700 $VAULT_DIR_PLUGINS/$(basename ${p} | cut -d '_' -f 1)
  %{ endfor ~}

  chmod 0700 $VAULT_DIR_PLUGINS
  sudo chown -R $VAULT_USER:$VAULT_GROUP $VAULT_DIR_PLUGINS
}



# get_iam_token is the only place the node's IBM Cloud credential is used. Credentials and tokens are passed
# to curl on stdin so that they are not in its arguments.
function get_iam_token {
  (
    umask 077
    cat > "$IAM_TOKEN_REQUEST" <<EOF
header = "Content-Type: application/x-www-form-urlencoded"
data-urlencode = "grant_type=urn:ibm:params:oauth:grant-type:apikey"
data-urlencode = "apikey=${vault_node_api_key}"
EOF
  )
  curl -sS --fail -X POST "https://iam.cloud.ibm.com/identity/token" --config "$IAM_TOKEN_REQUEST" | jq -r .access_token
}

# retrieve_secret_from_sm writes one field of a Secrets Manager secret to an owner-only file. The value never
# sits in a shell variable.
function retrieve_secret_from_sm {
  local SECRET_ID="$1"
  local FIELD="$2"
  local DESTINATION_PATH="$3"

  if [[ -z "$SECRET_ID" ]]; then
    log "ERROR" "Secret ID cannot be empty. Exiting."
    exit_script 5
  fi

  log "INFO" "Retrieving '$FIELD' of secret '$SECRET_ID' from Secrets Manager."
  (
    umask 077
    curl -sS --fail -H "Accept: application/json" --config - "$SM_URL/api/v2/secrets/$SECRET_ID" <<EOF | jq -j --arg field "$FIELD" '.[$field] // empty' > "$DESTINATION_PATH"
header = "Authorization: Bearer $IAM_TOKEN"
EOF
  )
  sudo chown $VAULT_USER:$VAULT_GROUP $DESTINATION_PATH
  sudo chmod 400 $DESTINATION_PATH
}

# install_tls_refresh installs a daily timer that fetches the certificate again and reloads Vault when it
# has been renewed.
function install_tls_refresh {
  local SECRET_ID="$1"

  cat > /usr/local/sbin/vault-tls-refresh <<EOF
#!/bin/bash
set -euo pipefail
umask 077
work=\$(mktemp -d)
trap 'rm -rf "\$work"' EXIT

token=\$(curl -sS --fail -X POST "https://iam.cloud.ibm.com/identity/token" --config $IAM_TOKEN_REQUEST | jq -r .access_token)
curl -sS --fail -H "Accept: application/json" --config - "$SM_URL/api/v2/secrets/$SECRET_ID" > "\$work/secret.json" <<CURL
header = "Authorization: Bearer \$token"
CURL
jq -r '.certificate' "\$work/secret.json" > "\$work/cert.pem"
jq -r '.private_key' "\$work/secret.json" > "\$work/key.pem"

if cmp -s "\$work/cert.pem" "$VAULT_DIR_TLS/cert.pem"; then
  exit 0
fi
openssl x509 -in "\$work/cert.pem" -noout -checkend 86400
# A certificate that does not belong to the key would be served to no one's benefit; it is not installed.
[[ "\$(openssl x509 -in "\$work/cert.pem" -noout -pubkey | openssl sha256)" == "\$(openssl pkey -in "\$work/key.pem" -pubout | openssl sha256)" ]]
install -m 0400 -o $VAULT_USER -g $VAULT_GROUP "\$work/key.pem" "$VAULT_DIR_TLS/key.pem"
install -m 0400 -o $VAULT_USER -g $VAULT_GROUP "\$work/cert.pem" "$VAULT_DIR_TLS/cert.pem"
if systemctl is-active --quiet vault; then
  systemctl reload vault
fi
echo "Vault TLS certificate replaced."
EOF
  chmod 0700 /usr/local/sbin/vault-tls-refresh

  cat > "$SYSTEMD_DIR/vault-tls-refresh.service" <<EOF
[Unit]
Description=Fetch the Vault TLS certificate from Secrets Manager and reload Vault when it has changed

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/vault-tls-refresh
StandardOutput=append:$MAINTENANCE_LOGFILE
StandardError=append:$MAINTENANCE_LOGFILE
EOF
  cat > "$SYSTEMD_DIR/vault-tls-refresh.timer" <<EOF
[Unit]
Description=Daily check for a renewed Vault TLS certificate

[Timer]
OnCalendar=daily
RandomizedDelaySec=6h
Persistent=true

[Install]
WantedBy=timers.target
EOF
  systemctl daemon-reload
  systemctl enable --now vault-tls-refresh.timer
}

function retrieve_certs_from_sm {
  local SECRET_ID="$1"
  local PEM_PATH

  retrieve_secret_from_sm "$SECRET_ID" "certificate" "$VAULT_DIR_TLS/cert.pem"
  retrieve_secret_from_sm "$SECRET_ID" "private_key" "$VAULT_DIR_TLS/key.pem"
  retrieve_secret_from_sm "$SECRET_ID" "intermediate" "$VAULT_DIR_TLS/ca.pem"

  for PEM_PATH in "$VAULT_DIR_TLS/cert.pem" "$VAULT_DIR_TLS/key.pem"; do
    if ! grep -q "\-\-\-\-\-BEGIN " "$PEM_PATH"; then
      log "ERROR" "Certificate file '$PEM_PATH' does not appear to contain PEM-formatted data. Aborting."
      exit_script 7
    fi
  done

  retrieve_secret_from_sm "$SECRET_ID" "secret_type" /run/vault-tls-secret-type

  # A certificate ordered from a public authority is served with its chain and verified against the
  # system roots: its intermediates change at renewal.
  if [[ "$(cat /run/vault-tls-secret-type)" == "public_cert" ]]; then
    rm -f "$VAULT_DIR_TLS/ca.pem"
    install_tls_refresh "$SECRET_ID"
    /usr/local/sbin/vault-tls-refresh
    return
  fi
  rm -f "$IAM_TOKEN_REQUEST"

  # An imported certificate need not carry an intermediate.
  if [[ ! -s "$VAULT_DIR_TLS/ca.pem" ]]; then
    log "INFO" "The TLS secret has no intermediate. No CA bundle is written."
    rm -f "$VAULT_DIR_TLS/ca.pem"
  fi
}

# check_cert_algorithms logs the key algorithm, key size or curve, and signature algorithm of every
# certificate in a PEM file, and counts each one below CNSA 1.0 in TLS_FINDINGS. Only public
# certificate data is read.
function check_cert_algorithms {
  local PEM_PATH="$1"
  local LABEL="$2"
  local WORK_DIR CERT_FILE CERT_TEXT SUBJECT KEY_ALG KEY_BITS CURVE SIG_ALG
  local CERT_COUNT=0

  WORK_DIR=$(mktemp -d)
  awk -v dir="$WORK_DIR" '/-----BEGIN CERTIFICATE-----/ { n++; p = 1 } p { print > (dir "/cert-" n ".pem") } /-----END CERTIFICATE-----/ { p = 0 }' "$PEM_PATH"

  for CERT_FILE in "$WORK_DIR"/cert-*.pem; do
    [[ -e "$CERT_FILE" ]] || continue
    CERT_COUNT=$((CERT_COUNT + 1))
    CERT_TEXT="$CERT_FILE.txt"

    if ! openssl x509 -in "$CERT_FILE" -noout -text > "$CERT_TEXT" 2>/dev/null; then
      log "WARNING" "$LABEL: certificate $CERT_COUNT could not be parsed by openssl."
      TLS_FINDINGS=$((TLS_FINDINGS + 1))
      continue
    fi

    SUBJECT=$(openssl x509 -in "$CERT_FILE" -noout -subject)
    KEY_ALG=$(awk -F': ' '/Public Key Algorithm:/ && !f { print $2; f = 1 }' "$CERT_TEXT")
    KEY_BITS=$(awk -F'[()]' '/Public-Key:/ && !f { split($2, a, " "); print a[1]; f = 1 }' "$CERT_TEXT")
    CURVE=$(awk -F': ' '/ASN1 OID:/ && !f { print $2; f = 1 }' "$CERT_TEXT")
    SIG_ALG=$(awk -F': ' '/Signature Algorithm:/ && !f { print $2; f = 1 }' "$CERT_TEXT")
    log "INFO" "$LABEL: certificate $CERT_COUNT ($SUBJECT) key algorithm '$KEY_ALG', key size '$KEY_BITS', curve '$CURVE', signature algorithm '$SIG_ALG'."

    case "$KEY_ALG" in
      rsaEncryption|rsassaPss)
        if [[ ! "$KEY_BITS" =~ ^[0-9]+$ ]] || (( KEY_BITS < 3072 )); then
          log "WARNING" "$LABEL: certificate $CERT_COUNT uses an RSA key of $${KEY_BITS:-unknown} bits. CNSA 1.0 requires at least 3072 bits."
          TLS_FINDINGS=$((TLS_FINDINGS + 1))
        fi
        ;;
      id-ecPublicKey)
        if [[ "$CURVE" != "secp384r1" && "$CURVE" != "secp521r1" ]]; then
          log "WARNING" "$LABEL: certificate $CERT_COUNT uses EC curve '$CURVE'. CNSA 1.0 requires P-384 (secp384r1) or P-521 (secp521r1)."
          TLS_FINDINGS=$((TLS_FINDINGS + 1))
        fi
        ;;
      ED25519|ED448)
        log "WARNING" "$LABEL: certificate $CERT_COUNT uses an $KEY_ALG key. The NSA post-quantum advisory lists EdDSA for removal."
        TLS_FINDINGS=$((TLS_FINDINGS + 1))
        ;;
      *)
        log "INFO" "$LABEL: certificate $CERT_COUNT key algorithm '$KEY_ALG' is not evaluated by this check."
        ;;
    esac

    case "$${SIG_ALG,,}" in
      *sha1*|*md5*)
        log "WARNING" "$LABEL: certificate $CERT_COUNT is signed with '$SIG_ALG'. SHA-1 and MD5 signatures do not meet CNSA 1.0."
        TLS_FINDINGS=$((TLS_FINDINGS + 1))
        ;;
    esac
  done

  if [[ "$CERT_COUNT" -eq 0 ]]; then
    log "WARNING" "$LABEL: no PEM certificates found in '$PEM_PATH'."
    TLS_FINDINGS=$((TLS_FINDINGS + 1))
  fi

  rm -rf "$WORK_DIR"
}

# check_key_matches_cert compares SHA-256 digests of the certificate's public key and the public key
# derived from the private key. The private key itself is never printed.
function check_key_matches_cert {
  local CERT_PATH="$1"
  local KEY_PATH="$2"
  local CERT_PUB_DIGEST KEY_PUB_DIGEST

  if ! CERT_PUB_DIGEST=$(openssl x509 -in "$CERT_PATH" -noout -pubkey 2>/dev/null | openssl sha256) ||
    ! KEY_PUB_DIGEST=$(openssl pkey -in "$KEY_PATH" -passin pass: -pubout 2>/dev/null | openssl sha256); then
    log "WARNING" "Unable to compare the TLS private key with the TLS certificate."
    TLS_FINDINGS=$((TLS_FINDINGS + 1))
  elif [[ "$CERT_PUB_DIGEST" != "$KEY_PUB_DIGEST" ]]; then
    log "WARNING" "The TLS private key does not match the public key in the TLS certificate."
    TLS_FINDINGS=$((TLS_FINDINGS + 1))
  else
    log "INFO" "The TLS private key matches the TLS certificate."
  fi
}

# check_tls_material checks the TLS certificate, its chain and the CA bundle against CNSA 1.0 key and
# signature requirements. Findings are logged as warnings, or stop the script before Vault starts when
# vault_tls_enforce_strong_keys is true.
function check_tls_material {
  TLS_FINDINGS=0

  if [[ -z "$(command -v openssl)" ]]; then
    log "WARNING" "openssl is not installed. Unable to check TLS certificate algorithms."
    TLS_FINDINGS=1
  else
    check_cert_algorithms "$VAULT_DIR_TLS/cert.pem" "TLS certificate"
    check_key_matches_cert "$VAULT_DIR_TLS/cert.pem" "$VAULT_DIR_TLS/key.pem"
    if [[ -s "$VAULT_DIR_TLS/ca.pem" ]]; then
      check_cert_algorithms "$VAULT_DIR_TLS/ca.pem" "CA bundle"
    fi
  fi

  if [[ "$TLS_FINDINGS" -eq 0 ]]; then
    log "INFO" "TLS certificate checks passed."
  else
%{ if vault_tls_enforce_strong_keys ~}
    log "ERROR" "TLS certificate checks found $TLS_FINDINGS issue(s) and vault_tls_enforce_strong_keys is true. Vault will not be started."
    exit_script 8
%{ else ~}
    log "WARNING" "TLS certificate checks found $TLS_FINDINGS issue(s). Set vault_tls_enforce_strong_keys = true to stop startup on these findings."
%{ endif ~}
  fi
}

function fetch_vault_license {
  retrieve_secret_from_sm "${sm_secret_ids.license}" "payload" "$VAULT_DIR_LICENSE/license.hclic"
}

%{ if vault_seal_type == "pkcs11" ~}
# https://github.com/IBM-Cloud/key-protect-pkcs11
function install_pkcs11_library {
  local release_url="https://github.com/IBM-Cloud/key-protect-pkcs11/releases/download/v${vault_seal_pkcs11_library_version}"
  local work_dir library signature

  work_dir=$(mktemp -d)
  export GNUPGHOME="$work_dir/.gnupg"
  mkdir -m 700 "$GNUPGHOME"

  log "INFO" "Downloading the IBM Key Protect PKCS #11 library"
  curl -sSL --fail --output-dir "$work_dir" -O "$release_url/libpkcs11-kms-linux-amd64.zip"
  curl -sSL --fail --output-dir "$work_dir" -O "$release_url/pubkey.asc"
  unzip -q "$work_dir/libpkcs11-kms-linux-amd64.zip" -d "$work_dir"
  library=$(find "$work_dir" -name libpkcs11-kms.so)
  signature=$(find "$work_dir" -name libpkcs11-kms.so.sig)

  gpg --batch --import "$work_dir/pubkey.asc"
  # The fingerprint IBM publishes in the library's README.
  if ! gpg --batch --status-fd 1 --verify "$signature" "$library" | grep -q "VALIDSIG B640FE800920AD9AEB69401C60557144A18B07BE"; then
    log "ERROR" "Signature verification failed for the PKCS #11 library."
    exit_script 1
  fi
  log "INFO" "Signature verification passed for the PKCS #11 library."

  sudo install -m 0755 -o $VAULT_USER -g $VAULT_GROUP "$library" "$VAULT_DIR_SEAL/libpkcs11-kms.so"
  rm -rf "$work_dir"
  unset GNUPGHOME
}

function generate_pkcs11_client_config {
  retrieve_secret_from_sm "${sm_secret_ids.seal_pin}" "payload" "$VAULT_DIR_SEAL/pin"
  retrieve_secret_from_sm "${sm_secret_ids.seal_api_key}" "payload" "$VAULT_DIR_SEAL/api-key"

  # The library fails to initialize (CKR_GENERAL_ERROR) when it cannot write its log, and an empty logpath is
  # a location the Vault user cannot write to.
  (
    umask 077
    cat > "$VAULT_DIR_SEAL/client.toml" <<EOF
[logging]
loglevel = "warn"
logpath = "$VAULT_DIR_LOGS/pkcs11.log"

[iam_profiles.so_user]
api_key = "$(cat "$VAULT_DIR_SEAL/api-key")"
endpoint = "https://iam.cloud.ibm.com"

[iam_profiles.normal_user]
api_key = "$(cat "$VAULT_DIR_SEAL/api-key")"
endpoint = "https://iam.cloud.ibm.com"

[iam_profiles.anon_user]
api_key = "$(cat "$VAULT_DIR_SEAL/api-key")"
endpoint = "https://iam.cloud.ibm.com"

[tls_profiles.tls_enabled]
enabled = true

[[slots]]
virtual_slot_id = 0
keystore_uuid = "${vault_seal_pkcs11_keystore_id}"
server_address = "${vault_seal_pkcs11_endpoint}"
so_user_iam_profile = "so_user"
norm_user_iam_profile = "normal_user"
anon_user_iam_profile = "anon_user"
tls_profile = "tls_enabled"
EOF
  )
  rm -f "$VAULT_DIR_SEAL/api-key"
  sudo chown $VAULT_USER:$VAULT_GROUP "$VAULT_DIR_SEAL/client.toml"
  sudo chmod 400 "$VAULT_DIR_SEAL/client.toml"
}
%{ endif ~}

function generate_vault_config {
  local LEADER_CA_CERT_FILE=""
  if [[ -s "$VAULT_DIR_TLS/ca.pem" ]]; then
    LEADER_CA_CERT_FILE="leader_ca_cert_file   = \"$VAULT_DIR_TLS/ca.pem\""
  fi

  sudo bash -c "cat > $VAULT_DIR_CONFIG/server.hcl" <<EOF
disable_mlock = ${vault_disable_mlock}
ui            = ${vault_enable_ui}

default_lease_ttl = "${vault_default_lease_ttl_duration}"
max_lease_ttl     = "${vault_max_lease_ttl_duration}"

listener "tcp" {
  address       = "[::]:${vault_port_api}"
  tls_cert_file = "$VAULT_DIR_TLS/cert.pem"
  tls_key_file  = "$VAULT_DIR_TLS/key.pem"

  tls_require_and_verify_client_cert = ${vault_tls_require_and_verify_client_cert}
  tls_disable_client_certs           = ${vault_tls_disable_client_certs}
  proxy_protocol_behavior            = "allow_authorized"
  proxy_protocol_authorized_addrs    = "${join(",", proxy_protocol_authorized_addrs)}"
%{ if vault_tls_min_version != "" ~}
  tls_min_version                    = "${vault_tls_min_version}"
%{ endif ~}
%{ if vault_tls_cipher_suites != "" ~}
  tls_cipher_suites                  = "${vault_tls_cipher_suites}"
%{ endif ~}
}

storage "raft" {
  path                   = "$VAULT_DIR_DATA"
  node_id                = "$NODE_NAME"
  performance_multiplier = ${vault_raft_performance_multiplier}

  autopilot_redundancy_zone = "$AVAILABILITY_ZONE"

%{ for host in retry_join_hosts ~}
  retry_join {
    leader_api_addr       = "https://${host}:${vault_port_api}"
    leader_tls_servername = "${vault_fqdn}"
    $LEADER_CA_CERT_FILE
  }
%{ endfor ~}
}

license_path = "$VAULT_DIR_LICENSE/license.hclic"

# Vault rotates this file at 100 MB or a day and keeps seven old files: at most 800 MB.
log_file             = "$VAULT_DIR_SERVER_LOGS/vault.log"
log_rotate_bytes     = 104857600
log_rotate_duration  = "24h"
log_rotate_max_files = 7

%{ if vault_seal_type == "pkcs11" ~}
seal "pkcs11" {
  lib            = "$VAULT_DIR_SEAL/libpkcs11-kms.so"
  slot           = "0"
  pin            = "file://$VAULT_DIR_SEAL/pin"
  key_label      = "vault-seal-key"
  hmac_key_label = "vault-seal-hmac"
  generate_key   = "true"
}
%{ endif ~}

api_addr      = "https://$PRIVATE_IP:${vault_port_api}"
cluster_addr  = "https://$PRIVATE_IP:${vault_port_cluster}"

plugin_directory = "$VAULT_DIR_PLUGINS"
%{ if length(vault_telemetry_config) > 0 ~}
telemetry {
%{ for key, value in vault_telemetry_config ~}
  ${key} = "${value}"
%{ endfor ~}
}
%{ endif ~}
EOF

  log "INFO" "Setting Vault server config file permissions and ownership"
  sudo chmod 600 $VAULT_DIR_CONFIG/server.hcl
  sudo chown $VAULT_USER:$VAULT_GROUP $VAULT_DIR_CONFIG/server.hcl
}

function generate_vault_systemd_unit_file {
  local kill_cmd=$(which kill)
  sudo bash -c "cat > $SYSTEMD_DIR/vault.service" <<EOF
[Unit]
Description="HashiCorp Vault - A tool for managing secrets"
Documentation=https://www.vaultproject.io/docs/
Requires=network-online.target
After=network-online.target
ConditionFileNotEmpty=$VAULT_DIR_CONFIG/server.hcl
StartLimitIntervalSec=60
StartLimitBurst=3

[Service]
User=$VAULT_USER
Group=$VAULT_GROUP
ProtectSystem=full
ProtectHome=read-only
PrivateTmp=yes
PrivateDevices=yes
SecureBits=keep-caps
AmbientCapabilities=CAP_IPC_LOCK
CapabilityBoundingSet=CAP_SYSLOG CAP_IPC_LOCK
NoNewPrivileges=yes
ExecStart=$VAULT_DIR_BIN/vault server -config=$VAULT_DIR_CONFIG/server.hcl
ExecReload=$${kill_cmd} --signal HUP \$MAINPID
KillMode=process
KillSignal=SIGINT
Restart=on-failure
RestartSec=5
TimeoutStopSec=30
LimitNOFILE=65536
LimitMEMLOCK=infinity

[Install]
WantedBy=multi-user.target
EOF

  sudo chmod 644 $SYSTEMD_DIR/vault.service

  mkdir /etc/systemd/system/vault.service.d
  bash -c "cat > /etc/systemd/system/vault.service.d/override.conf" <<EOF
[Service]
Environment="VAULT_ENABLE_FILE_PERMISSIONS_CHECK=true"
%{ if vault_seal_type == "pkcs11" ~}
Environment="IBM_PKCS11_GRPC_CLIENT_CFG_PATH=$VAULT_DIR_SEAL/client.toml"
%{ endif ~}
EOF
  chmod 0600 /etc/systemd/system/vault.service.d/override.conf
}

function generate_vault_logrotate {
  bash -c "cat > /etc/logrotate.d/vault" <<-EOF
  /var/log/vault/*.log {
    daily
    size 100M
    rotate 32
    dateext
    dateformat .%Y%m%d_%H%M%S
    missingok
    notifempty
    nocreate
    compress
    delaycompress
    sharedscripts
    postrotate
      systemctl reload vault > /dev/null 2>&1 || true
    endscript
  }
EOF

  # The system runs logrotate once a day, so a busy day could write far past the size limit to the audit
  # volume, and Vault stops serving when it cannot write its audit log. This checks the size every hour.
  cat > "$SYSTEMD_DIR/vault-logrotate.service" <<EOF
[Unit]
Description=Rotate the Vault audit log when it has reached its size limit

[Service]
Type=oneshot
ExecStart=/usr/sbin/logrotate --state /var/lib/logrotate/vault.status /etc/logrotate.d/vault
StandardOutput=append:$MAINTENANCE_LOGFILE
StandardError=append:$MAINTENANCE_LOGFILE
EOF
  cat > "$SYSTEMD_DIR/vault-logrotate.timer" <<EOF
[Unit]
Description=Hourly check of the Vault audit log's size

[Timer]
OnCalendar=hourly
Persistent=true

[Install]
WantedBy=timers.target
EOF
  systemctl daemon-reload
  systemctl enable --now vault-logrotate.timer
}

function start_enable_vault {
  sudo systemctl daemon-reload
  sudo systemctl enable vault
  sudo systemctl start vault
}

function configure_vault_cli {
  sudo bash -c "cat > /etc/profile.d/99-vault-cli-config.sh" <<EOF
export VAULT_ADDR=https://127.0.0.1:${vault_port_api}
export VAULT_TLS_SERVER_NAME="${vault_fqdn}"
if [ -r "$VAULT_DIR_TLS/ca.pem" ]; then
  export VAULT_CACERT="$VAULT_DIR_TLS/ca.pem"
fi
complete -C $VAULT_DIR_BIN/vault vault
EOF
}

function exit_script {
  if [[ "$1" == 0 ]]; then
    log "INFO" "Vault custom_data script finished successfully!"
  else
    log "ERROR" "Vault custom_data script finished with error code $1."
  fi

  exit "$1"
}

function prepare_disk() {
  local attachment_name="$1"
  log "DEBUG" "prepare_disk - attachment_name; $${attachment_name}"

  local device_mountpoint="$2"
  log "DEBUG" "prepare_disk - device_mountpoint; $${device_mountpoint}"

  local device_label="$3"
  log "DEBUG" "prepare_disk - device_label; $${device_label}"

  # Volumes are named <attachment_name>-<prefix>-<n>, and the guest sees the first 20 characters of the
  # attachment's device ID.
  local attachment_device_id=$(jq -r --arg name "$${attachment_name}-" '.volume_attachments[] | select(.volume.name | startswith($name)) | .device.id // empty' /run/vault-volume-attachments.json)
  if [[ -z "$${attachment_device_id}" ]]; then
    log "ERROR" "No volume attachment found for $${attachment_name}"
    exit_script 1
  fi

  local device_path="/dev/disk/by-id/virtio-$${attachment_device_id:0:20}"
  local attempts=0
  until [[ -b "$${device_path}" ]]; do
    attempts=$((attempts + 1))
    if (( attempts > 30 )); then
      log "ERROR" "Device $${device_path} for $${attachment_name} did not appear"
      exit_script 1
    fi
    sleep 2
  done
  local device_id=$(readlink -f $${device_path})
  log "DEBUG" "prepare_disk - device_id; $${device_id}"

  mkdir -p $device_mountpoint

  # The volumes outlive the instance. A volume that already holds a file system keeps it.
  if [[ -z "$(blkid -o value -s TYPE $${device_id} || true)" ]]; then
    # exclude quotes on device_label or formatting will fail
    mkfs.ext4 -m 0 -E lazy_itable_init=0,lazy_journal_init=0 -L $device_label $${device_id}
  fi

  echo "LABEL=$device_label $device_mountpoint ext4 defaults 0 2" >> /etc/fstab

  mount -a
}

main() {
  log "INFO" "Beginning custom_data script."
	OS_ARCH=$(detect_architecture)
	log "INFO" "Detected system architecture is '$OS_ARCH'."
  OS_DISTRO=$(detect_os_distro)
  log "INFO" "Detected OS distro is '$OS_DISTRO'."

  log "INFO" "Refusing password logins over SSH"
  configure_sshd

  log "INFO" "Installing $REQUIRED_PACKAGES $ADDITIONAL_PACKAGES"
  install_packages "$OS_DISTRO"

  log "INFO" "Scraping VM metadata required for Vault configuration"
  scrape_vm_info

  log "INFO" "Requesting an IAM token"
  IAM_TOKEN="$(get_iam_token)"

  log "INFO" "Installing the IBM Cloud Logs agent"
  install_logs_agent "$OS_DISTRO"

  log "INFO" "Preparing Vault data disk"
  prepare_disk "vault-data" "${vault_dir_home}" "vault-data"

  log "INFO" "Preparing Vault audit logs disk"
  prepare_disk "vault-audit" "${vault_dir_logs}" "vault-audit"

  log "INFO" "Creating Vault system user and group"
  user_group_create

  log "INFO" "Creating directories for Vault config and data"
  directory_create

  # A volume kept from an earlier instance carries that instance's numeric owner.
  chown -R $VAULT_USER:$VAULT_GROUP "${vault_dir_home}" "${vault_dir_logs}"

  log "INFO" "Verifying checksum function"
  checksum_verify $OS_ARCH

  log "INFO" "Installing Vault"
  install_vault_binary $OS_ARCH

  log "INFO" "Installing Vault plugins"
  install_vault_plugins

  log "INFO" "Retrieving Vault license file from Secrets Manager"
  fetch_vault_license

  log "INFO" "Retrieving Vault API TLS certificates from Secrets Manager"
  retrieve_certs_from_sm "${sm_secret_ids.tls}"

  log "INFO" "Checking TLS certificate and key algorithms"
  check_tls_material

%{ if vault_seal_type == "pkcs11" ~}
  log "INFO" "Installing the PKCS #11 library for the Vault seal"
  install_pkcs11_library

  log "INFO" "Generating the PKCS #11 client configuration file"
  generate_pkcs11_client_config

%{ endif ~}
  log "INFO" "Generating Vault server configuration file"
  generate_vault_config

  log "INFO" "Generating Vault systemd unit file and overrides.conf"
  generate_vault_systemd_unit_file

  log "INFO" "Generating audit log rotation script"
  generate_vault_logrotate

  log "INFO" "Starting Vault"
  start_enable_vault

  log "INFO" "Configuring Vault CLI"
  configure_vault_cli

  exit_script 0
}

main "$@"
