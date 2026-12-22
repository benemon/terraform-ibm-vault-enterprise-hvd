# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

locals {
  # crn:v1:bluemix:public:secrets-manager:<region>:a/<account>:<instance guid>:secret:<secret id>
  sm_vault_license = split(":", var.sm_vault_license_crn)
  sm_region        = local.sm_vault_license[5]
  sm_instance_guid = local.sm_vault_license[7]

  sm_secret_ids = {
    license      = local.sm_vault_license[9]
    tls          = split(":", var.sm_vault_tls_crn)[9]
    seal_pin     = var.sm_vault_seal_pin_crn == null ? "" : split(":", var.sm_vault_seal_pin_crn)[9]
    seal_api_key = var.sm_vault_seal_api_key_crn == null ? "" : split(":", var.sm_vault_seal_api_key_crn)[9]
  }
}
