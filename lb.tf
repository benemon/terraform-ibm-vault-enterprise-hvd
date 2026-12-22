# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

resource "ibm_is_lb_pool" "vault_api" {
  name                     = format("%s-vault", var.friendly_name_prefix)
  lb                       = ibm_is_lb.vault_lb.id
  algorithm                = "round_robin"
  protocol                 = "tcp"
  session_persistence_type = var.stickiness_enabled ? "source_ip" : null
  # The load balancer connects to Vault from its own addresses; the header carries the client's.
  proxy_protocol = "v2"

  health_type        = "https"
  health_monitor_url = "/v1/sys/health"
  health_delay       = var.health_check_interval
  health_timeout     = var.health_check_timeout
  health_retries     = var.health_check_retries

  # The load balancer percent-encodes "=" in a query string, so sys/health parameters never reach Vault.
  # Active 200, standby 429, performance standby 473, uninitialized 501.
  health_monitor {
    request {
      method = "get"
    }
    response {
      codes = ["200", "429", "473", "501"]
    }
  }
}

resource "ibm_is_lb_pool" "vault_cluster" {
  count = var.enable_vault_cluster_port_listener ? 1 : 0

  name      = format("%s-vault-cluster", var.friendly_name_prefix)
  lb        = ibm_is_lb.vault_lb.id
  algorithm = "round_robin"
  protocol  = "tcp"
  # The cluster port does not read the PROXY protocol header.
  proxy_protocol = "disabled"

  health_type         = "https"
  health_monitor_url  = "/v1/sys/health"
  health_monitor_port = var.vault_port_api
  health_delay        = var.health_check_interval
  health_timeout      = var.health_check_timeout
  health_retries      = var.health_check_retries

  # Only the active node answers 200.
  health_monitor {
    request {
      method = "get"
    }
    response {
      codes = ["200"]
    }
  }

  # The load balancer applies one change at a time.
  depends_on = [ibm_is_lb_listener.vault_api]
}

resource "ibm_is_lb_listener" "vault_api" {
  lb           = ibm_is_lb.vault_lb.id
  port         = var.vault_port_api
  protocol     = "tcp"
  default_pool = ibm_is_lb_pool.vault_api.pool_id
}

resource "ibm_is_lb_listener" "vault_cluster" {
  count = var.enable_vault_cluster_port_listener ? 1 : 0

  lb           = ibm_is_lb.vault_lb.id
  port         = var.vault_port_cluster
  protocol     = "tcp"
  default_pool = ibm_is_lb_pool.vault_cluster[0].pool_id
}

resource "ibm_is_lb_pool_member" "vault_api" {
  count = var.node_count

  lb             = ibm_is_lb.vault_lb.id
  pool           = ibm_is_lb_pool.vault_api.pool_id
  port           = var.vault_port_api
  target_address = ibm_is_subnet_reserved_ip.main[count.index].address

  # The load balancer applies one member change at a time, about two minutes each.
  timeouts {
    create = "60m"
    delete = "60m"
  }

  depends_on = [ibm_is_lb_listener.vault_api, ibm_is_lb_listener.vault_cluster]
}

resource "ibm_is_lb_pool_member" "vault_cluster" {
  count = var.enable_vault_cluster_port_listener ? var.node_count : 0

  lb             = ibm_is_lb.vault_lb.id
  pool           = ibm_is_lb_pool.vault_cluster[0].pool_id
  port           = var.vault_port_cluster
  target_address = ibm_is_subnet_reserved_ip.main[count.index].address

  timeouts {
    create = "60m"
    delete = "60m"
  }

  depends_on = [ibm_is_lb_pool_member.vault_api]
}

resource "ibm_is_lb" "vault_lb" {
  name            = format("%s", var.friendly_name_prefix)
  type            = var.load_balancing_scheme == "INTERNAL" ? "private" : "public"
  subnets         = var.net_lb_subnet_ids
  security_groups = [ibm_is_security_group.lb.id]
  resource_group  = var.resource_group_id
  tags            = var.resource_tags
}
