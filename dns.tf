# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

locals {
  # A subnet's zone is its region followed by a zone number, e.g. eu-gb-1.
  region = replace(data.ibm_is_subnet.vault[0].zone, "/-[0-9]+$/", "")
}

resource "ibm_dns_glb_monitor" "vault" {
  count = var.create_vault_dns_record ? 1 : 0

  name        = format("%s-vault", var.friendly_name_prefix)
  instance_id = var.dns_services_instance_guid
  type        = "HTTPS"
  port        = var.vault_port_api
  path        = "/v1/sys/health"
  # The monitor takes classes of status code only. Active is 200; standbys are 429 or 473.
  expected_codes = "2xx,4xx"
  # The monitor cannot be given the CA that signed the Vault certificate.
  allow_insecure = true
  interval       = 60
  timeout        = 5
  retries        = 1
}

resource "ibm_dns_glb_pool" "vault" {
  count = var.create_vault_dns_record ? 1 : 0

  name                      = format("%s-vault", var.friendly_name_prefix)
  instance_id               = var.dns_services_instance_guid
  enabled                   = true
  healthy_origins_threshold = 1
  monitor                   = ibm_dns_glb_monitor.vault[0].monitor_id
  healthcheck_region        = local.region
  healthcheck_subnets       = [data.ibm_is_subnet.vault[0].crn]

  dynamic "origins" {
    for_each = ibm_is_lb.vault_lb

    content {
      name    = origins.value.name
      address = origins.value.hostname
      enabled = true
    }
  }
}

resource "ibm_dns_glb" "vault" {
  count = var.create_vault_dns_record ? 1 : 0

  name          = var.vault_fqdn
  instance_id   = var.dns_services_instance_guid
  zone_id       = var.dns_zone_id
  enabled       = true
  ttl           = 60
  default_pools = [ibm_dns_glb_pool.vault[0].pool_id]
  fallback_pool = ibm_dns_glb_pool.vault[0].pool_id
}
