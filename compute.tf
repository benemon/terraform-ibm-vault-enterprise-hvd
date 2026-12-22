# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

locals {
  vault_install_tpl           = var.custom_startup_script_template != null ? "${path.cwd}/templates/${var.custom_startup_script_template}" : "${path.module}/templates/install-vault.sh.tpl"
  user_data_template_rendered = templatefile(local.vault_install_tpl, local.vault_user_data_template_vars)
  vault_user_data_template_vars = {
    # system paths and settings
    systemd_dir              = var.systemd_dir,
    vault_dir_bin            = var.vault_dir_bin,
    vault_dir_config         = var.vault_dir_config,
    vault_dir_home           = var.vault_dir_home,
    vault_dir_logs           = var.vault_dir_logs,
    vault_user_name          = var.vault_user_name,
    vault_group_name         = var.vault_group_name,
    additional_package_names = join(" ", var.additional_package_names)

    # installation secrets
    vault_node_api_key = ibm_iam_service_api_key.vault.apikey,
    sm_region          = local.sm_region,
    sm_instance_guid   = local.sm_instance_guid,
    sm_secret_ids      = local.sm_secret_ids,

    # Vault settings
    vault_fqdn                               = var.vault_fqdn,
    vault_version                            = var.vault_version,
    vault_disable_mlock                      = var.vault_disable_mlock,
    vault_enable_ui                          = var.vault_enable_ui,
    vault_default_lease_ttl_duration         = var.vault_default_lease_ttl_duration,
    vault_max_lease_ttl_duration             = var.vault_max_lease_ttl_duration,
    vault_port_api                           = var.vault_port_api,
    vault_port_cluster                       = var.vault_port_cluster,
    vault_telemetry_config                   = var.vault_telemetry_config == null ? {} : var.vault_telemetry_config,
    vault_tls_require_and_verify_client_cert = var.vault_tls_require_and_verify_client_cert,
    vault_tls_disable_client_certs           = var.vault_tls_disable_client_certs,
    vault_tls_min_version                    = var.vault_tls_min_version == null ? "" : var.vault_tls_min_version,
    vault_tls_cipher_suites                  = var.vault_tls_cipher_suites == null ? "" : join(",", var.vault_tls_cipher_suites),
    vault_tls_enforce_strong_keys            = var.vault_tls_enforce_strong_keys,
    vault_seal_type                          = var.vault_seal_type,
    vault_seal_pkcs11_keystore_id            = var.vault_seal_pkcs11_keystore_id == null ? "" : var.vault_seal_pkcs11_keystore_id,
    vault_seal_pkcs11_endpoint               = var.vault_seal_pkcs11_endpoint == null ? "" : var.vault_seal_pkcs11_endpoint,
    vault_seal_pkcs11_library_version        = var.vault_seal_pkcs11_library_version,
    vault_raft_performance_multiplier        = var.vault_raft_performance_multiplier

    vault_plugin_urls = var.vault_plugin_urls
    retry_join_hosts  = ibm_is_lb.vault_lb[*].hostname
  }
}

resource "ibm_is_instance_template" "main" {
  count = length(var.net_vault_subnet_ids)

  image          = var.vm_image_id
  profile        = var.vm_profile
  vpc            = var.net_vpc_id
  zone           = data.ibm_is_subnet.vault[count.index].zone
  keys           = var.vm_ssh_key_ids
  resource_group = var.resource_group_id

  user_data       = local.user_data_template_rendered
  placement_group = ibm_is_placement_group.main.id

  metadata_service {
    enabled = true
  }

  primary_network_interface {
    subnet          = var.net_vault_subnet_ids[count.index]
    security_groups = [ibm_is_security_group.main.id]
  }

  boot_volume {
    encryption = var.vm_volume_encryption_key_crn
  }

  # vault-data
  volume_attachments {
    name                             = "vault-data"
    delete_volume_on_instance_delete = true

    volume_prototype {
      profile        = var.vm_vault_data_disk_configuration.volume_profile
      capacity       = var.vm_vault_data_disk_configuration.volume_size
      iops           = var.vm_vault_data_disk_configuration.volume_iops
      encryption_key = var.vm_volume_encryption_key_crn
    }
  }

  # vault-audit
  volume_attachments {
    name                             = "vault-audit"
    delete_volume_on_instance_delete = true

    volume_prototype {
      profile        = var.vm_vault_audit_disk_configuration.volume_profile
      capacity       = var.vm_vault_audit_disk_configuration.volume_size
      encryption_key = var.vm_volume_encryption_key_crn
    }
  }

  # A template cannot be deleted while an instance group uses it, and it has no name so that its replacement
  # can exist beside it. IBM Cloud generates the name.
  lifecycle {
    create_before_destroy = true
    ignore_changes        = [name]
  }
}

resource "ibm_is_placement_group" "main" {
  name           = format("%s-pg", var.friendly_name_prefix)
  strategy       = var.placement_group_strategy
  resource_group = var.resource_group_id
  tags           = var.resource_tags
}

resource "ibm_is_instance_group" "main" {
  count = length(var.net_vault_subnet_ids)

  name              = format("%s-%s", var.friendly_name_prefix, data.ibm_is_subnet.vault[count.index].zone)
  instance_template = ibm_is_instance_template.main[count.index].id
  instance_count    = var.node_count / length(var.net_vault_subnet_ids)
  subnets           = [var.net_vault_subnet_ids[count.index]]
  resource_group    = var.resource_group_id
  tags              = var.resource_tags

  load_balancer      = ibm_is_lb.vault_lb[count.index].id
  load_balancer_pool = ibm_is_lb_pool.vault_api[count.index].pool_id
  application_port   = var.vault_port_api

  depends_on = [
    ibm_is_lb_listener.vault_api,
    ibm_iam_service_policy.vault,
    ibm_is_security_group_rule.egress_all,
  ]
}
