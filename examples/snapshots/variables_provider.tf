# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

variable "region" {
  description = "The IBM Cloud region the snapshot bucket is in."
  type        = string
}

variable "vault_address" {
  description = "Address of the Vault API, reachable from where Terraform runs."
  type        = string
}

variable "vault_token" {
  description = "Vault token allowed to write `sys/storage/raft/snapshot-auto/config`."
  type        = string
  sensitive   = true
}

variable "vault_fqdn" {
  description = "Fully qualified domain name in the Vault TLS certificate"
  type        = string
}

variable "vault_ca_cert_file" {
  description = "Path to the CA certificate that signed the Vault TLS certificate. Leave null to use system CAs."
  type        = string
  default     = null
}
