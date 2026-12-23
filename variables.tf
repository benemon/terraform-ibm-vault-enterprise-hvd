# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

#-----------------------------------------------------------------------------------
# Common
#-----------------------------------------------------------------------------------
variable "friendly_name_prefix" {
  type        = string
  description = "Name prefix to use when naming cloud resources"
  default     = "vault"
}

variable "resource_tags" {
  type        = list(string)
  description = "A list of tags to assign to all resources that accept them. IBM Cloud stores tags in lowercase."
  default     = []

  validation {
    condition     = alltrue([for tag in var.resource_tags : tag == lower(tag)])
    error_message = "Tags must be lowercase."
  }
}

variable "resource_group_id" {
  type        = string
  description = "(required) The ID of the resource group to create resources in"
  nullable    = false
}

variable "vault_fqdn" {
  type        = string
  description = "Fully qualified domain name to use for joining peer nodes and optionally DNS"
  nullable    = false
}

#------------------------------------------------------------------------------
# prereqs
#------------------------------------------------------------------------------
variable "sm_vault_license_crn" {
  type        = string
  description = "The CRN of the license secret in IBM Cloud Secrets Manager. Must be a Secrets Manager secret CRN (`crn:v1:bluemix:public:secrets-manager:<region>:a/<account-id>:<instance-guid>:secret:<secret-id>`)."
  nullable    = false

  validation {
    condition     = can(regex("^crn:v1:[a-z0-9-]+:[a-z0-9-]+:secrets-manager:[a-z0-9-]+:a/[0-9a-f]+:[0-9a-f-]+:secret:[0-9a-f-]+$", var.sm_vault_license_crn))
    error_message = "Value must be an IBM Cloud Secrets Manager secret CRN, not the secret value."
  }
}

variable "sm_vault_tls_crn" {
  type        = string
  description = "(required) The CRN of the imported certificate secret in IBM Cloud Secrets Manager holding the signed TLS certificate, its private key and, as the intermediate, the CA bundle. Must be in the same Secrets Manager instance as `sm_vault_license_crn`."
  nullable    = false

  validation {
    condition     = can(regex("^crn:v1:[a-z0-9-]+:[a-z0-9-]+:secrets-manager:[a-z0-9-]+:a/[0-9a-f]+:[0-9a-f-]+:secret:[0-9a-f-]+$", var.sm_vault_tls_crn))
    error_message = "Value must be an IBM Cloud Secrets Manager secret CRN, not the secret value."
  }

  validation {
    condition     = try(split(":", var.sm_vault_tls_crn)[7] == split(":", var.sm_vault_license_crn)[7], true)
    error_message = "Value must be in the same Secrets Manager instance as `sm_vault_license_crn`."
  }
}

variable "sm_vault_secret_group_id" {
  type        = string
  description = "(required) The ID of the Secrets Manager secret group holding every secret this module is given. The Vault nodes are granted read access to this group only."
  nullable    = false
}

variable "vault_seal_pkcs11_keystore_id" {
  type        = string
  description = "The ID of the Key Protect Dedicated PKCS #11 keystore to use for Vault auto-unseal"
  default     = null
  nullable    = true

  validation {
    condition     = var.vault_seal_type != "pkcs11" || var.vault_seal_pkcs11_keystore_id != null
    error_message = "`vault_seal_pkcs11_keystore_id` must be set when `vault_seal_type` is `pkcs11`."
  }
}

variable "vault_seal_pkcs11_endpoint" {
  type        = string
  description = "The PKCS #11 endpoint, as host and port, of the Key Protect Dedicated instance holding the keystore"
  default     = null
  nullable    = true

  validation {
    condition     = var.vault_seal_type != "pkcs11" || var.vault_seal_pkcs11_endpoint != null
    error_message = "`vault_seal_pkcs11_endpoint` must be set when `vault_seal_type` is `pkcs11`."
  }
}

variable "sm_vault_seal_pin_crn" {
  type        = string
  description = "The CRN of the secret in IBM Cloud Secrets Manager holding the PIN of the keystore user. Must be in the same Secrets Manager instance as `sm_vault_license_crn`."
  default     = null
  nullable    = true

  validation {
    condition     = var.sm_vault_seal_pin_crn == null ? var.vault_seal_type != "pkcs11" : can(regex("^crn:v1:[a-z0-9-]+:[a-z0-9-]+:secrets-manager:[a-z0-9-]+:a/[0-9a-f]+:[0-9a-f-]+:secret:[0-9a-f-]+$", var.sm_vault_seal_pin_crn))
    error_message = "Value must be an IBM Cloud Secrets Manager secret CRN, not the secret value, and must be set when `vault_seal_type` is `pkcs11`."
  }

  validation {
    condition     = try(split(":", var.sm_vault_seal_pin_crn)[7] == split(":", var.sm_vault_license_crn)[7], true)
    error_message = "Value must be in the same Secrets Manager instance as `sm_vault_license_crn`."
  }
}

variable "sm_vault_seal_api_key_crn" {
  type        = string
  description = "The CRN of the secret in IBM Cloud Secrets Manager holding the API key the PKCS #11 library uses to reach the keystore. Must be in the same Secrets Manager instance as `sm_vault_license_crn`."
  default     = null
  nullable    = true

  validation {
    condition     = var.sm_vault_seal_api_key_crn == null ? var.vault_seal_type != "pkcs11" : can(regex("^crn:v1:[a-z0-9-]+:[a-z0-9-]+:secrets-manager:[a-z0-9-]+:a/[0-9a-f]+:[0-9a-f-]+:secret:[0-9a-f-]+$", var.sm_vault_seal_api_key_crn))
    error_message = "Value must be an IBM Cloud Secrets Manager secret CRN, not the secret value, and must be set when `vault_seal_type` is `pkcs11`."
  }

  validation {
    condition     = try(split(":", var.sm_vault_seal_api_key_crn)[7] == split(":", var.sm_vault_license_crn)[7], true)
    error_message = "Value must be in the same Secrets Manager instance as `sm_vault_license_crn`."
  }
}

variable "vault_seal_pkcs11_library_version" {
  type        = string
  description = "The release of the IBM Key Protect PKCS #11 library (`IBM-Cloud/key-protect-pkcs11`) to install"
  default     = "0.1.1"
}

#------------------------------------------------------------------------------
# Vault configuration settings
#------------------------------------------------------------------------------
variable "vault_version" {
  type        = string
  description = "The version of Vault to use. The `pkcs11` seal type needs an HSM build (`+ent.hsm`)."
  default     = "2.2.3+ent.hsm"

  validation {
    condition     = var.vault_seal_type != "pkcs11" || strcontains(var.vault_version, ".hsm")
    error_message = "`vault_version` must be an HSM build, such as `2.2.3+ent.hsm`, when `vault_seal_type` is `pkcs11`."
  }
}

variable "vault_disable_mlock" {
  type        = bool
  description = "Disable the server from executing the `mlock` syscall"
  default     = true
}

variable "vault_enable_ui" {
  type        = bool
  description = "Enable the Vault UI"
  default     = true
}

variable "vault_default_lease_ttl_duration" {
  type        = string
  description = "The default lease TTL expressed as a time duration in hours, minutes and/or seconds (e.g. `4h30m10s`)"
  default     = "1h"

  validation {
    condition     = can(regex("^([[:digit:]]+h)*([[:digit:]]+m)*([[:digit:]]+s)*$", var.vault_default_lease_ttl_duration))
    error_message = "Value must be a combination of hours (h), minutes (m) and/or seconds (s). e.g. `4h30m10s`"
  }
}

variable "vault_max_lease_ttl_duration" {
  type        = string
  description = "The max lease TTL expressed as a time duration in hours, minutes and/or seconds (e.g. `4h30m10s`)"
  default     = "768h"

  validation {
    condition     = can(regex("^([[:digit:]]+h)*([[:digit:]]+m)*([[:digit:]]+s)*$", var.vault_max_lease_ttl_duration))
    error_message = "Value must be a combination of hours (h), minutes (m) and/or seconds (s). e.g. `4h30m10s`"
  }
}

variable "vault_port_api" {
  type        = string
  description = "The port the Vault API will listen on"
  default     = "8200"
}

variable "vault_port_cluster" {
  type        = string
  description = "The port the Vault cluster port will listen on"
  default     = "8201"
}

variable "vault_telemetry_config" {
  type        = map(string)
  description = "Enable telemetry for Vault"
  default     = null

  validation {
    condition     = var.vault_telemetry_config == null || can(tomap(var.vault_telemetry_config))
    error_message = "Telemetry config must be provided as a map of key-value pairs."
  }
}

variable "vault_tls_disable_client_certs" {
  type        = bool
  description = "Disable client authentication for the Vault listener. Must be enabled when tls auth method is used."
  default     = true
}

variable "vault_tls_require_and_verify_client_cert" {
  type        = bool
  description = "Require a client to present a client certificate that validates against system CAs"
  default     = false

  validation {
    condition     = !(var.vault_tls_require_and_verify_client_cert && var.vault_tls_disable_client_certs)
    error_message = "Vault rejects a listener with both set: set `vault_tls_disable_client_certs` to `false` to require client certificates."
  }
}

variable "vault_tls_min_version" {
  type        = string
  description = "Minimum TLS version accepted by the Vault API listener. Valid values are `tls12` and `tls13`. Leave `null` to keep Vault's built-in default. `tls13` is required for hybrid post-quantum key exchange."
  default     = null

  validation {
    condition     = var.vault_tls_min_version == null ? true : contains(["tls12", "tls13"], var.vault_tls_min_version)
    error_message = "Value must be null, `tls12` or `tls13`."
  }
}

variable "vault_tls_cipher_suites" {
  type        = list(string)
  description = "TLS 1.2 cipher suites accepted by the Vault API listener. Leave `null` to keep Vault's built-in defaults. Has no effect on TLS 1.3 connections. The CNSA 1.0 suites are `TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384` and `TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384`."
  default     = null
}

variable "vault_tls_enforce_strong_keys" {
  type        = bool
  description = "Stop the startup script before Vault starts when the TLS certificate, its chain or the CA bundle uses an algorithm below CNSA 1.0 (RSA keys under 3072 bits, EC curves other than P-384 or P-521, Ed25519 or Ed448 keys, SHA-1 or MD5 signatures), or when the private key does not match the certificate. When `false`, these findings are logged as warnings only."
  default     = false
}

variable "vault_seal_type" {
  type        = string
  description = "The seal type to use for Vault. With `shamir`, auto-unseal is disabled: every node, including a node that is replaced or restarted, starts sealed and must be unsealed manually."
  default     = "pkcs11"

  validation {
    condition     = var.vault_seal_type == "shamir" || var.vault_seal_type == "pkcs11"
    error_message = "The seal type must be shamir or pkcs11."
  }
}

variable "vault_raft_performance_multiplier" {
  description = "Raft performance multiplier value. Defaults to 5, which is the default Vault value."
  type        = number
  default     = 5

  validation {
    condition     = var.vault_raft_performance_multiplier >= 1 && var.vault_raft_performance_multiplier <= 10
    error_message = "Raft performance multiplier must be an integer between 1 and 10."
  }

  validation {
    condition     = var.vault_raft_performance_multiplier == floor(var.vault_raft_performance_multiplier)
    error_message = "Raft performance multiplier must be an integer."
  }
}

#------------------------------------------------------------------------------
# System paths and settings
#------------------------------------------------------------------------------
variable "additional_package_names" {
  type        = set(string)
  description = "List of additional repository package names to install"
  default     = []
}

variable "vault_user_name" {
  type        = string
  description = "Name of system user to own Vault files and processes"
  default     = "vault"
}

variable "vault_group_name" {
  type        = string
  description = "Name of group to own Vault files and processes"
  default     = "vault"
}

variable "systemd_dir" {
  type        = string
  description = "Path to systemd directory for unit files"
  default     = "/lib/systemd/system"
}

variable "vault_dir_bin" {
  type        = string
  description = "The bin directory for the Vault binary"
  default     = "/usr/bin"
}

variable "vault_dir_config" {
  type        = string
  description = "The directory for Vault server configuration file(s)"
  default     = "/etc/vault.d"
}

variable "vault_dir_home" {
  type        = string
  description = "The home directory for the Vault system user"
  default     = "/opt/vault"
}

variable "vault_dir_logs" {
  type        = string
  description = "Path to hold Vault file audit device logs"
  default     = "/var/log/vault"
}

variable "vault_plugin_urls" {
  type        = list(string)
  default     = []
  description = "(optional list) List of Vault plugin fully qualified URLs (example [\"https://releases.hashicorp.com/terraform-provider-oraclepaas/1.5.3/terraform-provider-oraclepaas_1.5.3_linux_amd64.zip\"] for deployment to Vault plugins directory)"
}

#-----------------------------------------------------------------------------------
# Networking
#-----------------------------------------------------------------------------------
variable "net_vpc_id" {
  type        = string
  description = "(required) The VPC ID to host the cluster in"
  nullable    = false
}

variable "net_vault_subnet_ids" {
  type        = list(string)
  description = "(required) The subnet IDs in the VPC to host the Vault servers in, one for each zone. Nodes are placed in the subnets in turn."
  nullable    = false

  validation {
    condition     = length(var.net_vault_subnet_ids) > 0 && length(var.net_vault_subnet_ids) == length(distinct(var.net_vault_subnet_ids))
    error_message = "Value must list at least one subnet ID, with no duplicates."
  }
}

variable "net_lb_subnet_ids" {
  type        = list(string)
  description = "The subnet IDs in the VPC to host the load balancer in. Vault takes the client address from connections that arrive from these subnets, so use subnets that hold nothing but the load balancer."
  nullable    = false

  validation {
    condition     = length(var.net_lb_subnet_ids) > 0
    error_message = "Value must list at least one subnet ID."
  }

  validation {
    condition     = length(setintersection(var.net_lb_subnet_ids, var.net_vault_subnet_ids)) == 0
    error_message = "The load balancer subnets must not be Vault server subnets: Vault trusts the client address stated by any connection from them."
  }
}

variable "net_vault_security_group_id" {
  type        = string
  description = "ID of an existing security group for the Vault nodes, to which this module adds its rules. The prereqs module creates one. When `null`, the module creates the group."
  default     = null
}

variable "net_lb_security_group_id" {
  type        = string
  description = "ID of an existing security group for the Vault load balancer, to which this module adds its rules. The prereqs module creates one. When `null`, the module creates the group."
  default     = null
}

variable "net_ingress_ssh_cidr_blocks" {
  type        = list(string)
  description = "List of CIDR blocks to allow SSH access to Vault instances."
  default     = []
}

variable "net_ingress_ssh_security_group_ids" {
  type        = list(string)
  description = "List of security group IDs to allow SSH access to Vault instances."
  default     = []
}

variable "net_ingress_vault_cidr_blocks" {
  type        = list(string)
  description = "List of CIDR blocks to allow API access to Vault instances."
  default     = []
}

variable "net_ingress_vault_security_group_ids" {
  type        = list(string)
  description = "List of security group IDs to allow API access to Vault instances."
  default     = []
}

variable "net_ingress_lb_cidr_blocks" {
  type        = list(string)
  description = "List of CIDR blocks to allow API access to Vault via Load Balancer."
  default     = []
}

variable "net_ingress_lb_security_group_ids" {
  type        = list(string)
  description = "List of security group IDs to allow API access to Vault via Load Balancer."
  default     = []
}

variable "net_ingress_lb_cluster_cidr_blocks" {
  type        = list(string)
  description = "List of CIDR blocks to allow cluster port (8201) access to Vault via Load Balancer. Only used when enable_vault_cluster_port_listener is true. Required when the cluster port listener is enabled."
  default     = null
}

#-----------------------------------------------------------------------------------
# DNS Services
#-----------------------------------------------------------------------------------
variable "create_vault_dns_record" {
  type        = bool
  description = "Boolean to create a DNS Services CNAME record for `vault_fqdn` resolving to the Load Balancer DNS name. If `true`, `dns_services_instance_guid` and `dns_zone_id` are also required."
  default     = false
}

variable "dns_services_instance_guid" {
  type        = string
  description = "GUID of the DNS Services instance holding the private zone. Required if `create_vault_dns_record` is `true`."
  default     = null

  validation {
    condition     = var.create_vault_dns_record ? var.dns_services_instance_guid != null : true
    error_message = "Value must be set when `create_vault_dns_record` is `true`."
  }
}

variable "dns_zone_id" {
  type        = string
  description = "ID of the DNS Services private zone to create `vault_fqdn` in. The zone must have the VPC as a permitted network and `vault_fqdn` must be a name in it. Required if `create_vault_dns_record` is `true`."
  default     = null

  validation {
    condition     = var.create_vault_dns_record ? var.dns_zone_id != null : true
    error_message = "Value must be set when `create_vault_dns_record` is `true`."
  }
}

variable "create_vault_public_dns_record" {
  type        = bool
  description = "Boolean to create a Cloud Internet Services CNAME record for `vault_fqdn` resolving to the Load Balancer DNS name. If `true`, `cis_instance_crn` and `cis_domain_id` are also required."
  default     = false
}

variable "cis_instance_crn" {
  type        = string
  description = "CRN of the Cloud Internet Services instance holding the public domain. Required if `create_vault_public_dns_record` is `true`."
  default     = null

  validation {
    condition     = var.create_vault_public_dns_record ? var.cis_instance_crn != null : true
    error_message = "Value must be set when `create_vault_public_dns_record` is `true`."
  }
}

variable "cis_domain_id" {
  type        = string
  description = "ID of the Cloud Internet Services domain to create `vault_fqdn` in. `vault_fqdn` must be a name in it. Required if `create_vault_public_dns_record` is `true`."
  default     = null

  validation {
    condition     = var.create_vault_public_dns_record ? var.cis_domain_id != null : true
    error_message = "Value must be set when `create_vault_public_dns_record` is `true`."
  }
}

#-----------------------------------------------------------------------------------
# Compute
#-----------------------------------------------------------------------------------
variable "node_count" {
  type        = number
  description = "The number of nodes to create, spread evenly over `net_vault_subnet_ids`. Lowering it deletes the highest-numbered nodes and their volumes; take them out of the Raft cluster first."
  default     = 6

  validation {
    condition     = var.node_count > 0 && var.node_count % length(var.net_vault_subnet_ids) == 0
    error_message = "`node_count` must be a multiple of the number of subnets in `net_vault_subnet_ids`."
  }
}

variable "vm_profile" {
  type        = string
  description = "The machine type to use for the Vault nodes"
  default     = "bx2-2x8"
}

variable "placement_group_strategy" {
  type        = string
  description = "The placement group strategy to use for the Vault nodes. Valid values are `host_spread` and `power_spread`. A `power_spread` group holds at most 4 instances and a `host_spread` group at most 12."
  default     = "host_spread"

  validation {
    condition     = contains(["host_spread", "power_spread"], var.placement_group_strategy)
    error_message = "Valid values are `host_spread` and `power_spread`."
  }

  validation {
    condition     = var.node_count <= (var.placement_group_strategy == "power_spread" ? 4 : 12)
    error_message = "`node_count` must be at most 4 with `power_spread` and at most 12 with `host_spread`."
  }
}

variable "vm_os_distro" {
  type        = string
  description = "Distribution of the IBM stock image to look up for the Vault instances when `vm_image_id` is `null`. The newest image of the newest release is used."
  default     = "ubuntu"

  validation {
    condition     = contains(["ubuntu", "rhel"], var.vm_os_distro)
    error_message = "Value must be `ubuntu` or `rhel`."
  }
}

variable "vm_image_id" {
  type        = string
  description = "Image ID for the Vault instances, in place of the stock image looked up for `vm_os_distro`. Ubuntu and Red Hat Enterprise Linux on amd64 are supported."
  default     = null
}

variable "vm_boot_disk_configuration" {
  description = "The boot volume configuration to use for the Vault nodes"
  type = object(
    {
      volume_profile = string
      volume_size    = number
    }
  )
  default = {
    volume_profile = "general-purpose"
    volume_size    = 100
  }

  validation {
    condition     = var.vm_boot_disk_configuration.volume_size >= 100 && var.vm_boot_disk_configuration.volume_size <= 250
    error_message = "A boot volume is between 100 and 250 GB."
  }
}

variable "vm_vault_data_disk_configuration" {
  description = "The disk (block storage volume) configuration to use for the Vault nodes"
  type = object(
    {
      volume_profile = string
      volume_size    = number
      volume_iops    = number
    }
  )
  default = {
    volume_profile = "general-purpose"
    volume_size    = 100
    volume_iops    = null
  }
}

variable "vm_vault_audit_disk_configuration" {
  description = "The disk (block storage volume) configuration to use for the Vault nodes"
  type = object(
    {
      volume_profile = string
      volume_size    = number
    }
  )
  default = {
    volume_profile = "general-purpose"
    volume_size    = 50
  }
}

variable "vm_ssh_key_ids" {
  type        = list(string)
  description = "(required) The machine SSH key IDs to use for the cluster nodes"
  nullable    = false
}

variable "vm_volume_encryption_key_crn" {
  type        = string
  description = "The CRN of the Key Protect root key to encrypt the boot, data and audit volumes with. Leave null to use provider-managed encryption."
  default     = null
}

variable "custom_startup_script_template" {
  type        = string
  description = "Filename of a custom Vault Install script template to use in place of the built-in user_data script. The file must exist within a directory named './templates' in your current working directory."
  default     = null

  validation {
    condition     = var.custom_startup_script_template != null ? fileexists("${path.cwd}/templates/${var.custom_startup_script_template}") : true
    error_message = "File not found. Ensure the file exists within a directory named './templates' relative to your current working directory."
  }
}

#-----------------------------------------------------------------------------------
# Load Balancer variables
#-----------------------------------------------------------------------------------
variable "load_balancing_scheme" {
  type        = string
  description = "Type of load balancer to use (INTERNAL or EXTERNAL)"
  default     = "INTERNAL"

  validation {
    condition     = var.load_balancing_scheme == "INTERNAL" || var.load_balancing_scheme == "EXTERNAL"
    error_message = "The load balancing scheme must be INTERNAL or EXTERNAL."
  }
}

variable "health_check_interval" {
  type        = number
  description = "Approximate amount of time, in seconds, between health checks of an individual member. The range is 5-60."
  default     = 5

  validation {
    condition     = var.health_check_interval >= 5 && var.health_check_interval <= 60
    error_message = "The health check interval must be between 5 and 60."
  }
}

variable "health_check_timeout" {
  type        = number
  description = "Amount of time, in seconds, during which no response from a member means a failed health check. Must be less than `health_check_interval`."
  default     = 3

  validation {
    condition     = var.health_check_timeout >= 2 && var.health_check_timeout < var.health_check_interval
    error_message = "The health check timeout must be at least 2 and less than `health_check_interval`."
  }
}

variable "health_check_retries" {
  type        = number
  description = "Number of failed health checks in a row after which the load balancer stops sending traffic to a member. The range is 1-10."
  default     = 2

  validation {
    condition     = var.health_check_retries >= 1 && var.health_check_retries <= 10
    error_message = "The health check retries must be between 1 and 10."
  }
}

variable "stickiness_enabled" {
  type        = bool
  description = "Enable sticky sessions by client IP address for the load balancer."
  default     = true
}

variable "enable_vault_cluster_port_listener" {
  type        = bool
  description = "Enable Load Balancer listener on port 8201 (Vault cluster port). When enabled, creates an additional listener and pool for the cluster port."
  default     = false

  validation {
    condition     = !var.enable_vault_cluster_port_listener || var.net_ingress_lb_cluster_cidr_blocks != null
    error_message = "When enable_vault_cluster_port_listener is true, net_ingress_lb_cluster_cidr_blocks must be set."
  }
}

#-----------------------------------------------------------------------------------
# Logs
#-----------------------------------------------------------------------------------
variable "cloud_logs_instance_crn" {
  type        = string
  description = "(required) CRN of the IBM Cloud Logs instance the Vault nodes send their startup log, Vault's log and Vault's audit log to."
  nullable    = false

  validation {
    condition     = can(regex("^crn:v1:[a-z0-9-]+:[a-z0-9-]+:logs:[a-z0-9-]+:a/[0-9a-f]+:[0-9a-f-]+::$", var.cloud_logs_instance_crn))
    error_message = "Value must be the CRN of an IBM Cloud Logs instance."
  }
}

variable "cloud_logs_agent_version" {
  type        = string
  description = "Version of the IBM Cloud Logs agent to install on the Vault nodes."
  default     = "1.9.2"
}

#-----------------------------------------------------------------------------------
# Snapshots
#-----------------------------------------------------------------------------------
variable "create_vault_snapshot_hmac_key" {
  type        = bool
  description = "Boolean to create HMAC credentials with write access to the snapshot bucket only and store them as a Secrets Manager secret in `sm_vault_secret_group_id`, for Vault automated snapshots. If `true`, `cos_instance_crn` and `snapshot_bucket_name` are also required."
  default     = false
}

variable "cos_instance_crn" {
  type        = string
  description = "CRN of the Cloud Object Storage instance holding the snapshot bucket. Required if `create_vault_snapshot_hmac_key` is `true`."
  default     = null

  validation {
    condition     = var.create_vault_snapshot_hmac_key ? var.cos_instance_crn != null : true
    error_message = "Value must be set when `create_vault_snapshot_hmac_key` is `true`."
  }
}

variable "snapshot_bucket_name" {
  type        = string
  description = "Name of the Cloud Object Storage bucket for Vault snapshots. Required if `create_vault_snapshot_hmac_key` is `true`."
  default     = null

  validation {
    condition     = var.create_vault_snapshot_hmac_key ? var.snapshot_bucket_name != null : true
    error_message = "Value must be set when `create_vault_snapshot_hmac_key` is `true`."
  }
}
