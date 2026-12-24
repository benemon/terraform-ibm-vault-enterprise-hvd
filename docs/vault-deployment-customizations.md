# Deployment customizations

On this page are various deployment customizations and their corresponding input variables that you may set to meet your requirements.

## DNS

This module supports creating a CNAME record in IBM Cloud DNS Services for the Vault FQDN to resolve to the Vault API load balancer DNS name.

### Basic private zone

For VPC-internal DNS resolution:

```hcl
create_vault_dns_record    = true
dns_services_instance_guid = "<dns-services-instance-guid>"
dns_zone_id                = "<dns-zone-id>"
```

> **Note:** Ensure `vault_fqdn` is a name in the zone (e.g., `vault.internal.example.com` in the zone `internal.example.com`) and that the zone has the VPC as a permitted network.

### Public domain in Cloud Internet Services

For a domain that Cloud Internet Services hosts:

```hcl
create_vault_public_dns_record = true
cis_instance_crn               = "<cloud-internet-services-instance-crn>"
cis_domain_id                  = "<domain-id>"
```

The record resolves to the load balancer's addresses, which are private when `load_balancing_scheme` is `INTERNAL`: clients inside the network reach Vault by the public name and nobody outside can.

Use this or a private zone for a domain, not both. A private zone attached to the VPC answers for the whole domain there, so a name that exists only in the public domain does not resolve inside the VPC.

For any other DNS service, create a CNAME record for `vault_fqdn` to the `vault_load_balancer_name` output.

## Public load balancer

```hcl
load_balancing_scheme = "EXTERNAL"
```

The load balancer then has public addresses, and its security group is the only control on who reaches Vault. List the allowed clients in `net_ingress_lb_cidr_blocks`.

Changing `load_balancing_scheme` replaces the load balancer and registers every pool member again, one at a time. Vault is unreachable through the load balancer until that finishes, which took about an hour for six nodes with the cluster port listener. The nodes and the cluster stay up.

## Cluster port listener

Vault replication between clusters uses the cluster port. To reach the active node's cluster port through the load balancer:

```hcl
enable_vault_cluster_port_listener = true
net_ingress_lb_cluster_cidr_blocks = ["10.1.0.0/16"]
```

The cluster port pool passes only the active node.

## Client addresses

The load balancer connects to Vault from its own addresses and sends the client's address in a PROXY protocol header. Vault uses the header for connections that arrive from the subnets in `net_lb_subnet_ids`, and ignores it for any other connection. Audit logs and CIDR-bound tokens and roles then see the client's address.

Use subnets for the load balancer that hold nothing else. Anything in those subnets can state any client address.

## Custom image

The image is always supplied by you:

```hcl
vm_image_id = "<image-id>"
```

### Supported OS distributions

| Distribution | Architecture |
|--------------|--------------|
| Ubuntu 26.04 LTS | amd64 |
| Red Hat Enterprise Linux 10 | amd64 |

IBM's Red Hat Enterprise Linux stock images run SELinux in permissive mode.

### Important notes

- Image IDs are specific to a region.
- The `terraform-ibm-prereqs` module outputs the ID of the current IBM stock image as `vsi_image_id`.
- The install script stops on any other distribution or architecture. The IBM Key Protect PKCS #11 library is published for Linux on amd64 only.

## Binary verification

The install script performs GPG signature and SHA256 checksum verification on the Vault binary:

1. Downloads HashiCorp's GPG public key from `https://www.hashicorp.com/.well-known/pgp-key.txt`
1. Downloads the binary, SHA256SUMS, and signature files
1. Verifies the signature file is authentic
1. Validates the binary checksum

This ensures the Vault binary has not been tampered with during download.

With the `pkcs11` seal type, the script also downloads the IBM Key Protect PKCS #11 library from its GitHub release, and verifies its detached signature against the key fingerprint IBM publishes in the library's README.

## IBM Cloud Secrets Manager certificate format

The TLS certificate, its private key and the CA bundle are one Secrets Manager secret of type imported certificate:

| Secret field | Written to | Use |
|--------------|------------|-----|
| `certificate` | `cert.pem` | The Vault API listener certificate |
| `private_key` | `key.pem` | Its private key |
| `intermediate` | `ca.pem` | The CA bundle, when present |

All values are PEM.

### Certificate from a public authority

`sm_vault_tls_crn` can name a Secrets Manager public certificate, which Secrets Manager orders and renews. The node then:

* serves the certificate with the chain Secrets Manager stores in `certificate`
* writes no `ca.pem`, and verifies the other nodes against the operating system's root certificates when it joins
* checks Secrets Manager once a day, and replaces the files and reloads Vault when the certificate has been renewed

The daily check is the `vault-tls-refresh` systemd timer. It requests an IAM token with the node's credentials, which the node keeps in `/etc/vault-iam-token-request`, readable by root only.

### Validation

The install script validates certificates after retrieval by checking the following.
1. Verifies the certificate and private key contain a PEM header (`-----BEGIN `) (exit code 7).
1. Checks the key and signature algorithms of each certificate, and that the private key matches the certificate (see the README's cryptography section).

### Troubleshooting certificate issues

If deployment fails with certificate errors, check `/var/log/vault-cloud-init.log` for:
- `Secret ID cannot be empty` (exit code 5) - Secret CRN not provided.
- `does not appear to contain PEM-formatted data` (exit code 7) - Content is not valid PEM format.
- `Command failed at line` on a `curl` command - the node could not read the secret. Check that the secret is in the group named by `sm_vault_secret_group_id`.

## Load balancer security

The module creates a dedicated security group for the load balancer, separate from the Vault instance security group.

### Controlling load balancer access

To restrict which networks/services can access Vault via the load balancer, include the following in your configuration.

```hcl
# Allow specific CIDR blocks to access Vault via LB
net_ingress_lb_cidr_blocks = ["10.0.0.0/8", "172.16.0.0/12"]

# Allow specific security groups to access Vault via LB
net_ingress_lb_security_group_ids = ["r018-00000000-0000-0000-0000-000000000000"]
```

A security group can be named as a source only for traffic from the same VPC. Identify clients that arrive over Transit Gateway or Direct Link by CIDR.

### Using the load balancer security group output

The module outputs the load balancer security group ID for use in downstream configurations per this output statement.

```hcl
output "vault_load_balancer_security_group_id" {
  value = module.vault.vault_load_balancer_security_group_id
}
```

## Security Group Configuration

### Controlling Vault Instance Access

The module supports both CIDR-based and Security Group ID-based ingress rules:

```hcl
# CIDR-based access to Vault API
net_ingress_vault_cidr_blocks = ["10.0.0.0/8"]

# Security group-based access to Vault API
net_ingress_vault_security_group_ids = ["r018-00000000-0000-0000-0000-000000000001"]

# CIDR-based SSH access
net_ingress_ssh_cidr_blocks = ["10.0.0.0/8"]

# Security group-based SSH access
net_ingress_ssh_security_group_ids = ["r018-00000000-0000-0000-0000-000000000002"]
```

### Notes

- CIDR rules are only created if the corresponding variable contains values. An IBM Cloud rule takes one source, so there is one rule for each CIDR.
- Security group ID rules use `for_each` for proper lifecycle management, so the IDs must be known before this module is planned.
- Vault instances allow API traffic (port 8200) and cluster traffic (port 8201) from each other, which is how they join the cluster.

## Health checks

The load balancer checks each Vault node with an HTTPS request to `/v1/sys/health`. Active, standby, performance standby and uninitialized nodes pass. A sealed node does not. The nodes of a DR secondary cluster do not pass either; reach them by node address.

```hcl
health_check_interval = 5
health_check_timeout  = 3
health_check_retries  = 2
```

## Placement groups

For nearly all deployments, you do not need to set any placement group input variables. The module creates a `host_spread` placement group, which places every instance on a different host.

```hcl
placement_group_strategy = "power_spread"
```

`power_spread` places instances on hosts with different power sources and holds at most 4 instances; `host_spread` holds at most 12. If an instance cannot be placed, IBM Cloud fails its creation.

## Security groups

The `terraform-ibm-prereqs` module creates a security group for the Vault nodes and one for the load balancer, and writes their IDs to `vault.auto.tfvars` as `net_vault_security_group_id` and `net_lb_security_group_id`. This module adds its rules to them. The same file sets `net_ingress_lb_security_group_ids` to the groups the load balancer admits, such as the Boundary egress workers.

With no group given, the module creates its own.

## SSH

The startup script refuses password logins over SSH on every node, whatever the image's own setting: only the keys in `vm_ssh_key_ids` are accepted. Port 22 is open only to `net_ingress_ssh_cidr_blocks` and `net_ingress_ssh_security_group_ids`.

## Logs

Every node sends its logs to the IBM Cloud Logs instance in `cloud_logs_instance_crn`, over the instance's private ingestion endpoint:

| Log | File on the node |
|-----|------------------|
| Startup script | `/var/log/vault-cloud-init.log` |
| Vault | `/var/log/vault/server/vault.log` |
| Audit devices of type `file` | `/var/log/vault/*.log` |

In Cloud Logs the application name is `<friendly_name_prefix>-vault` and the subsystem name is the node's name. A node whose startup script fails still reports: the agent is installed first.

Enable a file audit device under `/var/log/vault` for its entries to be sent:

```shell
vault audit enable file file_path=/var/log/vault/audit.log
```

Vault rotates its own log at 100 MB or a day and keeps seven old files. Audit logs are rotated at 100 MB, checked every hour, and 32 are kept. Vault stops serving requests when it cannot write an audit log, so size the audit volume (`vm_vault_audit_disk_configuration`) for the busiest hour.

The node's identity holds the Sender role on that instance only. The agent is the IBM Cloud Logs agent, version `cloud_logs_agent_version`; its package is checked against the checksum IBM publishes with it. IBM does not publish the agent for Red Hat Enterprise Linux 10: the Red Hat Enterprise Linux 9 package is installed there.

If the agent cannot reach Cloud Logs it keeps the logs on disk and retries; Vault is not affected.

## Automated snapshots

Vault writes automated snapshots through the S3 API, which IBM Cloud Object Storage authenticates with HMAC credentials. Snapshots are configured in Vault after the cluster is initialized, so they are a second configuration: see [`examples/snapshots`](../examples/snapshots).

The module creates the credentials for it on request: a service ID with the Writer role on the snapshot bucket only, and its HMAC credentials as a secret in a secret group of their own, `<prefix>-vault-operator`. The Vault instances read the Vault secret group only, so they cannot read these credentials from Secrets Manager.

```hcl
create_vault_snapshot_hmac_key = true
cos_instance_crn               = "<cloud-object-storage-instance-crn>"
snapshot_bucket_name           = "<snapshot-bucket-name>"
```

Pass the `vault_snapshot_hmac_key_secret_crn` output to the snapshots example.

## Deployment troubleshooting

See [Deployment troubleshooting](./vault-deployment-troubleshooting.md).

## Custom startup script

While this is not recommended, this module supports the ability to use your own custom startup script to install Vault.

### Configuration

```hcl
custom_startup_script_template = "my-custom-install.sh.tpl"
```

### Requirements

1. The script **must** exist in a folder named `./templates/` within your current working directory.
1. The script **must** contain all template variables used by the module (see default template for reference).
1. Use at your own risk - breaking changes to template variables may occur.

### Template variables

Your custom script must handle the following template variables.

| Variable | Description |
|----------|-------------|
| `${systemd_dir}` | Path to systemd unit files |
| `${vault_dir_config}` | Vault configuration directory |
| `${vault_dir_home}` | Vault home directory |
| `${vault_version}` | Vault version to install |
| `${vault_fqdn}` | Fully qualified domain name |
| `${vault_node_api_key}` | API key the node uses to read its secret group |
| ... | See `templates/install-vault.sh.tpl` for complete list, including the `retry_join_hosts` list the script loops over |

### Debugging custom scripts

1. Check `/var/log/vault-cloud-init.log` on deployed instances.
