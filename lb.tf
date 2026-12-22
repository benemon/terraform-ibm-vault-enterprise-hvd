# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

# An instance group manages one pool, and a load balancer serves one instance group, so each zone has its own.
resource "ibm_is_lb" "vault_lb" {
  count = length(var.net_vault_subnet_ids)

  name            = format("%s-%s", var.friendly_name_prefix, data.ibm_is_subnet.vault[count.index].zone)
  type            = "private"
  subnets         = [var.net_vault_subnet_ids[count.index]]
  security_groups = [ibm_is_security_group.lb.id]
  resource_group  = var.resource_group_id
  tags            = var.resource_tags

  lifecycle {
    precondition {
      condition     = length(distinct(data.ibm_is_subnet.vault[*].zone)) == length(var.net_vault_subnet_ids)
      error_message = "Each subnet in `net_vault_subnet_ids` must be in a different zone."
    }
  }
}

resource "ibm_is_lb_pool" "vault_api" {
  count = length(var.net_vault_subnet_ids)

  name                     = format("%s-vault", var.friendly_name_prefix)
  lb                       = ibm_is_lb.vault_lb[count.index].id
  algorithm                = "round_robin"
  protocol                 = "tcp"
  session_persistence_type = var.stickiness_enabled ? "source_ip" : null

  health_type        = "https"
  health_monitor_url = "/v1/sys/health"
  health_delay       = var.health_check_interval
  health_timeout     = var.health_check_timeout
  health_retries     = var.health_check_retries

  # The load balancer percent-encodes "=" in a query string, so sys/health parameters never reach Vault. Every
  # code Vault returns is accepted (active 200, standby 429, DR secondary 472, performance standby 473,
  # uninitialized 501, sealed 503) because the instance group deletes a member that fails its checks.
  health_monitor {
    request {
      method = "get"
    }
    response {
      codes = ["200", "429", "472", "473", "501", "503"]
    }
  }
}

resource "ibm_is_lb_listener" "vault_api" {
  count = length(var.net_vault_subnet_ids)

  lb           = ibm_is_lb.vault_lb[count.index].id
  port         = var.vault_port_api
  protocol     = "tcp"
  default_pool = ibm_is_lb_pool.vault_api[count.index].pool_id
}
