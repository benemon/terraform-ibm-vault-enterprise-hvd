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

resource "ibm_iam_service_policy" "vault_logs" {
  iam_id = ibm_iam_service_id.vault.iam_id
  roles  = ["Sender"]

  resources {
    service              = "logs"
    resource_instance_id = local.cloud_logs_instance_guid
  }
}

resource "ibm_iam_service_api_key" "vault" {
  name           = format("%s-vault-node", var.friendly_name_prefix)
  iam_service_id = ibm_iam_service_id.vault.iam_id
}

resource "ibm_iam_service_id" "vault_snapshot" {
  count = var.create_vault_snapshot_hmac_key ? 1 : 0

  name        = format("%s-vault-snapshot", var.friendly_name_prefix)
  description = "Identity Vault automated snapshots use to write to the snapshot bucket"
  tags        = var.resource_tags
}

resource "ibm_iam_service_policy" "vault_snapshot" {
  count = var.create_vault_snapshot_hmac_key ? 1 : 0

  iam_id = ibm_iam_service_id.vault_snapshot[0].iam_id
  roles  = ["Writer"]

  resources {
    service              = "cloud-object-storage"
    resource_instance_id = split(":", var.cos_instance_crn)[7]
    resource_type        = "bucket"
    resource             = var.snapshot_bucket_name
  }
}

resource "ibm_resource_key" "vault_snapshot" {
  count = var.create_vault_snapshot_hmac_key ? 1 : 0

  name                 = format("%s-vault-snapshot", var.friendly_name_prefix)
  resource_instance_id = var.cos_instance_crn
  # Any other role is granted on the whole instance; access comes from the bucket policy alone.
  role = "NONE"

  parameters = {
    HMAC          = true
    serviceid_crn = ibm_iam_service_id.vault_snapshot[0].crn
  }
}

# The nodes read the whole of the Vault secret group. The operator gives these credentials to Vault; no node
# fetches them, so they are kept where no node can.
resource "ibm_sm_secret_group" "operator" {
  count = var.create_vault_snapshot_hmac_key ? 1 : 0

  instance_id = local.sm_instance_guid
  region      = local.sm_region
  name        = format("%s-vault-operator", var.friendly_name_prefix)
  description = "Secrets for configuring Vault after the cluster is deployed."
}

resource "ibm_sm_arbitrary_secret" "vault_snapshot_hmac_key" {
  count = var.create_vault_snapshot_hmac_key ? 1 : 0

  instance_id     = local.sm_instance_guid
  region          = local.sm_region
  secret_group_id = ibm_sm_secret_group.operator[0].secret_group_id
  name            = format("%s-vault-snapshot-hmac-key", var.friendly_name_prefix)
  description     = "HMAC access key ID and secret access key for Vault automated snapshots, as JSON."
  payload = jsonencode({
    access_key_id     = ibm_resource_key.vault_snapshot[0].credentials["cos_hmac_keys.access_key_id"]
    secret_access_key = ibm_resource_key.vault_snapshot[0].credentials["cos_hmac_keys.secret_access_key"]
  })
}
