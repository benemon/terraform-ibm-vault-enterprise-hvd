# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

provider "ibm" {
  region = var.region
}

provider "vault" {
  address         = var.vault_address
  token           = var.vault_token
  tls_server_name = var.vault_fqdn
  ca_cert_file    = var.vault_ca_cert_file
}
