# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

mock_provider "ibm" {
  # The startup script takes the node API key and the nodes' reserved addresses, which are known after apply.
  mock_resource "ibm_iam_service_api_key" {
    override_during = plan
    defaults = {
      apikey = "mock-api-key"
    }
  }

  mock_resource "ibm_is_subnet_reserved_ip" {
    override_during = plan
    defaults = {
      address     = "10.0.1.10"
      reserved_ip = "0000-00000000-0000-0000-0000-0000000000aa"
    }
  }

  mock_resource "ibm_is_lb" {
    override_during = plan
    defaults = {
      hostname = "mock-eu-gb.lb.appdomain.cloud"
    }
  }
}

override_data {
  target = data.ibm_is_subnet.vault[0]
  values = {
    zone            = "eu-gb-1"
    ipv4_cidr_block = "10.0.1.0/24"
  }
}

override_data {
  target = data.ibm_is_subnet.vault[1]
  values = {
    zone            = "eu-gb-2"
    ipv4_cidr_block = "10.0.2.0/24"
  }
}

override_data {
  target = data.ibm_is_subnet.vault[2]
  values = {
    zone            = "eu-gb-3"
    ipv4_cidr_block = "10.0.3.0/24"
  }
}

override_data {
  target = data.ibm_is_subnet.lb[0]
  values = {
    zone            = "eu-gb-1"
    ipv4_cidr_block = "10.0.4.0/24"
  }
}

override_data {
  target = data.ibm_is_subnet.lb[1]
  values = {
    zone            = "eu-gb-2"
    ipv4_cidr_block = "10.0.5.0/24"
  }
}

override_data {
  target = data.ibm_is_subnet.lb[2]
  values = {
    zone            = "eu-gb-3"
    ipv4_cidr_block = "10.0.6.0/24"
  }
}

override_resource {
  target          = ibm_is_subnet_reserved_ip.main[0]
  override_during = plan
  values = {
    address     = "10.0.1.10"
    reserved_ip = "reserved-ip-0"
  }
}

override_resource {
  target          = ibm_is_volume.vault_data[0]
  override_during = plan
  values = {
    id = "volume-data-0"
  }
}

override_resource {
  target          = ibm_is_volume.vault_audit[0]
  override_during = plan
  values = {
    id = "volume-audit-0"
  }
}

override_resource {
  target          = ibm_is_subnet_reserved_ip.main[1]
  override_during = plan
  values = {
    address     = "10.0.2.10"
    reserved_ip = "reserved-ip-1"
  }
}

override_resource {
  target          = ibm_is_volume.vault_data[1]
  override_during = plan
  values = {
    id = "volume-data-1"
  }
}

override_resource {
  target          = ibm_is_volume.vault_audit[1]
  override_during = plan
  values = {
    id = "volume-audit-1"
  }
}

override_resource {
  target          = ibm_is_subnet_reserved_ip.main[2]
  override_during = plan
  values = {
    address     = "10.0.3.10"
    reserved_ip = "reserved-ip-2"
  }
}

override_resource {
  target          = ibm_is_volume.vault_data[2]
  override_during = plan
  values = {
    id = "volume-data-2"
  }
}

override_resource {
  target          = ibm_is_volume.vault_audit[2]
  override_during = plan
  values = {
    id = "volume-audit-2"
  }
}

override_resource {
  target          = ibm_is_subnet_reserved_ip.main[3]
  override_during = plan
  values = {
    address     = "10.0.1.11"
    reserved_ip = "reserved-ip-3"
  }
}

override_resource {
  target          = ibm_is_volume.vault_data[3]
  override_during = plan
  values = {
    id = "volume-data-3"
  }
}

override_resource {
  target          = ibm_is_volume.vault_audit[3]
  override_during = plan
  values = {
    id = "volume-audit-3"
  }
}

override_resource {
  target          = ibm_is_subnet_reserved_ip.main[4]
  override_during = plan
  values = {
    address     = "10.0.2.11"
    reserved_ip = "reserved-ip-4"
  }
}

override_resource {
  target          = ibm_is_volume.vault_data[4]
  override_during = plan
  values = {
    id = "volume-data-4"
  }
}

override_resource {
  target          = ibm_is_volume.vault_audit[4]
  override_during = plan
  values = {
    id = "volume-audit-4"
  }
}

override_resource {
  target          = ibm_is_subnet_reserved_ip.main[5]
  override_during = plan
  values = {
    address     = "10.0.3.11"
    reserved_ip = "reserved-ip-5"
  }
}

override_resource {
  target          = ibm_is_volume.vault_data[5]
  override_during = plan
  values = {
    id = "volume-data-5"
  }
}

override_resource {
  target          = ibm_is_volume.vault_audit[5]
  override_during = plan
  values = {
    id = "volume-audit-5"
  }
}

override_resource {
  target          = ibm_is_security_group.main
  override_during = plan
  values = {
    id = "security-group-main"
  }
}

override_resource {
  target          = ibm_is_security_group.lb
  override_during = plan
  values = {
    id = "security-group-lb"
  }
}

variables {
  resource_group_id             = "0123456789abcdef0123456789abcdef"
  vault_fqdn                    = "vault.example.com"
  sm_vault_license_crn          = "crn:v1:bluemix:public:secrets-manager:eu-gb:a/0123456789abcdef0123456789abcdef:11111111-2222-3333-4444-555555555555:secret:aaaaaaaa-0000-0000-0000-000000000001"
  sm_vault_tls_crn              = "crn:v1:bluemix:public:secrets-manager:eu-gb:a/0123456789abcdef0123456789abcdef:11111111-2222-3333-4444-555555555555:secret:aaaaaaaa-0000-0000-0000-000000000002"
  sm_vault_seal_pin_crn         = "crn:v1:bluemix:public:secrets-manager:eu-gb:a/0123456789abcdef0123456789abcdef:11111111-2222-3333-4444-555555555555:secret:aaaaaaaa-0000-0000-0000-000000000003"
  sm_vault_seal_api_key_crn     = "crn:v1:bluemix:public:secrets-manager:eu-gb:a/0123456789abcdef0123456789abcdef:11111111-2222-3333-4444-555555555555:secret:aaaaaaaa-0000-0000-0000-000000000004"
  sm_vault_secret_group_id      = "bbbbbbbb-0000-0000-0000-000000000001"
  vault_seal_pkcs11_keystore_id = "cccccccc-0000-0000-0000-000000000001"
  vault_seal_pkcs11_endpoint    = "dddddddd-0000-0000-0000-000000000001.p11.private.eu-gb.kms.appdomain.cloud:50011"
  net_vpc_id                    = "r018-00000000-0000-0000-0000-000000000000"
  net_vault_subnet_ids          = ["0000-00000000-0000-0000-0000-000000000001", "0000-00000000-0000-0000-0000-000000000002", "0000-00000000-0000-0000-0000-000000000003"]
  net_lb_subnet_ids             = ["0000-00000000-0000-0000-0000-000000000004", "0000-00000000-0000-0000-0000-000000000005", "0000-00000000-0000-0000-0000-000000000006"]
  vm_image_id                   = "r018-00000000-0000-0000-0000-000000000001"
  cloud_logs_instance_crn       = "crn:v1:bluemix:public:logs:eu-gb:a/0123456789abcdef0123456789abcdef:77777777-2222-3333-4444-555555555555::"
  vm_ssh_key_ids                = ["r018-00000000-0000-0000-0000-000000000002"]
}

run "startup_script_shell_safety" {
  command = plan

  assert {
    condition     = strcontains(local.user_data_template_rendered, "set -Eeuo pipefail") && strcontains(local.user_data_template_rendered, "trap 'log \"ERROR\" \"Command failed at line $LINENO (exit $?)\"' ERR")
    error_message = "The startup script must use set -Eeuo pipefail and the line-number ERR trap."
  }

  assert {
    condition     = !can(regex("set -[a-zA-Z]*x", local.user_data_template_rendered))
    error_message = "The startup script must not enable shell tracing."
  }
}

run "node_credential_used_in_one_function" {
  command = plan

  assert {
    condition     = length(regexall("mock-api-key", local.user_data_template_rendered)) == 1 && can(regex("function get_iam_token \\{[^}]*\ndata-urlencode = \"apikey=mock-api-key\"\n", local.user_data_template_rendered))
    error_message = "The node API key must be used once, in the request body get_iam_token writes for curl, and never in a URL."
  }
}

run "secret_reference_rejects_secret_value" {
  command = plan

  variables {
    sm_vault_tls_crn = "-----BEGIN PRIVATE KEY-----"
  }

  expect_failures = [var.sm_vault_tls_crn]
}

run "pkcs11_seal_requires_hsm_build" {
  command = plan

  variables {
    vault_version = "2.2.3+ent"
  }

  expect_failures = [var.vault_version]
}

run "pkcs11_seal_requires_keystore" {
  command = plan

  variables {
    vault_seal_pkcs11_keystore_id = null
  }

  expect_failures = [var.vault_seal_pkcs11_keystore_id]
}

run "shamir_seal_renders_no_seal_stanza" {
  command = plan

  variables {
    vault_seal_type               = "shamir"
    vault_version                 = "2.2.3+ent"
    vault_seal_pkcs11_keystore_id = null
    vault_seal_pkcs11_endpoint    = null
    sm_vault_seal_pin_crn         = null
    sm_vault_seal_api_key_crn     = null
  }

  assert {
    condition     = !strcontains(local.user_data_template_rendered, "seal \"pkcs11\"") && !strcontains(local.user_data_template_rendered, "install_pkcs11_library")
    error_message = "The startup script must not configure the PKCS #11 seal when the seal type is shamir."
  }
}

run "node_count_must_divide_by_subnets" {
  command = plan

  variables {
    node_count = 4
  }

  expect_failures = [var.node_count]
}

run "node_policy_is_scoped_to_the_secret_group" {
  command = plan

  assert {
    condition     = ibm_iam_service_policy.vault.roles == tolist(["SecretsReader"]) && ibm_iam_service_policy.vault.resources[0].resource_type == "secret-group" && ibm_iam_service_policy.vault.resources[0].resource == var.sm_vault_secret_group_id && ibm_iam_service_policy.vault.resources[0].resource_instance_id == "11111111-2222-3333-4444-555555555555"
    error_message = "The node service ID must be able to read the Vault secret group only."
  }
}

run "pkcs11_seal_requires_endpoint_pin_and_api_key" {
  command = plan

  variables {
    vault_seal_pkcs11_endpoint = null
    sm_vault_seal_pin_crn      = null
    sm_vault_seal_api_key_crn  = null
  }

  expect_failures = [var.vault_seal_pkcs11_endpoint, var.sm_vault_seal_pin_crn, var.sm_vault_seal_api_key_crn]
}

run "secrets_must_share_one_secrets_manager_instance" {
  command = plan

  variables {
    sm_vault_tls_crn = "crn:v1:bluemix:public:secrets-manager:eu-gb:a/0123456789abcdef0123456789abcdef:99999999-2222-3333-4444-555555555555:secret:aaaaaaaa-0000-0000-0000-000000000002"
  }

  expect_failures = [var.sm_vault_tls_crn]
}

run "power_spread_holds_four_nodes" {
  command = plan

  variables {
    placement_group_strategy = "power_spread"
  }

  expect_failures = [var.placement_group_strategy]
}

run "health_check_interval_limited_to_sixty_seconds" {
  command = plan

  variables {
    health_check_interval = 61
  }

  expect_failures = [var.health_check_interval]
}

run "nodes_spread_evenly_over_the_subnets" {
  command = plan

  assert {
    condition     = length(ibm_is_instance.main) == 6 && alltrue([for i, instance in ibm_is_instance.main : instance.primary_network_interface[0].subnet == var.net_vault_subnet_ids[i % 3] && instance.zone == "eu-gb-${i % 3 + 1}"])
    error_message = "Nodes must be placed in the subnets in turn, two for each zone by default."
  }

  assert {
    condition     = alltrue([for i, instance in ibm_is_instance.main : instance.name == "vault-${i}" && instance.availability_policy[0].host_failure == "restart"])
    error_message = "Each instance must carry its node number in its name and restart on host failure."
  }

  assert {
    condition     = alltrue([for i, instance in ibm_is_instance.main : ibm_is_subnet_reserved_ip.main[i].subnet == instance.primary_network_interface[0].subnet && instance.primary_network_interface[0].primary_ip[0].reserved_ip == "reserved-ip-${i}" && ibm_is_volume.vault_data[i].zone == instance.zone && ibm_is_volume.vault_audit[i].zone == instance.zone])
    error_message = "Each node's reserved address and volumes must be in the same subnet and zone as its instance."
  }
}

run "volumes_are_separate_from_the_instances" {
  command = plan

  assert {
    condition     = length(ibm_is_volume.vault_data) == 6 && length(ibm_is_volume.vault_audit) == 6 && alltrue([for i, volume in ibm_is_volume.vault_data : volume.name == "vault-data-vault-${i}"])
    error_message = "Each node must have its own data and audit volume, named so that the startup script can find it."
  }

  assert {
    condition     = alltrue([for i, instance in ibm_is_instance.main : toset(instance.volumes) == toset(["volume-data-${i}", "volume-audit-${i}"])])
    error_message = "Each instance must attach its own data and audit volume and no other."
  }

  assert {
    condition     = strcontains(local.user_data_template_rendered, "blkid -o value -s TYPE") && strcontains(local.user_data_template_rendered, "node_id                = \"$NODE_NAME\"")
    error_message = "The startup script must keep an existing file system and use the instance name as the Raft node ID."
  }
}

run "nodes_join_each_other_by_reserved_address" {
  command = plan

  assert {
    condition     = alltrue([for reserved_ip in ibm_is_subnet_reserved_ip.main : length(regexall("leader_api_addr       = \"https://${reserved_ip.address}:8200\"", local.user_data_template_rendered)) == 1]) && length(distinct(ibm_is_subnet_reserved_ip.main[*].address)) == 6
    error_message = "Each node must list every node's reserved address once for retry_join."
  }

  assert {
    condition     = !strcontains(local.user_data_template_rendered, "mock-eu-gb.lb.appdomain.cloud")
    error_message = "Nodes must not join through the load balancer."
  }
}

run "one_load_balancer_over_the_lb_subnets" {
  command = plan

  assert {
    condition     = ibm_is_lb.vault_lb.type == "private" && toset(ibm_is_lb.vault_lb.subnets) == toset(var.net_lb_subnet_ids)
    error_message = "One private load balancer must sit on the load balancer subnets."
  }

  assert {
    condition     = length(ibm_is_lb_pool_member.vault_api) == 6 && alltrue([for i, member in ibm_is_lb_pool_member.vault_api : member.target_address == ibm_is_subnet_reserved_ip.main[i].address && member.port == 8200])
    error_message = "Every node must be a member of the API pool by its own reserved address."
  }

  assert {
    condition     = length(ibm_is_lb_listener.vault_cluster) == 0 && length(ibm_is_lb_pool_member.vault_cluster) == 0 && output.vault_cluster_listener_id == null
    error_message = "The cluster port listener must be off by default."
  }
}

run "health_check_statuses" {
  command = plan

  assert {
    condition     = toset(ibm_is_lb_pool.vault_api.health_monitor[0].response[0].codes) == toset(["200", "429", "473", "501"]) && ibm_is_lb_pool.vault_api.health_monitor_url == "/v1/sys/health"
    error_message = "The API pool must take active, standby, performance standby and uninitialized nodes, and no sealed node."
  }
}

run "client_address_through_proxy_protocol" {
  command = plan

  assert {
    condition     = ibm_is_lb_pool.vault_api.proxy_protocol == "v2"
    error_message = "The API pool must send the PROXY protocol header."
  }

  assert {
    condition     = strcontains(local.user_data_template_rendered, "proxy_protocol_behavior            = \"allow_authorized\"") && strcontains(local.user_data_template_rendered, "proxy_protocol_authorized_addrs    = \"10.0.4.0/24,10.0.5.0/24,10.0.6.0/24\"")
    error_message = "Vault must take the client address only from connections that arrive from the load balancer subnets."
  }
}

run "external_load_balancer" {
  command = plan

  variables {
    load_balancing_scheme = "EXTERNAL"
  }

  assert {
    condition     = ibm_is_lb.vault_lb.type == "public" && output.crypto_inventory.load_balancer.scheme == "external"
    error_message = "The EXTERNAL scheme must create a public load balancer."
  }
}

run "cluster_port_listener" {
  command = plan

  variables {
    enable_vault_cluster_port_listener = true
    net_ingress_lb_cluster_cidr_blocks = ["10.1.0.0/16"]
  }

  assert {
    condition     = ibm_is_lb_listener.vault_cluster[0].port == 8201 && length(ibm_is_lb_pool_member.vault_cluster) == 6 && alltrue([for i, member in ibm_is_lb_pool_member.vault_cluster : member.target_address == ibm_is_subnet_reserved_ip.main[i].address && member.port == 8201])
    error_message = "The cluster port listener must have its own pool with every node as a member by its own reserved address."
  }

  assert {
    condition     = ibm_is_lb_pool.vault_cluster[0].health_monitor_port == 8200 && ibm_is_lb_pool.vault_cluster[0].health_monitor[0].response[0].codes == tolist(["200"]) && ibm_is_lb_pool.vault_cluster[0].proxy_protocol == "disabled"
    error_message = "The cluster pool must pass only the active node, checked on the API port, and must not send the PROXY protocol header."
  }

  assert {
    condition     = length(ibm_is_security_group_rule.ingress_vault_cluster_lb_cidr) == 1 && ibm_is_security_group_rule.ingress_vault_cluster_lb_cidr[0].remote == "10.1.0.0/16" && ibm_is_security_group_rule.ingress_vault_cluster_lb[0].remote == "security-group-lb"
    error_message = "The cluster port must be opened from the given CIDR blocks to the load balancer and from the load balancer to the nodes."
  }
}

run "cluster_port_listener_requires_cidr_blocks" {
  command = plan

  variables {
    enable_vault_cluster_port_listener = true
  }

  expect_failures = [var.enable_vault_cluster_port_listener]
}

run "node_ports_open_to_nodes_and_the_load_balancer_only" {
  command = plan

  assert {
    condition     = ibm_is_security_group_rule.ingress_vault_cluster.remote == "security-group-main" && ibm_is_security_group_rule.ingress_vault_api.remote == "security-group-main" && ibm_is_security_group_rule.ingress_vault_api_lb.remote == "security-group-lb"
    error_message = "By default the API and cluster ports must be open to the Vault nodes and the load balancer only."
  }

  assert {
    condition     = length(ibm_is_security_group_rule.ingress_vault_api_cidr) == 0 && length(ibm_is_security_group_rule.ingress_vault_api_lb_cidr) == 0 && length(ibm_is_security_group_rule.ingress_ssh_cidr) == 0
    error_message = "No CIDR block may be admitted unless one is given."
  }
}

run "load_balancer_subnets_must_not_hold_vault_nodes" {
  command = plan

  variables {
    net_lb_subnet_ids = ["0000-00000000-0000-0000-0000-000000000001", "0000-00000000-0000-0000-0000-000000000005", "0000-00000000-0000-0000-0000-000000000006"]
  }

  expect_failures = [var.net_lb_subnet_ids]
}

run "rhel_and_ubuntu_are_installed_with_their_own_packages" {
  command = plan

  assert {
    condition     = can(regex("apt-get install -y \\$REQUIRED_PACKAGES gnupg libltdl7 ", local.user_data_template_rendered)) && can(regex("dnf install -y \\$REQUIRED_PACKAGES gnupg2 libtool-ltdl ", local.user_data_template_rendered))
    error_message = "Ubuntu and Red Hat Enterprise Linux each need their own package names for GnuPG and libltdl."
  }
}

run "public_certificate_is_trusted_through_system_roots" {
  command = plan

  assert {
    condition     = can(regex("== \"public_cert\" \\]\\]; then\n    rm -f \"\\$VAULT_DIR_TLS/ca.pem\"\n    install_tls_refresh", local.user_data_template_rendered))
    error_message = "A public certificate must leave no CA bundle, so that joins verify against the system roots, and must install the refresh timer."
  }

  assert {
    condition     = can(regex("jq -r '.certificate' ", local.user_data_template_rendered)) && !strcontains(local.user_data_template_rendered, ".certificate, .intermediate")
    error_message = "A public certificate already carries its chain; the intermediate must not be appended to it."
  }
}

run "no_public_dns_record_by_default" {
  command = plan

  assert {
    condition     = length(ibm_cis_dns_record.vault) == 0
    error_message = "A Cloud Internet Services record must be created only on request."
  }
}

run "public_dns_record_points_at_the_load_balancer" {
  command = plan

  variables {
    create_vault_public_dns_record = true
    cis_instance_crn               = "crn:v1:bluemix:public:internet-svcs:global:a/0123456789abcdef0123456789abcdef:11111111-2222-3333-4444-555555555555::"
    cis_domain_id                  = "0123456789abcdef0123456789abcdef"
  }

  assert {
    condition     = ibm_cis_dns_record.vault[0].type == "CNAME" && ibm_cis_dns_record.vault[0].name == var.vault_fqdn && ibm_cis_dns_record.vault[0].content == ibm_is_lb.vault_lb.hostname && ibm_cis_dns_record.vault[0].proxied == false
    error_message = "The public record must be an unproxied CNAME from vault_fqdn to the load balancer."
  }
}

run "public_dns_record_requires_instance_and_domain" {
  command = plan

  variables {
    create_vault_public_dns_record = true
  }

  expect_failures = [var.cis_instance_crn, var.cis_domain_id]
}

run "no_snapshot_credentials_by_default" {
  command = plan

  assert {
    condition     = length(ibm_resource_key.vault_snapshot) == 0 && length(ibm_iam_service_id.vault_snapshot) == 0
    error_message = "Snapshot credentials must be created only on request."
  }
}

run "snapshot_credentials_write_to_one_bucket_only" {
  command = plan

  # The group's ID is unknown at plan; a known one lets the plan show which group the secret goes in.
  override_resource {
    target          = ibm_sm_secret_group.operator
    override_during = plan
    values = {
      secret_group_id = "99999999-0000-0000-0000-000000000009"
    }
  }

  variables {
    create_vault_snapshot_hmac_key = true
    cos_instance_crn               = "crn:v1:bluemix:public:cloud-object-storage:global:a/0123456789abcdef0123456789abcdef:99999999-8888-7777-6666-555555555555::"
    snapshot_bucket_name           = "mock-snapshot-bucket"
  }

  assert {
    condition     = ibm_resource_key.vault_snapshot[0].role == "NONE" && ibm_resource_key.vault_snapshot[0].parameters.HMAC == "true"
    error_message = "The HMAC credentials must carry no role of their own: any other role is granted on the whole instance."
  }

  assert {
    condition     = ibm_iam_service_policy.vault_snapshot[0].roles == tolist(["Writer"]) && ibm_iam_service_policy.vault_snapshot[0].resources[0].resource_type == "bucket" && ibm_iam_service_policy.vault_snapshot[0].resources[0].resource == "mock-snapshot-bucket" && ibm_iam_service_policy.vault_snapshot[0].resources[0].resource_instance_id == "99999999-8888-7777-6666-555555555555"
    error_message = "The snapshot identity must hold Writer on the snapshot bucket and nothing else."
  }

  assert {
    condition     = ibm_sm_arbitrary_secret.vault_snapshot_hmac_key[0].secret_group_id == ibm_sm_secret_group.operator[0].secret_group_id && ibm_sm_arbitrary_secret.vault_snapshot_hmac_key[0].secret_group_id != var.sm_vault_secret_group_id
    error_message = "The HMAC credentials must be stored in the operator secret group, which no node reads."
  }
}

run "snapshot_credentials_require_instance_and_bucket" {
  command = plan

  variables {
    create_vault_snapshot_hmac_key = true
  }

  expect_failures = [var.cos_instance_crn, var.snapshot_bucket_name]
}

run "given_image_is_used_without_a_lookup" {
  command = plan

  assert {
    condition     = length(data.ibm_is_images.stock) == 0 && alltrue([for instance in ibm_is_instance.main : instance.image == var.vm_image_id])
    error_message = "A given image ID must be used as it is, with no stock image lookup."
  }
}

run "newest_stock_image_of_the_distribution_is_looked_up" {
  command = plan

  variables {
    vm_image_id  = null
    vm_os_distro = "rhel"
  }

  override_data {
    target = data.ibm_is_images.stock[0]
    values = {
      images = [
        { id = "r018-ubuntu-26", name = "ibm-ubuntu-26-04-1-minimal-amd64-2", os = "ubuntu-26-04-amd64" },
        { id = "r018-red-9", name = "ibm-redhat-9-6-minimal-amd64-11", os = "red-9-amd64" },
        { id = "r018-red-10-old", name = "ibm-redhat-10-2-minimal-amd64-3", os = "red-10-amd64" },
        { id = "r018-red-10-new", name = "ibm-redhat-10-2-minimal-amd64-12", os = "red-10-amd64" },
        { id = "r018-red-10-sap", name = "ibm-redhat-10-4-amd64-sap-hana-9", os = "red-10-amd64-sap-hana" },
      ]
    }
  }

  assert {
    condition     = alltrue([for instance in ibm_is_instance.main : instance.image == "r018-red-10-new"])
    error_message = "The newest build of the newest release of the base distribution must be chosen, compared by number and not as text."
  }
}

run "boot_volume_takes_its_size_and_profile" {
  command = plan

  variables {
    vm_boot_disk_configuration = {
      volume_profile = "10iops-tier"
      volume_size    = 150
    }
  }

  assert {
    condition     = alltrue([for instance in ibm_is_instance.main : instance.boot_volume[0].size == 150 && instance.boot_volume[0].profile == "10iops-tier"])
    error_message = "The boot volume must take the size and profile it is given."
  }
}

run "boot_volume_size_is_limited" {
  command = plan

  variables {
    vm_boot_disk_configuration = {
      volume_profile = "general-purpose"
      volume_size    = 50
    }
  }

  expect_failures = [var.vm_boot_disk_configuration]
}

run "nodes_send_logs_to_cloud_logs" {
  command = plan

  assert {
    condition     = ibm_iam_service_policy.vault_logs.roles == tolist(["Sender"]) && ibm_iam_service_policy.vault_logs.resources[0].service == "logs" && ibm_iam_service_policy.vault_logs.resources[0].resource_instance_id == "77777777-2222-3333-4444-555555555555"
    error_message = "The node identity must hold Sender on the given Cloud Logs instance and no other."
  }

  assert {
    condition     = can(regex("Target_Host         77777777-2222-3333-4444-555555555555\\.ingress\\.private\\.eu-gb\\.logs\\.cloud\\.ibm\\.com\n  Target_Port         3443", local.user_data_template_rendered))
    error_message = "The agent must send to the instance's private ingestion endpoint."
  }

  assert {
    condition     = can(regex("Path              \\$LOGFILE,\\$MAINTENANCE_LOGFILE,\\$VAULT_DIR_LOGS/\\*\\.log,\\$VAULT_DIR_SERVER_LOGS/\\*\\.log\n", local.user_data_template_rendered)) && can(regex("log_file             = \"\\$VAULT_DIR_SERVER_LOGS/vault\\.log\"", local.user_data_template_rendered)) && length(regexall("\\[INPUT\\]", local.user_data_template_rendered)) == 1
    error_message = "Vault must write its log to the Vault log directory, and the agent must read the startup log and that directory through one file input and nothing else."
  }

  assert {
    condition     = can(regex("log_rotate_bytes     = 104857600\nlog_rotate_duration  = \"24h\"\nlog_rotate_max_files = 7\n", local.user_data_template_rendered))
    error_message = "Vault's own log must be bounded: rotated by size and by day, with a fixed number of old files kept."
  }
}

run "logs_agent_is_installed_before_anything_that_can_fail" {
  command = plan

  assert {
    condition     = can(regex("(?s)install_logs_agent \"\\$OS_DISTRO\"\n.*prepare_disk \"vault-data\"", local.user_data_template_rendered)) && !can(regex("(?s)prepare_disk \"vault-data\".*\n  install_logs_agent \"\\$OS_DISTRO\"", local.user_data_template_rendered))
    error_message = "The log agent must be running before the disks, the binary and the secrets are handled, so that a failed start is sent."
  }
}

run "logs_agent_package_is_checked" {
  command = plan

  assert {
    condition     = can(regex("sha256sum -c \"\\$package\\.sha256\"\\)\n  if", local.user_data_template_rendered))
    error_message = "The agent package's checksum must be verified before it is installed."
  }
}

run "cloud_logs_instance_must_be_a_logs_crn" {
  command = plan

  variables {
    cloud_logs_instance_crn = "crn:v1:bluemix:public:kms:eu-gb:a/0123456789abcdef0123456789abcdef:77777777-2222-3333-4444-555555555555::"
  }

  expect_failures = [var.cloud_logs_instance_crn]
}

run "audit_log_size_is_checked_hourly" {
  command = plan

  assert {
    condition     = can(regex("OnCalendar=hourly", local.user_data_template_rendered)) && can(regex("ExecStart=/usr/sbin/logrotate --state /var/lib/logrotate/vault\\.status /etc/logrotate\\.d/vault\n", local.user_data_template_rendered)) && can(regex("systemctl enable --now vault-logrotate\\.timer", local.user_data_template_rendered))
    error_message = "The audit log's size must be checked every hour: the daily system run would let a busy day fill the audit volume."
  }
}

run "ssh_accepts_keys_only" {
  command = plan

  assert {
    condition     = can(regex("00-key-only\\.conf <<EOF\nPasswordAuthentication no\nKbdInteractiveAuthentication no\nPermitRootLogin prohibit-password\nEOF", local.user_data_template_rendered)) && can(regex("  sshd -t\n  systemctl reload-or-restart ssh", local.user_data_template_rendered))
    error_message = "The startup script must refuse password logins in a drop-in that sorts first, check it and reload sshd."
  }

  assert {
    condition     = can(regex("(?s)\n  configure_sshd\n.*\n  install_packages ", local.user_data_template_rendered))
    error_message = "Password logins must be refused before anything else is installed."
  }
}

run "given_security_groups_are_used" {
  command = plan

  variables {
    net_vault_security_group_id = "r018-given-nodes"
    net_lb_security_group_id    = "r018-given-lb"
    net_ingress_ssh_cidr_blocks = ["10.0.9.0/24"]
  }

  assert {
    condition     = length(ibm_is_security_group.main) == 0 && length(ibm_is_security_group.lb) == 0
    error_message = "No security group is created when both are given."
  }

  assert {
    condition     = alltrue([for instance in ibm_is_instance.main : one(instance.primary_network_interface).security_groups == toset(["r018-given-nodes"])]) && ibm_is_lb.vault_lb.security_groups == toset(["r018-given-lb"]) && ibm_is_security_group_rule.ingress_ssh_cidr[0].group == "r018-given-nodes" && ibm_is_security_group_rule.egress_all.group == "r018-given-nodes"
    error_message = "The nodes, the load balancer and the rules use the given groups."
  }
}

run "security_groups_are_created_when_none_is_given" {
  command = plan

  assert {
    condition     = length(ibm_is_security_group.main) == 1 && length(ibm_is_security_group.lb) == 1
    error_message = "With no group given the module creates its own."
  }
}

run "client_certificates_cannot_be_required_and_disabled" {
  command = plan

  variables {
    vault_tls_require_and_verify_client_cert = true
  }

  expect_failures = [var.vault_tls_require_and_verify_client_cert]
}

run "renewed_certificate_must_match_its_key" {
  command = plan

  assert {
    condition     = strcontains(local.user_data_template_rendered, "[[ \"\\$(openssl x509 -in \"\\$work/cert.pem\" -noout -pubkey | openssl sha256)\" == \"\\$(openssl pkey -in \"\\$work/key.pem\" -pubout | openssl sha256)\" ]]\ninstall -m 0400")
    error_message = "The refresh must compare the certificate's public key with the private key before installing either."
  }
}

run "timer_output_reaches_the_log_agent" {
  command = plan

  assert {
    condition     = length(regexall("\\nExecStart=/usr/local/sbin/vault-tls-refresh\\nStandardOutput=append:\\$MAINTENANCE_LOGFILE\\nStandardError=append:\\$MAINTENANCE_LOGFILE\\n", local.user_data_template_rendered)) == 1 && length(regexall("\\nExecStart=/usr/sbin/logrotate [^\\n]*\\nStandardOutput=append:\\$MAINTENANCE_LOGFILE\\nStandardError=append:\\$MAINTENANCE_LOGFILE\\n", local.user_data_template_rendered)) == 1 && length(regexall("\\n  Path +\\$LOGFILE,\\$MAINTENANCE_LOGFILE,", local.user_data_template_rendered)) == 1
    error_message = "The timers' services write to a file, and the log agent reads it: it does not read the journal."
  }
}
