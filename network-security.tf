# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

locals {
  main_security_group_id = var.net_vault_security_group_id != null ? var.net_vault_security_group_id : ibm_is_security_group.main[0].id
}

# Created only when no group is given.
resource "ibm_is_security_group" "main" {
  count = var.net_vault_security_group_id == null ? 1 : 0

  name           = format("%s-sg", var.friendly_name_prefix)
  vpc            = var.net_vpc_id
  resource_group = var.resource_group_id
  tags           = var.resource_tags
}

resource "ibm_is_security_group_rule" "ingress_vault_api_cidr" {
  count = var.net_ingress_vault_cidr_blocks == null ? 0 : length(var.net_ingress_vault_cidr_blocks)

  group     = local.main_security_group_id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = var.net_ingress_vault_cidr_blocks[count.index]
}

resource "ibm_is_security_group_rule" "ingress_vault_api_sg_ids" {
  for_each = toset(var.net_ingress_vault_security_group_ids == null ? [] : var.net_ingress_vault_security_group_ids)

  group     = local.main_security_group_id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = each.value
}

resource "ibm_is_security_group_rule" "ingress_vault_cluster" {
  group     = local.main_security_group_id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_cluster
  port_max  = var.vault_port_cluster
  remote    = local.main_security_group_id
}

resource "ibm_is_security_group_rule" "ingress_vault_api" {
  group     = local.main_security_group_id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = local.main_security_group_id
}

resource "ibm_is_security_group_rule" "ingress_ssh_cidr" {
  count = var.net_ingress_ssh_cidr_blocks == null ? 0 : length(var.net_ingress_ssh_cidr_blocks)

  group     = local.main_security_group_id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = 22
  port_max  = 22
  remote    = var.net_ingress_ssh_cidr_blocks[count.index]
}

resource "ibm_is_security_group_rule" "ingress_ssh_sg_ids" {
  for_each = toset(var.net_ingress_ssh_security_group_ids == null ? [] : var.net_ingress_ssh_security_group_ids)

  group     = local.main_security_group_id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = 22
  port_max  = 22
  remote    = each.value
}

resource "ibm_is_security_group_rule" "egress_all" {
  group     = local.main_security_group_id
  direction = "outbound"
  remote    = "0.0.0.0/0"
}

locals {
  lb_security_group_id = var.net_lb_security_group_id != null ? var.net_lb_security_group_id : ibm_is_security_group.lb[0].id
}

# Created only when no group is given.
resource "ibm_is_security_group" "lb" {
  count = var.net_lb_security_group_id == null ? 1 : 0

  name           = format("%s-lb-sg", var.friendly_name_prefix)
  vpc            = var.net_vpc_id
  resource_group = var.resource_group_id
  tags           = var.resource_tags
}

resource "ibm_is_security_group_rule" "egress_lb" {
  group     = local.lb_security_group_id
  direction = "outbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = local.main_security_group_id
}

resource "ibm_is_security_group_rule" "ingress_vault_api_lb" {
  group     = local.main_security_group_id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = local.lb_security_group_id
}

resource "ibm_is_security_group_rule" "ingress_vault_api_lb_cidr" {
  count = var.net_ingress_lb_cidr_blocks == null ? 0 : length(var.net_ingress_lb_cidr_blocks)

  group     = local.lb_security_group_id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = var.net_ingress_lb_cidr_blocks[count.index]
}

resource "ibm_is_security_group_rule" "ingress_vault_api_lb_sg_ids" {
  for_each = toset(var.net_ingress_lb_security_group_ids == null ? [] : var.net_ingress_lb_security_group_ids)

  group     = local.lb_security_group_id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_api
  port_max  = var.vault_port_api
  remote    = each.value
}

resource "ibm_is_security_group_rule" "egress_lb_cluster" {
  count = var.enable_vault_cluster_port_listener ? 1 : 0

  group     = local.lb_security_group_id
  direction = "outbound"
  protocol  = "tcp"
  port_min  = var.vault_port_cluster
  port_max  = var.vault_port_cluster
  remote    = local.main_security_group_id
}

resource "ibm_is_security_group_rule" "ingress_vault_cluster_lb" {
  count = var.enable_vault_cluster_port_listener ? 1 : 0

  group     = local.main_security_group_id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_cluster
  port_max  = var.vault_port_cluster
  remote    = local.lb_security_group_id
}

resource "ibm_is_security_group_rule" "ingress_vault_cluster_lb_cidr" {
  count = var.enable_vault_cluster_port_listener ? length(var.net_ingress_lb_cluster_cidr_blocks) : 0

  group     = local.lb_security_group_id
  direction = "inbound"
  protocol  = "tcp"
  port_min  = var.vault_port_cluster
  port_max  = var.vault_port_cluster
  remote    = var.net_ingress_lb_cluster_cidr_blocks[count.index]
}
