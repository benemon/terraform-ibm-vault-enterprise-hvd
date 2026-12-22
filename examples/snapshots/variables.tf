# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

variable "sm_vault_snapshot_hmac_key_crn" {
  type        = string
  description = "The CRN of the secret in IBM Cloud Secrets Manager holding the HMAC credentials for the snapshot bucket, as JSON with `access_key_id` and `secret_access_key`."
  nullable    = false

  validation {
    condition     = can(regex("^crn:v1:[a-z0-9-]+:[a-z0-9-]+:secrets-manager:[a-z0-9-]+:a/[0-9a-f]+:[0-9a-f-]+:secret:[0-9a-f-]+$", var.sm_vault_snapshot_hmac_key_crn))
    error_message = "Value must be an IBM Cloud Secrets Manager secret CRN, not the secret value."
  }
}

variable "snapshot_bucket_name" {
  type        = string
  description = "Name of the Object Storage bucket for snapshots"
  nullable    = false
}

variable "snapshot_name" {
  type        = string
  description = "Name of the automated snapshot configuration in Vault"
  default     = "object-storage"
}

variable "snapshot_interval_seconds" {
  type        = number
  description = "Time between snapshots, in seconds"
  default     = 3600
}

variable "snapshot_retain" {
  type        = number
  description = "How many snapshots to keep"
  default     = 24
}

variable "snapshot_path_prefix" {
  type        = string
  description = "Prefix of the snapshot objects in the bucket"
  default     = "vault/"
}
