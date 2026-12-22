# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

output "vault_load_balancer_name" {
  value       = ibm_is_lb.vault_lb.hostname
  description = "The DNS name of the load balancer."
}

output "vault_load_balancer_security_group_id" {
  value       = ibm_is_security_group.lb.id
  description = "The ID of the load balancer security group. Allow ingress to this group on 8200 (or specified `var.vault_port_api`) to access Vault through the LB."
}

output "vault_cli_config" {
  description = "Environment variables to configure the Vault CLI"
  value       = <<-EOF
    export VAULT_ADDR=https://${ibm_is_lb.vault_lb.hostname}:${var.vault_port_api}
    export VAULT_TLS_SERVER_NAME=${var.vault_fqdn}
    export VAULT_CACERT=<path/to/ca-certificate>
  EOF
}

output "vault_cluster_pool_id" {
  description = "ID of the Vault cluster port (8201) pool"
  value       = var.enable_vault_cluster_port_listener ? ibm_is_lb_pool.vault_cluster[0].pool_id : null
}

output "vault_cluster_listener_id" {
  description = "ID of the Vault cluster port (8201) listener"
  value       = var.enable_vault_cluster_port_listener ? ibm_is_lb_listener.vault_cluster[0].listener_id : null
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
      scheme          = lower(var.load_balancing_scheme)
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

output "vault_snapshot_hmac_key_secret_crn" {
  description = "CRN of the Secrets Manager secret holding the HMAC credentials for Vault automated snapshots."
  value       = try(ibm_sm_arbitrary_secret.vault_snapshot_hmac_key[0].crn, null)
}
