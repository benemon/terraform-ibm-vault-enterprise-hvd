# Copyright IBM Corp. 2026
# SPDX-License-Identifier: MPL-2.0

data "ibm_is_subnet" "vault" {
  count = length(var.net_vault_subnet_ids)

  identifier = var.net_vault_subnet_ids[count.index]
}

data "ibm_is_subnet" "lb" {
  count = length(var.net_lb_subnet_ids)

  identifier = var.net_lb_subnet_ids[count.index]
}
