# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

locals {
  # crn:v1:bluemix:public:secrets-manager:<region>:a/<account>:<instance guid>:secret:<secret id>
  sm_vault_snapshot_hmac_key = split(":", var.sm_vault_snapshot_hmac_key_crn)
  snapshot_hmac_key          = jsondecode(data.ibm_sm_arbitrary_secret.snapshot_hmac_key.payload)
}

data "ibm_sm_arbitrary_secret" "snapshot_hmac_key" {
  region      = local.sm_vault_snapshot_hmac_key[5]
  instance_id = local.sm_vault_snapshot_hmac_key[7]
  secret_id   = local.sm_vault_snapshot_hmac_key[9]
}

# Vault writes snapshots through the S3 API, which Object Storage authenticates with HMAC keys only.
resource "vault_raft_snapshot_agent_config" "object_storage" {
  name             = var.snapshot_name
  interval_seconds = var.snapshot_interval_seconds
  retain           = var.snapshot_retain
  path_prefix      = var.snapshot_path_prefix
  storage_type     = "aws-s3"

  aws_s3_bucket            = var.snapshot_bucket_name
  aws_s3_region            = var.region
  aws_s3_endpoint          = "https://s3.direct.${var.region}.cloud-object-storage.appdomain.cloud"
  aws_s3_force_path_style  = true
  aws_access_key_id        = local.snapshot_hmac_key.access_key_id
  aws_secret_access_key_wo = local.snapshot_hmac_key.secret_access_key
}
