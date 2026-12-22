# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

resource "ibm_iam_service_id" "vault" {
  name        = format("%s-vault-node", var.friendly_name_prefix)
  description = "Identity the Vault nodes use to read their installation secrets"
  tags        = var.resource_tags
}

resource "ibm_iam_service_policy" "vault" {
  iam_id = ibm_iam_service_id.vault.iam_id
  roles  = ["SecretsReader"]

  resources {
    service              = "secrets-manager"
    resource_instance_id = local.sm_instance_guid
    resource_type        = "secret-group"
    resource             = var.sm_vault_secret_group_id
  }
}

resource "ibm_iam_service_api_key" "vault" {
  name           = format("%s-vault-node", var.friendly_name_prefix)
  iam_service_id = ibm_iam_service_id.vault.iam_id
}
