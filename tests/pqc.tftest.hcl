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

  mock_data "ibm_is_subnet" {
    defaults = {
      zone            = "eu-gb-1"
      ipv4_cidr_block = "10.0.1.0/24"
    }
  }

  mock_resource "ibm_is_lb" {
    override_during = plan
    defaults = {
      hostname = "mock-eu-gb.lb.appdomain.cloud"
    }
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
  net_vault_subnet_ids          = ["0000-00000000-0000-0000-0000-000000000001"]
  net_lb_subnet_ids             = ["0000-00000000-0000-0000-0000-000000000004"]
  vm_image_id                   = "r018-00000000-0000-0000-0000-000000000001"
  cloud_logs_instance_crn       = "crn:v1:bluemix:public:logs:eu-gb:a/0123456789abcdef0123456789abcdef:77777777-2222-3333-4444-555555555555::"
  vm_ssh_key_ids                = ["r018-00000000-0000-0000-0000-000000000002"]
}

run "tls_listener_settings_not_rendered_by_default" {
  command = plan

  assert {
    condition     = !strcontains(local.user_data_template_rendered, "tls_min_version") && !strcontains(local.user_data_template_rendered, "tls_cipher_suites")
    error_message = "tls_min_version and tls_cipher_suites must not be rendered when their variables are unset."
  }

  assert {
    condition     = !strcontains(local.user_data_template_rendered, "exit_script 8")
    error_message = "Certificate findings must not stop the startup script when vault_tls_enforce_strong_keys is false."
  }
}

run "tls_listener_settings_rendered_when_set" {
  command = plan

  variables {
    vault_tls_min_version         = "tls13"
    vault_tls_cipher_suites       = ["TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384", "TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384"]
    vault_tls_enforce_strong_keys = true
  }

  assert {
    condition     = can(regex("tls_min_version\\s+= \"tls13\"", local.user_data_template_rendered))
    error_message = "tls_min_version must be rendered in the listener when vault_tls_min_version is set."
  }

  assert {
    condition     = can(regex("tls_cipher_suites\\s+= \"TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384,TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384\"", local.user_data_template_rendered))
    error_message = "tls_cipher_suites must be rendered as a comma-separated string when vault_tls_cipher_suites is set."
  }

  assert {
    condition     = strcontains(local.user_data_template_rendered, "exit_script 8")
    error_message = "Certificate findings must stop the startup script when vault_tls_enforce_strong_keys is true."
  }
}

run "invalid_tls_min_version_rejected" {
  command = plan

  variables {
    vault_tls_min_version = "tls11"
  }

  expect_failures = [var.vault_tls_min_version]
}

run "crypto_inventory_references_only" {
  command = plan

  variables {
    vault_tls_min_version         = "tls13"
    vault_tls_enforce_strong_keys = true
  }

  assert {
    condition     = output.crypto_inventory.listener.tls_min_version == "tls13" && output.crypto_inventory.tls_material.startup_check_enforced == true
    error_message = "crypto_inventory must report the listener and startup check settings."
  }

  assert {
    condition     = output.crypto_inventory.load_balancer == { type = "application", scheme = "internal", tls_termination = "passthrough" }
    error_message = "crypto_inventory must report the application load balancer with TLS passthrough."
  }

  assert {
    condition     = output.crypto_inventory.cloud == "ibm" && output.crypto_inventory.tls_material.cert == var.sm_vault_tls_crn && output.crypto_inventory.seal.type == "pkcs11" && output.crypto_inventory.seal.key == var.vault_seal_pkcs11_keystore_id && output.crypto_inventory.disk_encryption.key == null
    error_message = "crypto_inventory must hold secret references, the seal type and the volume key reference."
  }
}

run "crypto_inventory_shamir" {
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
    condition     = output.crypto_inventory.seal.type == "shamir" && output.crypto_inventory.seal.key == null
    error_message = "crypto_inventory must report the shamir seal with no key."
  }
}
