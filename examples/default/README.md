# Default Example

This example deploys Vault Enterprise aligned with HashiCorp Validated Design. This is the minimum configuration required to standup a highly-available Vault Enterprise cluster with:

* 3 redundancy zones each with one voter node
* Auto-unseal with the PKCS #11 seal type against Key Protect Dedicated
* Cluster join between the nodes' reserved addresses
* Privately-available load balanced Vault API endpoint that passes the client address to Vault
* End-to-end TLS

## Usage

To run this example you need to execute:

```bash
$ terraform init
$ cp terraform.tfvars.example terraform.tfvars
# Update variable values
$ terraform plan
$ terraform apply
```

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_ibm"></a> [ibm](#requirement\_ibm) | >= 2.12.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_default_example"></a> [default\_example](#module\_default\_example) | ../.. | n/a |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_cloud_logs_instance_crn"></a> [cloud\_logs\_instance\_crn](#input\_cloud\_logs\_instance\_crn) | (required) CRN of the IBM Cloud Logs instance the Vault nodes send their startup log, Vault's log and Vault's audit log to. | `string` | n/a | yes |
| <a name="input_net_lb_subnet_ids"></a> [net\_lb\_subnet\_ids](#input\_net\_lb\_subnet\_ids) | The subnet IDs in the VPC to host the load balancer in. Vault takes the client address from connections that arrive from these subnets, so use subnets that hold nothing but the load balancer. | `list(string)` | n/a | yes |
| <a name="input_net_vault_subnet_ids"></a> [net\_vault\_subnet\_ids](#input\_net\_vault\_subnet\_ids) | (required) The subnet IDs in the VPC to host the Vault servers in, one for each zone. Nodes are placed in the subnets in turn. | `list(string)` | n/a | yes |
| <a name="input_net_vpc_id"></a> [net\_vpc\_id](#input\_net\_vpc\_id) | (required) The VPC ID to host the cluster in | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | The IBM Cloud region to deploy resources in. | `string` | n/a | yes |
| <a name="input_resource_group_id"></a> [resource\_group\_id](#input\_resource\_group\_id) | (required) The ID of the resource group to create resources in | `string` | n/a | yes |
| <a name="input_sm_vault_license_crn"></a> [sm\_vault\_license\_crn](#input\_sm\_vault\_license\_crn) | The CRN of the license secret in IBM Cloud Secrets Manager. Must be a Secrets Manager secret CRN (`crn:v1:bluemix:public:secrets-manager:<region>:a/<account-id>:<instance-guid>:secret:<secret-id>`). | `string` | n/a | yes |
| <a name="input_sm_vault_secret_group_id"></a> [sm\_vault\_secret\_group\_id](#input\_sm\_vault\_secret\_group\_id) | (required) The ID of the Secrets Manager secret group holding every secret this module is given. The Vault nodes are granted read access to this group only. | `string` | n/a | yes |
| <a name="input_sm_vault_tls_crn"></a> [sm\_vault\_tls\_crn](#input\_sm\_vault\_tls\_crn) | (required) The CRN of the imported certificate secret in IBM Cloud Secrets Manager holding the signed TLS certificate, its private key and, as the intermediate, the CA bundle. Must be in the same Secrets Manager instance as `sm_vault_license_crn`. | `string` | n/a | yes |
| <a name="input_vault_fqdn"></a> [vault\_fqdn](#input\_vault\_fqdn) | Fully qualified domain name to use for joining peer nodes and optionally DNS | `string` | n/a | yes |
| <a name="input_vm_ssh_key_ids"></a> [vm\_ssh\_key\_ids](#input\_vm\_ssh\_key\_ids) | (required) The machine SSH key IDs to use for the cluster nodes | `list(string)` | n/a | yes |
| <a name="input_additional_package_names"></a> [additional\_package\_names](#input\_additional\_package\_names) | List of additional repository package names to install | `set(string)` | `[]` | no |
| <a name="input_cis_domain_id"></a> [cis\_domain\_id](#input\_cis\_domain\_id) | ID of the Cloud Internet Services domain to create `vault_fqdn` in. `vault_fqdn` must be a name in it. Required if `create_vault_public_dns_record` is `true`. | `string` | `null` | no |
| <a name="input_cis_instance_crn"></a> [cis\_instance\_crn](#input\_cis\_instance\_crn) | CRN of the Cloud Internet Services instance holding the public domain. Required if `create_vault_public_dns_record` is `true`. | `string` | `null` | no |
| <a name="input_cloud_logs_agent_version"></a> [cloud\_logs\_agent\_version](#input\_cloud\_logs\_agent\_version) | Version of the IBM Cloud Logs agent to install on the Vault nodes. | `string` | `"1.9.2"` | no |
| <a name="input_cos_instance_crn"></a> [cos\_instance\_crn](#input\_cos\_instance\_crn) | CRN of the Cloud Object Storage instance holding the snapshot bucket. Required if `create_vault_snapshot_hmac_key` is `true`. | `string` | `null` | no |
| <a name="input_create_vault_dns_record"></a> [create\_vault\_dns\_record](#input\_create\_vault\_dns\_record) | Boolean to create a DNS Services CNAME record for `vault_fqdn` resolving to the Load Balancer DNS name. If `true`, `dns_services_instance_guid` and `dns_zone_id` are also required. | `bool` | `false` | no |
| <a name="input_create_vault_public_dns_record"></a> [create\_vault\_public\_dns\_record](#input\_create\_vault\_public\_dns\_record) | Boolean to create a Cloud Internet Services CNAME record for `vault_fqdn` resolving to the Load Balancer DNS name. If `true`, `cis_instance_crn` and `cis_domain_id` are also required. | `bool` | `false` | no |
| <a name="input_create_vault_snapshot_hmac_key"></a> [create\_vault\_snapshot\_hmac\_key](#input\_create\_vault\_snapshot\_hmac\_key) | Boolean to create HMAC credentials with write access to the snapshot bucket only and store them as a Secrets Manager secret in `sm_vault_secret_group_id`, for Vault automated snapshots. If `true`, `cos_instance_crn` and `snapshot_bucket_name` are also required. | `bool` | `false` | no |
| <a name="input_custom_startup_script_template"></a> [custom\_startup\_script\_template](#input\_custom\_startup\_script\_template) | Filename of a custom Vault Install script template to use in place of the built-in user\_data script. The file must exist within a directory named './templates' in your current working directory. | `string` | `null` | no |
| <a name="input_dns_services_instance_guid"></a> [dns\_services\_instance\_guid](#input\_dns\_services\_instance\_guid) | GUID of the DNS Services instance holding the private zone. Required if `create_vault_dns_record` is `true`. | `string` | `null` | no |
| <a name="input_dns_zone_id"></a> [dns\_zone\_id](#input\_dns\_zone\_id) | ID of the DNS Services private zone to create `vault_fqdn` in. The zone must have the VPC as a permitted network and `vault_fqdn` must be a name in it. Required if `create_vault_dns_record` is `true`. | `string` | `null` | no |
| <a name="input_enable_vault_cluster_port_listener"></a> [enable\_vault\_cluster\_port\_listener](#input\_enable\_vault\_cluster\_port\_listener) | Enable Load Balancer listener on port 8201 (Vault cluster port). When enabled, creates an additional listener and pool for the cluster port. | `bool` | `false` | no |
| <a name="input_friendly_name_prefix"></a> [friendly\_name\_prefix](#input\_friendly\_name\_prefix) | Name prefix to use when naming cloud resources | `string` | `"vault"` | no |
| <a name="input_health_check_interval"></a> [health\_check\_interval](#input\_health\_check\_interval) | Approximate amount of time, in seconds, between health checks of an individual member. The range is 5-60. | `number` | `5` | no |
| <a name="input_health_check_retries"></a> [health\_check\_retries](#input\_health\_check\_retries) | Number of failed health checks in a row after which the load balancer stops sending traffic to a member. The range is 1-10. | `number` | `2` | no |
| <a name="input_health_check_timeout"></a> [health\_check\_timeout](#input\_health\_check\_timeout) | Amount of time, in seconds, during which no response from a member means a failed health check. Must be less than `health_check_interval`. | `number` | `3` | no |
| <a name="input_load_balancing_scheme"></a> [load\_balancing\_scheme](#input\_load\_balancing\_scheme) | Type of load balancer to use (INTERNAL or EXTERNAL) | `string` | `"INTERNAL"` | no |
| <a name="input_net_ingress_lb_cidr_blocks"></a> [net\_ingress\_lb\_cidr\_blocks](#input\_net\_ingress\_lb\_cidr\_blocks) | List of CIDR blocks to allow API access to Vault via Load Balancer. | `list(string)` | `[]` | no |
| <a name="input_net_ingress_lb_cluster_cidr_blocks"></a> [net\_ingress\_lb\_cluster\_cidr\_blocks](#input\_net\_ingress\_lb\_cluster\_cidr\_blocks) | List of CIDR blocks to allow cluster port (8201) access to Vault via Load Balancer. Only used when enable\_vault\_cluster\_port\_listener is true. Required when the cluster port listener is enabled. | `list(string)` | `null` | no |
| <a name="input_net_ingress_lb_security_group_ids"></a> [net\_ingress\_lb\_security\_group\_ids](#input\_net\_ingress\_lb\_security\_group\_ids) | List of security group IDs to allow API access to Vault via Load Balancer. | `list(string)` | `[]` | no |
| <a name="input_net_ingress_ssh_cidr_blocks"></a> [net\_ingress\_ssh\_cidr\_blocks](#input\_net\_ingress\_ssh\_cidr\_blocks) | List of CIDR blocks to allow SSH access to Vault instances. | `list(string)` | `[]` | no |
| <a name="input_net_ingress_ssh_security_group_ids"></a> [net\_ingress\_ssh\_security\_group\_ids](#input\_net\_ingress\_ssh\_security\_group\_ids) | List of security group IDs to allow SSH access to Vault instances. | `list(string)` | `[]` | no |
| <a name="input_net_ingress_vault_cidr_blocks"></a> [net\_ingress\_vault\_cidr\_blocks](#input\_net\_ingress\_vault\_cidr\_blocks) | List of CIDR blocks to allow API access to Vault instances. | `list(string)` | `[]` | no |
| <a name="input_net_ingress_vault_security_group_ids"></a> [net\_ingress\_vault\_security\_group\_ids](#input\_net\_ingress\_vault\_security\_group\_ids) | List of security group IDs to allow API access to Vault instances. | `list(string)` | `[]` | no |
| <a name="input_net_lb_security_group_id"></a> [net\_lb\_security\_group\_id](#input\_net\_lb\_security\_group\_id) | ID of an existing security group for the Vault load balancer, to which this module adds its rules. The prereqs module creates one. When `null`, the module creates the group. | `string` | `null` | no |
| <a name="input_net_vault_security_group_id"></a> [net\_vault\_security\_group\_id](#input\_net\_vault\_security\_group\_id) | ID of an existing security group for the Vault nodes, to which this module adds its rules. The prereqs module creates one. When `null`, the module creates the group. | `string` | `null` | no |
| <a name="input_node_count"></a> [node\_count](#input\_node\_count) | The number of nodes to create, spread evenly over `net_vault_subnet_ids`. Lowering it deletes the highest-numbered nodes and their volumes; take them out of the Raft cluster first. | `number` | `6` | no |
| <a name="input_placement_group_strategy"></a> [placement\_group\_strategy](#input\_placement\_group\_strategy) | The placement group strategy to use for the Vault nodes. Valid values are `host_spread` and `power_spread`. A `power_spread` group holds at most 4 instances and a `host_spread` group at most 12. | `string` | `"host_spread"` | no |
| <a name="input_resource_tags"></a> [resource\_tags](#input\_resource\_tags) | A list of tags to assign to all resources that accept them. IBM Cloud stores tags in lowercase. | `list(string)` | `[]` | no |
| <a name="input_sm_vault_seal_api_key_crn"></a> [sm\_vault\_seal\_api\_key\_crn](#input\_sm\_vault\_seal\_api\_key\_crn) | The CRN of the secret in IBM Cloud Secrets Manager holding the API key the PKCS #11 library uses to reach the keystore. Must be in the same Secrets Manager instance as `sm_vault_license_crn`. | `string` | `null` | no |
| <a name="input_sm_vault_seal_pin_crn"></a> [sm\_vault\_seal\_pin\_crn](#input\_sm\_vault\_seal\_pin\_crn) | The CRN of the secret in IBM Cloud Secrets Manager holding the PIN of the keystore user. Must be in the same Secrets Manager instance as `sm_vault_license_crn`. | `string` | `null` | no |
| <a name="input_snapshot_bucket_name"></a> [snapshot\_bucket\_name](#input\_snapshot\_bucket\_name) | Name of the Cloud Object Storage bucket for Vault snapshots. Required if `create_vault_snapshot_hmac_key` is `true`. | `string` | `null` | no |
| <a name="input_stickiness_enabled"></a> [stickiness\_enabled](#input\_stickiness\_enabled) | Enable sticky sessions by client IP address for the load balancer. | `bool` | `true` | no |
| <a name="input_systemd_dir"></a> [systemd\_dir](#input\_systemd\_dir) | Path to systemd directory for unit files | `string` | `"/lib/systemd/system"` | no |
| <a name="input_vault_default_lease_ttl_duration"></a> [vault\_default\_lease\_ttl\_duration](#input\_vault\_default\_lease\_ttl\_duration) | The default lease TTL expressed as a time duration in hours, minutes and/or seconds (e.g. `4h30m10s`) | `string` | `"1h"` | no |
| <a name="input_vault_dir_bin"></a> [vault\_dir\_bin](#input\_vault\_dir\_bin) | The bin directory for the Vault binary | `string` | `"/usr/bin"` | no |
| <a name="input_vault_dir_config"></a> [vault\_dir\_config](#input\_vault\_dir\_config) | The directory for Vault server configuration file(s) | `string` | `"/etc/vault.d"` | no |
| <a name="input_vault_dir_home"></a> [vault\_dir\_home](#input\_vault\_dir\_home) | The home directory for the Vault system user | `string` | `"/opt/vault"` | no |
| <a name="input_vault_dir_logs"></a> [vault\_dir\_logs](#input\_vault\_dir\_logs) | Path to hold Vault file audit device logs | `string` | `"/var/log/vault"` | no |
| <a name="input_vault_disable_mlock"></a> [vault\_disable\_mlock](#input\_vault\_disable\_mlock) | Disable the server from executing the `mlock` syscall | `bool` | `true` | no |
| <a name="input_vault_enable_ui"></a> [vault\_enable\_ui](#input\_vault\_enable\_ui) | Enable the Vault UI | `bool` | `true` | no |
| <a name="input_vault_group_name"></a> [vault\_group\_name](#input\_vault\_group\_name) | Name of group to own Vault files and processes | `string` | `"vault"` | no |
| <a name="input_vault_max_lease_ttl_duration"></a> [vault\_max\_lease\_ttl\_duration](#input\_vault\_max\_lease\_ttl\_duration) | The max lease TTL expressed as a time duration in hours, minutes and/or seconds (e.g. `4h30m10s`) | `string` | `"768h"` | no |
| <a name="input_vault_plugin_urls"></a> [vault\_plugin\_urls](#input\_vault\_plugin\_urls) | (optional list) List of Vault plugin fully qualified URLs (example ["https://releases.hashicorp.com/terraform-provider-oraclepaas/1.5.3/terraform-provider-oraclepaas_1.5.3_linux_amd64.zip"] for deployment to Vault plugins directory) | `list(string)` | `[]` | no |
| <a name="input_vault_port_api"></a> [vault\_port\_api](#input\_vault\_port\_api) | The port the Vault API will listen on | `string` | `"8200"` | no |
| <a name="input_vault_port_cluster"></a> [vault\_port\_cluster](#input\_vault\_port\_cluster) | The port the Vault cluster port will listen on | `string` | `"8201"` | no |
| <a name="input_vault_raft_performance_multiplier"></a> [vault\_raft\_performance\_multiplier](#input\_vault\_raft\_performance\_multiplier) | Raft performance multiplier value. Defaults to 5, which is the default Vault value. | `number` | `5` | no |
| <a name="input_vault_seal_pkcs11_endpoint"></a> [vault\_seal\_pkcs11\_endpoint](#input\_vault\_seal\_pkcs11\_endpoint) | The PKCS #11 endpoint, as host and port, of the Key Protect Dedicated instance holding the keystore | `string` | `null` | no |
| <a name="input_vault_seal_pkcs11_keystore_id"></a> [vault\_seal\_pkcs11\_keystore\_id](#input\_vault\_seal\_pkcs11\_keystore\_id) | The ID of the Key Protect Dedicated PKCS #11 keystore to use for Vault auto-unseal | `string` | `null` | no |
| <a name="input_vault_seal_pkcs11_library_version"></a> [vault\_seal\_pkcs11\_library\_version](#input\_vault\_seal\_pkcs11\_library\_version) | The release of the IBM Key Protect PKCS #11 library (`IBM-Cloud/key-protect-pkcs11`) to install | `string` | `"0.1.1"` | no |
| <a name="input_vault_seal_type"></a> [vault\_seal\_type](#input\_vault\_seal\_type) | The seal type to use for Vault. With `shamir`, auto-unseal is disabled: every node, including a node that is replaced or restarted, starts sealed and must be unsealed manually. | `string` | `"pkcs11"` | no |
| <a name="input_vault_telemetry_config"></a> [vault\_telemetry\_config](#input\_vault\_telemetry\_config) | Enable telemetry for Vault | `map(string)` | `null` | no |
| <a name="input_vault_tls_cipher_suites"></a> [vault\_tls\_cipher\_suites](#input\_vault\_tls\_cipher\_suites) | TLS 1.2 cipher suites accepted by the Vault API listener. Leave `null` to keep Vault's built-in defaults. Has no effect on TLS 1.3 connections. The CNSA 1.0 suites are `TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384` and `TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384`. | `list(string)` | `null` | no |
| <a name="input_vault_tls_disable_client_certs"></a> [vault\_tls\_disable\_client\_certs](#input\_vault\_tls\_disable\_client\_certs) | Disable client authentication for the Vault listener. Must be enabled when tls auth method is used. | `bool` | `true` | no |
| <a name="input_vault_tls_enforce_strong_keys"></a> [vault\_tls\_enforce\_strong\_keys](#input\_vault\_tls\_enforce\_strong\_keys) | Stop the startup script before Vault starts when the TLS certificate, its chain or the CA bundle uses an algorithm below CNSA 1.0 (RSA keys under 3072 bits, EC curves other than P-384 or P-521, Ed25519 or Ed448 keys, SHA-1 or MD5 signatures), or when the private key does not match the certificate. When `false`, these findings are logged as warnings only. | `bool` | `false` | no |
| <a name="input_vault_tls_min_version"></a> [vault\_tls\_min\_version](#input\_vault\_tls\_min\_version) | Minimum TLS version accepted by the Vault API listener. Valid values are `tls12` and `tls13`. Leave `null` to keep Vault's built-in default. `tls13` is required for hybrid post-quantum key exchange. | `string` | `null` | no |
| <a name="input_vault_tls_require_and_verify_client_cert"></a> [vault\_tls\_require\_and\_verify\_client\_cert](#input\_vault\_tls\_require\_and\_verify\_client\_cert) | Require a client to present a client certificate that validates against system CAs | `bool` | `false` | no |
| <a name="input_vault_user_name"></a> [vault\_user\_name](#input\_vault\_user\_name) | Name of system user to own Vault files and processes | `string` | `"vault"` | no |
| <a name="input_vault_version"></a> [vault\_version](#input\_vault\_version) | The version of Vault to use. The `pkcs11` seal type needs an HSM build (`+ent.hsm`). | `string` | `"2.2.3+ent.hsm"` | no |
| <a name="input_vm_boot_disk_configuration"></a> [vm\_boot\_disk\_configuration](#input\_vm\_boot\_disk\_configuration) | The boot volume configuration to use for the Vault nodes | <pre>object(<br/>    {<br/>      volume_profile = string<br/>      volume_size    = number<br/>    }<br/>  )</pre> | <pre>{<br/>  "volume_profile": "general-purpose",<br/>  "volume_size": 100<br/>}</pre> | no |
| <a name="input_vm_image_id"></a> [vm\_image\_id](#input\_vm\_image\_id) | Image ID for the Vault instances, in place of the stock image looked up for `vm_os_distro`. Ubuntu and Red Hat Enterprise Linux on amd64 are supported. | `string` | `null` | no |
| <a name="input_vm_os_distro"></a> [vm\_os\_distro](#input\_vm\_os\_distro) | Distribution of the IBM stock image to look up for the Vault instances when `vm_image_id` is `null`. The newest image of the newest release is used. | `string` | `"ubuntu"` | no |
| <a name="input_vm_profile"></a> [vm\_profile](#input\_vm\_profile) | The machine type to use for the Vault nodes | `string` | `"bx2-2x8"` | no |
| <a name="input_vm_vault_audit_disk_configuration"></a> [vm\_vault\_audit\_disk\_configuration](#input\_vm\_vault\_audit\_disk\_configuration) | The disk (block storage volume) configuration to use for the Vault nodes | <pre>object(<br/>    {<br/>      volume_profile = string<br/>      volume_size    = number<br/>    }<br/>  )</pre> | <pre>{<br/>  "volume_profile": "general-purpose",<br/>  "volume_size": 50<br/>}</pre> | no |
| <a name="input_vm_vault_data_disk_configuration"></a> [vm\_vault\_data\_disk\_configuration](#input\_vm\_vault\_data\_disk\_configuration) | The disk (block storage volume) configuration to use for the Vault nodes | <pre>object(<br/>    {<br/>      volume_profile = string<br/>      volume_size    = number<br/>      volume_iops    = number<br/>    }<br/>  )</pre> | <pre>{<br/>  "volume_iops": null,<br/>  "volume_profile": "general-purpose",<br/>  "volume_size": 100<br/>}</pre> | no |
| <a name="input_vm_volume_encryption_key_crn"></a> [vm\_volume\_encryption\_key\_crn](#input\_vm\_volume\_encryption\_key\_crn) | The CRN of the Key Protect root key to encrypt the boot, data and audit volumes with. Leave null to use provider-managed encryption. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_vault_cli_config"></a> [vault\_cli\_config](#output\_vault\_cli\_config) | n/a |
| <a name="output_vault_snapshot_hmac_key_secret_crn"></a> [vault\_snapshot\_hmac\_key\_secret\_crn](#output\_vault\_snapshot\_hmac\_key\_secret\_crn) | CRN of the Secrets Manager secret holding the HMAC credentials for Vault automated snapshots. |
<!-- END_TF_DOCS -->
