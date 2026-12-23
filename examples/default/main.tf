# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

module "default_example" {
  source = "../.."

  #------------------------------------------------------------------------------
  # Common
  #------------------------------------------------------------------------------
  friendly_name_prefix = var.friendly_name_prefix
  resource_group_id    = var.resource_group_id
  vault_fqdn           = var.vault_fqdn
  vault_version        = var.vault_version

  create_vault_dns_record    = var.create_vault_dns_record
  dns_services_instance_guid = var.dns_services_instance_guid
  dns_zone_id                = var.dns_zone_id

  create_vault_public_dns_record = var.create_vault_public_dns_record
  cis_instance_crn               = var.cis_instance_crn
  cis_domain_id                  = var.cis_domain_id

  #------------------------------------------------------------------------------
  # Networking
  #------------------------------------------------------------------------------
  net_vpc_id                           = var.net_vpc_id
  load_balancing_scheme                = var.load_balancing_scheme
  net_vault_subnet_ids                 = var.net_vault_subnet_ids
  net_lb_subnet_ids                    = var.net_lb_subnet_ids
  net_ingress_lb_cidr_blocks           = var.net_ingress_lb_cidr_blocks
  net_ingress_vault_cidr_blocks        = var.net_ingress_vault_cidr_blocks
  net_ingress_ssh_cidr_blocks          = var.net_ingress_ssh_cidr_blocks
  net_ingress_ssh_security_group_ids   = var.net_ingress_ssh_security_group_ids
  net_ingress_vault_security_group_ids = var.net_ingress_vault_security_group_ids
  net_ingress_lb_security_group_ids    = var.net_ingress_lb_security_group_ids

  #------------------------------------------------------------------------------
  # IBM Cloud Secrets Manager installation secrets and Key Protect Dedicated unseal keystore
  #------------------------------------------------------------------------------
  sm_vault_license_crn          = var.sm_vault_license_crn
  sm_vault_tls_crn              = var.sm_vault_tls_crn
  sm_vault_secret_group_id      = var.sm_vault_secret_group_id
  vault_seal_pkcs11_keystore_id = var.vault_seal_pkcs11_keystore_id
  vault_seal_pkcs11_endpoint    = var.vault_seal_pkcs11_endpoint
  sm_vault_seal_pin_crn         = var.sm_vault_seal_pin_crn
  sm_vault_seal_api_key_crn     = var.sm_vault_seal_api_key_crn

  #------------------------------------------------------------------------------
  # Compute
  #------------------------------------------------------------------------------
  vm_os_distro                 = var.vm_os_distro
  vm_image_id                  = var.vm_image_id
  vm_boot_disk_configuration   = var.vm_boot_disk_configuration
  vm_ssh_key_ids               = var.vm_ssh_key_ids
  vm_volume_encryption_key_crn = var.vm_volume_encryption_key_crn
  node_count                   = var.node_count

  #------------------------------------------------------------------------------
  # Logs
  #------------------------------------------------------------------------------
  cloud_logs_instance_crn  = var.cloud_logs_instance_crn
  cloud_logs_agent_version = var.cloud_logs_agent_version

  #------------------------------------------------------------------------------
  # Snapshots
  #------------------------------------------------------------------------------
  create_vault_snapshot_hmac_key = var.create_vault_snapshot_hmac_key
  cos_instance_crn               = var.cos_instance_crn
  snapshot_bucket_name           = var.snapshot_bucket_name
  net_vault_security_group_id    = var.net_vault_security_group_id
  net_lb_security_group_id       = var.net_lb_security_group_id
}
