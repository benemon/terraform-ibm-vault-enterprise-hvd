# Snapshots Example

This example configures Vault Enterprise automated snapshots to an IBM Cloud Object Storage bucket. Apply it after the cluster has been initialized with `vault operator init`.

It needs:

* A Vault token allowed to write `sys/storage/raft/snapshot-auto/config`, set as `TF_VAR_vault_token`
* Network access from where Terraform runs to the Vault API
* A snapshot bucket, which the `terraform-ibm-prereqs` module creates with `create_snapshot_bucket`, and HMAC credentials for it in Secrets Manager, which the Vault module creates with `create_vault_snapshot_hmac_key`

The HMAC credentials are read from Secrets Manager into this configuration's state and stored by Vault.

## Usage

To run this example you need to execute:

```bash
$ terraform init
$ cp terraform.tfvars.example terraform.tfvars
# Update variable values
$ export TF_VAR_vault_token=<token>
$ terraform plan
$ terraform apply
```

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11 |
| <a name="requirement_ibm"></a> [ibm](#requirement\_ibm) | >= 2.12.0 |
| <a name="requirement_vault"></a> [vault](#requirement\_vault) | >= 5.14.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_ibm"></a> [ibm](#provider\_ibm) | >= 2.12.0 |
| <a name="provider_vault"></a> [vault](#provider\_vault) | >= 5.14.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [vault_raft_snapshot_agent_config.object_storage](https://registry.terraform.io/providers/hashicorp/vault/latest/docs/resources/raft_snapshot_agent_config) | resource |
| [ibm_sm_arbitrary_secret.snapshot_hmac_key](https://registry.terraform.io/providers/IBM-Cloud/ibm/latest/docs/data-sources/sm_arbitrary_secret) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_region"></a> [region](#input\_region) | The IBM Cloud region the snapshot bucket is in. | `string` | n/a | yes |
| <a name="input_sm_vault_snapshot_hmac_key_crn"></a> [sm\_vault\_snapshot\_hmac\_key\_crn](#input\_sm\_vault\_snapshot\_hmac\_key\_crn) | The CRN of the secret in IBM Cloud Secrets Manager holding the HMAC credentials for the snapshot bucket, as JSON with `access_key_id` and `secret_access_key`. | `string` | n/a | yes |
| <a name="input_snapshot_bucket_name"></a> [snapshot\_bucket\_name](#input\_snapshot\_bucket\_name) | Name of the Object Storage bucket for snapshots | `string` | n/a | yes |
| <a name="input_vault_address"></a> [vault\_address](#input\_vault\_address) | Address of the Vault API, reachable from where Terraform runs. | `string` | n/a | yes |
| <a name="input_vault_fqdn"></a> [vault\_fqdn](#input\_vault\_fqdn) | Fully qualified domain name in the Vault TLS certificate | `string` | n/a | yes |
| <a name="input_vault_token"></a> [vault\_token](#input\_vault\_token) | Vault token allowed to write `sys/storage/raft/snapshot-auto/config`. | `string` | n/a | yes |
| <a name="input_snapshot_interval_seconds"></a> [snapshot\_interval\_seconds](#input\_snapshot\_interval\_seconds) | Time between snapshots, in seconds | `number` | `3600` | no |
| <a name="input_snapshot_name"></a> [snapshot\_name](#input\_snapshot\_name) | Name of the automated snapshot configuration in Vault | `string` | `"object-storage"` | no |
| <a name="input_snapshot_path_prefix"></a> [snapshot\_path\_prefix](#input\_snapshot\_path\_prefix) | Prefix of the snapshot objects in the bucket | `string` | `"vault/"` | no |
| <a name="input_snapshot_retain"></a> [snapshot\_retain](#input\_snapshot\_retain) | How many snapshots to keep | `number` | `24` | no |
| <a name="input_vault_ca_cert_file"></a> [vault\_ca\_cert\_file](#input\_vault\_ca\_cert\_file) | Path to the CA certificate that signed the Vault TLS certificate. Leave null to use system CAs. | `string` | `null` | no |
<!-- END_TF_DOCS -->
