# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

resource "ibm_is_security_group" "main" {
  name           = format("%s-sg", var.friendly_name_prefix)
  vpc            = var.net_vpc_id
  resource_group = var.resource_group_id
  tags           = var.resource_tags
}

resource "ibm_is_security_group_rule" "ingress_vault_api_cidr" {
  count = var.net_ingress_vault_cidr_blocks == null ? 0 : length(var.net_ingress_vault_cidr_blocks)

  group     = ibm_is_security_group.main.id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = var.net_ingress_vault_cidr_blocks[count.index]
}

resource "ibm_is_security_group_rule" "ingress_vault_api_sg_ids" {
  for_each = toset(var.net_ingress_vault_security_group_ids == null ? [] : var.net_ingress_vault_security_group_ids)

  group     = ibm_is_security_group.main.id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = each.value
}

resource "ibm_is_security_group_rule" "ingress_vault_cluster" {
  group     = ibm_is_security_group.main.id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_cluster
  port_max  = var.vault_port_cluster
  remote    = ibm_is_security_group.main.id
}

resource "ibm_is_security_group_rule" "ingress_vault_api" {
  group     = ibm_is_security_group.main.id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = ibm_is_security_group.main.id
}

resource "ibm_is_security_group_rule" "ingress_ssh_cidr" {
  count = var.net_ingress_ssh_cidr_blocks == null ? 0 : length(var.net_ingress_ssh_cidr_blocks)

  group     = ibm_is_security_group.main.id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = 22
  port_max  = 22
  remote    = var.net_ingress_ssh_cidr_blocks[count.index]
}

resource "ibm_is_security_group_rule" "ingress_ssh_sg_ids" {
  for_each = toset(var.net_ingress_ssh_security_group_ids == null ? [] : var.net_ingress_ssh_security_group_ids)

  group     = ibm_is_security_group.main.id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = 22
  port_max  = 22
  remote    = each.value
}

resource "ibm_is_security_group_rule" "egress_all" {
  group     = ibm_is_security_group.main.id
  direction = "outbound"
  remote    = "0.0.0.0/0"
}

resource "ibm_is_security_group" "lb" {
  name           = format("%s-lb-sg", var.friendly_name_prefix)
  vpc            = var.net_vpc_id
  resource_group = var.resource_group_id
  tags           = var.resource_tags
}

resource "ibm_is_security_group_rule" "egress_lb" {
  group     = ibm_is_security_group.lb.id
  direction = "outbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = ibm_is_security_group.main.id
}

resource "ibm_is_security_group_rule" "ingress_vault_api_lb" {
  group     = ibm_is_security_group.main.id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = ibm_is_security_group.lb.id
}

resource "ibm_is_security_group_rule" "ingress_vault_api_lb_cidr" {
  count = var.net_ingress_lb_cidr_blocks == null ? 0 : length(var.net_ingress_lb_cidr_blocks)

  group     = ibm_is_security_group.lb.id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = var.net_ingress_lb_cidr_blocks[count.index]
}

resource "ibm_is_security_group_rule" "ingress_vault_api_lb_sg_ids" {
  for_each = toset(var.net_ingress_lb_security_group_ids == null ? [] : var.net_ingress_lb_security_group_ids)

  group     = ibm_is_security_group.lb.id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = each.value
}

resource "ibm_is_security_group_rule" "egress_lb_cluster" {
  count = var.enable_vault_cluster_port_listener ? 1 : 0

  group     = ibm_is_security_group.lb.id
  direction = "outbound"
  protocol  = "tcp"
  port_min  = var.vault_port_cluster
  port_max  = var.vault_port_cluster
  remote    = ibm_is_security_group.main.id
}

resource "ibm_is_security_group_rule" "ingress_vault_cluster_lb" {
  count = var.enable_vault_cluster_port_listener ? 1 : 0

  group     = ibm_is_security_group.main.id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_cluster
  port_max  = var.vault_port_cluster
  remote    = ibm_is_security_group.lb.id
}

resource "ibm_is_security_group_rule" "ingress_vault_cluster_lb_cidr" {
  count = var.enable_vault_cluster_port_listener ? length(var.net_ingress_lb_cluster_cidr_blocks) : 0

  group     = ibm_is_security_group.lb.id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_cluster
  port_max  = var.vault_port_cluster
  remote    = var.net_ingress_lb_cluster_cidr_blocks[count.index]
}
