# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

output "vault_load_balancer_names" {
  value       = ibm_is_lb.vault_lb[*].hostname
  description = "The DNS names of the load balancers, one for each zone."
}

output "vault_load_balancer_security_group_id" {
  value       = ibm_is_security_group.lb.id
  description = "The ID of the load balancer security group. Allow ingress to this group on 8200 (or specified `var.vault_port_api`) to access Vault through the LB."
}

output "vault_cli_config" {
  description = "Environment variables to configure the Vault CLI"
  value       = <<-EOF
    %{if var.create_vault_dns_record~}
    export VAULT_ADDR=https://${var.vault_fqdn}:${var.vault_port_api}
    %{else~}
    export VAULT_ADDR=https://${ibm_is_lb.vault_lb[0].hostname}:${var.vault_port_api}
    %{endif~}
    export VAULT_TLS_SERVER_NAME=${var.vault_fqdn}
    export VAULT_CACERT=<path/to/ca-certificate>
  EOF
}

output "crypto_inventory" {
  description = "Cryptographic settings and key/certificate references used by this deployment (no secret values)."
  value = {
    cloud         = "ibm"
    vault_version = var.vault_version
    listener = {
      api_port                           = var.vault_port_api
      cluster_port                       = var.vault_port_cluster
      tls_min_version                    = var.vault_tls_min_version
      tls_cipher_suites                  = var.vault_tls_cipher_suites
      tls_disable_client_certs           = var.vault_tls_disable_client_certs
      tls_require_and_verify_client_cert = var.vault_tls_require_and_verify_client_cert
    }
    load_balancer = {
      type            = "application"
      scheme          = "internal"
      tls_termination = "passthrough"
    }
    tls_material = {
      cert                   = var.sm_vault_tls_crn
      key                    = var.sm_vault_tls_crn
      ca_bundle              = var.sm_vault_tls_crn
      startup_check_enforced = var.vault_tls_enforce_strong_keys
    }
    seal = {
      type = var.vault_seal_type
      key  = var.vault_seal_type == "pkcs11" ? var.vault_seal_pkcs11_keystore_id : null
    }
    disk_encryption = {
      key = var.vm_volume_encryption_key_crn
    }
  }
}
