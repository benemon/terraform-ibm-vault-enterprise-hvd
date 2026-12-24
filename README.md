# Vault Enterprise HVD on IBM Cloud VPC

Terraform module aligned with HashiCorp Validated Designs (HVD) to deploy Vault Enterprise on IBM Cloud using VPC virtual server instances. This module deploys Vault Enterprise with integrated storage.

## Prerequisites

This module requires the following to already be in place in IBM Cloud:

* A [VPC](https://cloud.ibm.com/docs/vpc?topic=vpc-about-vpc) with the following:
  * [3 subnet(s)](https://cloud.ibm.com/docs/vpc?topic=vpc-about-networking-for-vpc) in distinct zones for the Vault servers
  * 3 subnet(s) in distinct zones for the load balancer, holding nothing else
  * [Public gateway(s)](https://cloud.ibm.com/docs/vpc?topic=vpc-about-public-gateways) to support product installation and OS patching
* A [Key Protect Dedicated](https://cloud.ibm.com/docs/key-protect?topic=key-protect-pkcs11-manage-keystore) PKCS #11 keystore to support auto-unseal, with the PIN of its user and the API key of a service ID that can use it
* TLS certificate with intermediate certs, certificate private key and CA certificate (required for privately signed cert)
* A [Secrets Manager](https://cloud.ibm.com/docs/secrets-manager) instance with one secret group holding the initial secrets: product license, TLS certificate material as one imported certificate, keystore PIN and API key
* An [IBM Cloud Logs](https://cloud.ibm.com/docs/cloud-logs) instance, which the nodes send their logs to
* (Optional) A [DNS Services](https://cloud.ibm.com/docs/dns-svcs) private zone, with the VPC as a permitted network, if using `create_vault_dns_record`
* IBM Cloud API credentials for Terraform to deploy:
  * VPC virtual server instances, reserved IPs, block storage volumes and a placement group
  * An IAM service ID, its access policy and API key
  * A VPC application load balancer, listeners, pools and pool members
  * VPC security groups and security group rules

The `terraform-ibm-prereqs` module creates all of these except the DNS Services zone.

## Supported operating systems

| Distribution | Architecture | Image source |
|--------------|--------------|--------------|
| Ubuntu 26.04 LTS | amd64 | IBM stock image: the newest for `vm_os_distro = "ubuntu"`, or `vm_image_id` |
| Red Hat Enterprise Linux 10 | amd64 | IBM stock image: the newest for `vm_os_distro = "rhel"`, or `vm_image_id` |

## Architecture

* Each node is a virtual server instance with a reserved private address and its own data and audit volumes. The address and the volumes belong to the node, not to the instance, and stay when the instance is replaced.
* Nodes are placed in the subnets in `net_vault_subnet_ids` in turn. With the default of six nodes over three zones, each zone holds a voter and a non-voter.
* Nodes join the cluster with `retry_join` to each other's reserved addresses. Vault has no auto-join provider for IBM Cloud VPC.
* One Application Load Balancer on `net_lb_subnet_ids` serves the Vault API with TCP passthrough. It sends the PROXY protocol header, and Vault takes the client address from it for connections that arrive from the load balancer subnets.
* Auto-unseal uses the PKCS #11 seal against Key Protect Dedicated, which needs a Vault HSM build (`+ent.hsm`).
* Each node reads its secrets with an API key for a service ID that can read one Secrets Manager secret group. The key is passed in the instance user data.

## Replacing a node

The load balancer stops sending traffic to a node that fails its health check. Nothing replaces the node.

Instances restart on another host when their host fails. To replace an instance, replace it with Terraform:

```shell
terraform apply -replace='module.vault.ibm_is_instance.main[4]'
```

The new instance has the same name, address and volumes, so it starts as the same Raft node with its data. Replace one node at a time and wait for it to rejoin.

A running instance keeps the startup script it booted with. Changes to the module's inputs reach a node only when it is replaced, so roll a change through the cluster with `-replace`, one instance at a time.

The same holds for the image. With `vm_image_id` unset, the module uses the newest IBM stock image of `vm_os_distro`; a running instance keeps the image it booted with when a newer one is published, or when `vm_image_id` or `vm_os_distro` changes, and takes the new one when it is replaced. A volume keeps its data when the replacement runs a different distribution.

## Changing the number of nodes

Raising `node_count` adds nodes, which join the cluster. Lowering it deletes the highest-numbered nodes and their volumes. Before lowering it, take those nodes out of the cluster with the `vault operator raft` peer commands.

## Cryptography and post-quantum readiness

### Settings

| Variable | Default | Effect |
| --- | --- | --- |
| `vault_tls_min_version` | `null` (Vault's built-in default) | Minimum TLS version on the Vault API listener: `tls12` or `tls13` |
| `vault_tls_cipher_suites` | `null` (Vault's built-in defaults) | TLS 1.2 cipher suites on the Vault API listener. No effect on TLS 1.3 |
| `vault_tls_enforce_strong_keys` | `false` | Stop the startup script before Vault starts when the boot-time certificate check finds an issue, instead of logging a warning |

With these variables unset, the rendered Vault configuration is unchanged.

**Upgrading:** Existing instances keep running the startup script they booted with. See "Replacing a node" to apply these settings.

### Certificates

- Use a P-384 or RSA-3072 (or larger) key for both the leaf certificate and the CA, with SHA-384 signatures.
- At boot, the startup script checks the TLS certificate, its chain and the CA bundle. It logs each certificate's key algorithm, key size or curve and signature algorithm, and checks that the private key matches the certificate. It reports RSA keys under 3072 bits, EC curves other than P-384 or P-521, Ed25519 or Ed448 keys, and SHA-1 or MD5 signatures. Only public certificate data is logged.
- By default, findings are logged as warnings and Vault still starts. Set `vault_tls_enforce_strong_keys = true` to stop the startup script with exit code 8 before Vault starts.
- Whenever the TLS secret holds an intermediate, it is written as the CA bundle, set as `leader_ca_cert_file` for Raft join and exported as `VAULT_CACERT` for the Vault CLI on each node.

### What Terraform doesn't control

- The TLS stack is part of the Vault binary. Which hybrid groups are offered depends on `vault_version`, not on this module.
- The load balancer is an Application Load Balancer with TCP passthrough. TLS terminates on the Vault nodes, so the listener settings above apply end to end.
- The load balancer health check does not validate the Vault certificate.
- The PKCS #11 library and the Key Protect Dedicated service perform the seal's cryptography.

### Secret handling

- The module passes Secrets Manager secret IDs to the instances, never the secret values. Instance user data holds one credential: the API key the node uses to read its secret group.
- Secret inputs must be Secrets Manager secret CRNs. `terraform plan` rejects anything else.
- The startup script streams each secret straight to a file readable only by the Vault user, over the Secrets Manager private endpoint. Credentials and tokens are passed to `curl` on standard input.
- The license, TLS private key, keystore PIN and keystore API key are not in the user data or in this module's state.

### Debugging the startup script

- The startup script logs its progress to `/var/log/vault-cloud-init.log`.
- Shell tracing (`set -x`) is off. Tracing would print values rendered into the script.
- When a command fails, an error trap logs the line number and exit code. Find the failing command at that line of the rendered startup script.

## Deployment

Upon first deployment, Vault servers start in an uninitialized, sealed state. An operator must then connect to the cluster to initialize Vault. The other nodes join the initialized node. With the `pkcs11` seal, the Vault nodes will automatically unseal upon initialization. If the Shamir seal is used, the operator must manually unseal each node.

IBM Cloud adds load balancer pool members one at a time, about two minutes each, so a first `terraform apply` of six nodes spends about twelve minutes on them, and twice that with `enable_vault_cluster_port_listener`.

### Next steps

* <https://developer.hashicorp.com/vault/tutorials/day-one-raft/raft-deployment-guide#check-the-status-of-vault>
* <https://developer.hashicorp.com/vault/tutorials/day-one-raft/raft-deployment-guide#initialize-vault>
* <https://developer.hashicorp.com/vault/tutorials/day-one-raft/raft-deployment-guide#unseal-vault>
* Configure automated snapshots with [`examples/snapshots`](./examples/snapshots)

### Deployment options

see [Deployment customizations](./docs/vault-deployment-customizations.md)

### Examples

Example deployment scenarios can be found in the [`examples`](./examples) directory of this repo. These examples cover multiple capabilities of the module and are meant to serve as a starting point for operators.

### Troubleshooting

see [Deployment Troubleshooting](./docs/vault-deployment-troubleshooting.md)

## Module support

This open source software is maintained by the HashiCorp Technical Field Organization, independently of our enterprise products. While our Support Engineering team provides dedicated support for our enterprise offerings, this open source software is not included.

* For help using this open source software, please engage your account team.
* To report bugs/issues with this open source software, please open them directly against this code repository using the GitHub issues feature.

Please note that there is no official Service Level Agreement (SLA) for support of this software as a HashiCorp customer. This software falls under the definition of Community Software/Versions in your Agreement. We appreciate your understanding and collaboration in improving our open source projects.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_ibm"></a> [ibm](#requirement\_ibm) | >= 2.12.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_ibm"></a> [ibm](#provider\_ibm) | >= 2.12.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [ibm_cis_dns_record.vault](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/cis_dns_record) | resource |
| [ibm_dns_resource_record.vault](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/dns_resource_record) | resource |
| [ibm_iam_service_api_key.vault](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/iam_service_api_key) | resource |
| [ibm_iam_service_id.vault](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/iam_service_id) | resource |
| [ibm_iam_service_id.vault_snapshot](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/iam_service_id) | resource |
| [ibm_iam_service_policy.vault](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/iam_service_policy) | resource |
| [ibm_iam_service_policy.vault_logs](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/iam_service_policy) | resource |
| [ibm_iam_service_policy.vault_snapshot](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/iam_service_policy) | resource |
| [ibm_is_instance.main](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_instance) | resource |
| [ibm_is_lb.vault_lb](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_lb) | resource |
| [ibm_is_lb_listener.vault_api](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_lb_listener) | resource |
| [ibm_is_lb_listener.vault_cluster](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_lb_listener) | resource |
| [ibm_is_lb_pool.vault_api](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_lb_pool) | resource |
| [ibm_is_lb_pool.vault_cluster](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_lb_pool) | resource |
| [ibm_is_lb_pool_member.vault_api](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_lb_pool_member) | resource |
| [ibm_is_lb_pool_member.vault_cluster](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_lb_pool_member) | resource |
| [ibm_is_placement_group.main](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_placement_group) | resource |
| [ibm_is_security_group.lb](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group) | resource |
| [ibm_is_security_group.main](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group) | resource |
| [ibm_is_security_group_rule.egress_all](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_security_group_rule.egress_lb](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_security_group_rule.egress_lb_cluster](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_security_group_rule.ingress_ssh_cidr](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_security_group_rule.ingress_ssh_sg_ids](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_security_group_rule.ingress_vault_api](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_security_group_rule.ingress_vault_api_cidr](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_security_group_rule.ingress_vault_api_lb](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_security_group_rule.ingress_vault_api_lb_cidr](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_security_group_rule.ingress_vault_api_lb_sg_ids](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_security_group_rule.ingress_vault_api_sg_ids](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_security_group_rule.ingress_vault_cluster](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_security_group_rule.ingress_vault_cluster_lb](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_security_group_rule.ingress_vault_cluster_lb_cidr](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_security_group_rule) | resource |
| [ibm_is_subnet_reserved_ip.main](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_subnet_reserved_ip) | resource |
| [ibm_is_volume.vault_audit](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_volume) | resource |
| [ibm_is_volume.vault_data](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/is_volume) | resource |
| [ibm_resource_key.vault_snapshot](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/resource_key) | resource |
| [ibm_sm_arbitrary_secret.vault_snapshot_hmac_key](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/sm_arbitrary_secret) | resource |
| [ibm_sm_secret_group.operator](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/resources/sm_secret_group) | resource |
| [ibm_is_images.stock](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/data-sources/is_images) | data source |
| [ibm_is_subnet.lb](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/data-sources/is_subnet) | data source |
| [ibm_is_subnet.vault](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/data-sources/is_subnet) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_cloud_logs_instance_crn"></a> [cloud\_logs\_instance\_crn](#input\_cloud\_logs\_instance\_crn) | (required) CRN of the IBM Cloud Logs instance the Vault nodes send their startup log, Vault's log and Vault's audit log to. | `string` | n/a | yes |
| <a name="input_net_lb_subnet_ids"></a> [net\_lb\_subnet\_ids](#input\_net\_lb\_subnet\_ids) | The subnet IDs in the VPC to host the load balancer in. Vault takes the client address from connections that arrive from these subnets, so use subnets that hold nothing but the load balancer. | `list(string)` | n/a | yes |
| <a name="input_net_vault_subnet_ids"></a> [net\_vault\_subnet\_ids](#input\_net\_vault\_subnet\_ids) | (required) The subnet IDs in the VPC to host the Vault servers in, one for each zone. Nodes are placed in the subnets in turn. | `list(string)` | n/a | yes |
| <a name="input_net_vpc_id"></a> [net\_vpc\_id](#input\_net\_vpc\_id) | (required) The VPC ID to host the cluster in | `string` | n/a | yes |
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
| <a name="output_crypto_inventory"></a> [crypto\_inventory](#output\_crypto\_inventory) | Cryptographic settings and key/certificate references used by this deployment (no secret values). |
| <a name="output_vault_cli_config"></a> [vault\_cli\_config](#output\_vault\_cli\_config) | Environment variables to configure the Vault CLI |
| <a name="output_vault_cluster_listener_id"></a> [vault\_cluster\_listener\_id](#output\_vault\_cluster\_listener\_id) | ID of the Vault cluster port (8201) listener |
| <a name="output_vault_cluster_pool_id"></a> [vault\_cluster\_pool\_id](#output\_vault\_cluster\_pool\_id) | ID of the Vault cluster port (8201) pool |
| <a name="output_vault_load_balancer_name"></a> [vault\_load\_balancer\_name](#output\_vault\_load\_balancer\_name) | The DNS name of the load balancer. |
| <a name="output_vault_load_balancer_security_group_id"></a> [vault\_load\_balancer\_security\_group\_id](#output\_vault\_load\_balancer\_security\_group\_id) | The ID of the load balancer security group. Allow ingress to this group on 8200 (or specified `var.vault_port_api`) to access Vault through the LB. |
| <a name="output_vault_snapshot_hmac_key_secret_crn"></a> [vault\_snapshot\_hmac\_key\_secret\_crn](#output\_vault\_snapshot\_hmac\_key\_secret\_crn) | CRN of the Secrets Manager secret holding the HMAC credentials for Vault automated snapshots. |
<!-- END_TF_DOCS -->
