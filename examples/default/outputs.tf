# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

output "vault_cli_config" {
  value = <<-EOF
    Set the following environment variables to configure the Vault CLI:

    ${module.default_example.vault_cli_config}
  EOF
}

output "vault_snapshot_hmac_key_secret_crn" {
  description = "CRN of the Secrets Manager secret holding the HMAC credentials for Vault automated snapshots."
  value       = module.default_example.vault_snapshot_hmac_key_secret_crn
}
