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
    vault_node_api_key       = ibm_iam_service_api_key.vault.apikey,
    sm_region                = local.sm_region,
    friendly_name_prefix     = var.friendly_name_prefix,
    cloud_logs_ingress_host  = local.cloud_logs_ingress_host,
    cloud_logs_agent_version = var.cloud_logs_agent_version,
    sm_instance_guid         = local.sm_instance_guid,
    sm_secret_ids            = local.sm_secret_ids,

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
    retry_join_hosts  = ibm_is_subnet_reserved_ip.main[*].address
    # Connections from the load balancer subnets carry the client address in a PROXY protocol header.
    proxy_protocol_authorized_addrs = data.ibm_is_subnet.lb[*].ipv4_cidr_block
  }
}

# Each node keeps its address and its data and audit volumes when its instance is replaced.
resource "ibm_is_subnet_reserved_ip" "main" {
  count = var.node_count

  subnet = var.net_vault_subnet_ids[count.index % length(var.net_vault_subnet_ids)]
  name   = format("%s-%s", var.friendly_name_prefix, count.index)
}

resource "ibm_is_volume" "vault_data" {
  count = var.node_count

  # The startup script finds each volume by the start of its name.
  name           = format("vault-data-%s-%s", var.friendly_name_prefix, count.index)
  profile        = var.vm_vault_data_disk_configuration.volume_profile
  capacity       = var.vm_vault_data_disk_configuration.volume_size
  iops           = var.vm_vault_data_disk_configuration.volume_iops
  zone           = data.ibm_is_subnet.vault[count.index % length(var.net_vault_subnet_ids)].zone
  encryption_key = var.vm_volume_encryption_key_crn
  resource_group = var.resource_group_id
  tags           = var.resource_tags
}

resource "ibm_is_volume" "vault_audit" {
  count = var.node_count

  name           = format("vault-audit-%s-%s", var.friendly_name_prefix, count.index)
  profile        = var.vm_vault_audit_disk_configuration.volume_profile
  capacity       = var.vm_vault_audit_disk_configuration.volume_size
  zone           = data.ibm_is_subnet.vault[count.index % length(var.net_vault_subnet_ids)].zone
  encryption_key = var.vm_volume_encryption_key_crn
  resource_group = var.resource_group_id
  tags           = var.resource_tags
}

resource "ibm_is_placement_group" "main" {
  name           = format("%s-pg", var.friendly_name_prefix)
  strategy       = var.placement_group_strategy
  resource_group = var.resource_group_id
  tags           = var.resource_tags
}

resource "ibm_is_instance" "main" {
  count = var.node_count

  # The instance name is the node's Raft node ID.
  name           = format("%s-%s", var.friendly_name_prefix, count.index)
  image          = local.vm_image_id
  profile        = var.vm_profile
  vpc            = var.net_vpc_id
  zone           = data.ibm_is_subnet.vault[count.index % length(var.net_vault_subnet_ids)].zone
  keys           = var.vm_ssh_key_ids
  resource_group = var.resource_group_id
  tags           = var.resource_tags

  user_data       = local.user_data_template_rendered
  placement_group = ibm_is_placement_group.main.id
  volumes         = [ibm_is_volume.vault_data[count.index].id, ibm_is_volume.vault_audit[count.index].id]

  availability_policy {
    host_failure = "restart"
  }

  metadata_service {
    enabled = true
  }

  boot_volume {
    encryption = var.vm_volume_encryption_key_crn
    profile    = var.vm_boot_disk_configuration.volume_profile
    size       = var.vm_boot_disk_configuration.volume_size
  }

  primary_network_interface {
    subnet          = var.net_vault_subnet_ids[count.index % length(var.net_vault_subnet_ids)]
    security_groups = [ibm_is_security_group.main.id]

    primary_ip {
      reserved_ip = ibm_is_subnet_reserved_ip.main[count.index].reserved_ip
    }
  }

  # Every node's startup script lists every node, and a new stock image is published for every node at once,
  # so a change to either would replace the whole cluster in one apply. A node takes a new startup script and
  # a new image when it is replaced.
  lifecycle {
    ignore_changes = [user_data, image]
  }

  depends_on = [
    ibm_iam_service_policy.vault,
    ibm_is_security_group_rule.egress_all,
  ]
}
