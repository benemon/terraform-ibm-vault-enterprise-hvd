# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

mock_provider "ibm" {
  mock_data "ibm_is_subnet" {
    defaults = {
      zone            = "eu-gb-1"
      crn             = "crn:v1:bluemix:public:is:eu-gb-1:a/0123456789abcdef0123456789abcdef::subnet:0000-00000000-0000-0000-0000-000000000001"
      ipv4_cidr_block = "10.0.1.0/24"
    }
  }

  # The startup script takes the node API key and the load balancer hostnames, which are known after apply.
  mock_resource "ibm_iam_service_api_key" {
    override_during = plan
    defaults = {
      apikey = "mock-api-key"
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
    crn             = "crn:v1:bluemix:public:is:eu-gb-1:a/0123456789abcdef0123456789abcdef::subnet:0000-00000000-0000-0000-0000-000000000001"
    ipv4_cidr_block = "10.0.1.0/24"
  }
}

override_data {
  target = data.ibm_is_subnet.vault[1]
  values = {
    zone            = "eu-gb-2"
    crn             = "crn:v1:bluemix:public:is:eu-gb-2:a/0123456789abcdef0123456789abcdef::subnet:0000-00000000-0000-0000-0000-000000000002"
    ipv4_cidr_block = "10.0.2.0/24"
  }
}

override_data {
  target = data.ibm_is_subnet.vault[2]
  values = {
    zone            = "eu-gb-3"
    crn             = "crn:v1:bluemix:public:is:eu-gb-3:a/0123456789abcdef0123456789abcdef::subnet:0000-00000000-0000-0000-0000-000000000003"
    ipv4_cidr_block = "10.0.3.0/24"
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
  vm_image_id                   = "r018-00000000-0000-0000-0000-000000000001"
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
    condition     = length(regexall("mock-api-key", local.user_data_template_rendered)) == 1 && can(regex("function get_iam_token \\{[^}]*mock-api-key", local.user_data_template_rendered))
    error_message = "The node API key must be used in get_iam_token and nowhere else."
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

run "one_instance_group_and_load_balancer_per_subnet" {
  command = plan

  assert {
    condition     = length(ibm_is_instance_group.main) == 3 && length(ibm_is_lb.vault_lb) == 3 && alltrue([for group in ibm_is_instance_group.main : group.instance_count == 2])
    error_message = "Each subnet must have its own instance group and load balancer, with the nodes spread evenly."
  }

  assert {
    condition     = alltrue([for i, group in ibm_is_instance_group.main : toset(group.subnets) == toset([var.net_vault_subnet_ids[i]])]) && alltrue([for i, lb in ibm_is_lb.vault_lb : toset(lb.subnets) == toset([var.net_vault_subnet_ids[i]])])
    error_message = "Each instance group and load balancer must use only its own subnet, so that a replaced node stays in its zone."
  }
}

run "health_check_accepts_every_vault_status" {
  command = plan

  assert {
    condition     = alltrue([for pool in ibm_is_lb_pool.vault_api : toset(pool.health_monitor[0].response[0].codes) == toset(["200", "429", "472", "473", "501", "503"]) && pool.health_monitor_url == "/v1/sys/health"])
    error_message = "The health check must accept every status sys/health returns: an instance group deletes a member that fails it."
  }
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

run "subnets_must_be_in_different_zones" {
  command = plan

  override_data {
    target = data.ibm_is_subnet.vault[1]
    values = {
      zone            = "eu-gb-1"
      crn             = "crn:v1:bluemix:public:is:eu-gb-1:a/0123456789abcdef0123456789abcdef::subnet:0000-00000000-0000-0000-0000-000000000002"
      ipv4_cidr_block = "10.0.2.0/24"
    }
  }

  expect_failures = [ibm_is_lb.vault_lb]
}

run "health_check_interval_limited_to_sixty_seconds" {
  command = plan

  variables {
    health_check_interval = 61
  }

  expect_failures = [var.health_check_interval]
}
