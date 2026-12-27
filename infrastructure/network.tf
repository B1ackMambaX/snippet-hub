locals {
  network = {
    zone    = "ru-central1-a"
    vm_cidr = "10.10.1.0/24"
    alb_subnets = {
      ru-central1-a = "10.10.11.0/24"
      ru-central1-d = "10.10.13.0/24"
    }
  }
}

resource "yandex_vpc_network" "main" { name = local.project_name }
resource "yandex_vpc_gateway" "nat" {
  name = "${local.project_name}-nat"
  shared_egress_gateway {}
}
resource "yandex_vpc_route_table" "private" {
  network_id = yandex_vpc_network.main.id
  name       = "${local.project_name}-egress"
  static_route {
    destination_prefix = "0.0.0.0/0"
    gateway_id         = yandex_vpc_gateway.nat.id
  }
}
resource "yandex_vpc_subnet" "vm" {
  name           = "${local.project_name}-private"
  zone           = local.network.zone
  network_id     = yandex_vpc_network.main.id
  v4_cidr_blocks = [local.network.vm_cidr]
  route_table_id = yandex_vpc_route_table.private.id
}
resource "yandex_vpc_subnet" "alb" {
  for_each       = local.network.alb_subnets
  name           = "${local.project_name}-${each.key}"
  zone           = each.key
  network_id     = yandex_vpc_network.main.id
  v4_cidr_blocks = [each.value]
}
resource "yandex_vpc_security_group" "alb" {
  name       = "${local.project_name}-edge"
  network_id = yandex_vpc_network.main.id
  ingress {
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    protocol          = "TCP"
    port              = 30080
    predefined_target = "loadbalancer_healthchecks"
  }
  egress {
    protocol       = "TCP"
    port           = 4000
    v4_cidr_blocks = [local.network.vm_cidr]
  }
  dynamic "egress" {
    for_each = [80, 443]
    content {
      protocol       = "TCP"
      port           = egress.value
      v4_cidr_blocks = ["0.0.0.0/0"]
    }
  }
}
resource "yandex_vpc_security_group" "vm" {
  name       = "${local.project_name}-api"
  network_id = yandex_vpc_network.main.id
  ingress {
    protocol          = "TCP"
    port              = 4000
    security_group_id = yandex_vpc_security_group.alb.id
  }
  # Доступ к пакетам Ubuntu, метаданным ВМ, реестру образов и YDB.
  dynamic "egress" {
    for_each = [80, 443, 2135]
    content {
      protocol       = "TCP"
      port           = egress.value
      v4_cidr_blocks = ["0.0.0.0/0"]
    }
  }
  dynamic "egress" {
    for_each = ["TCP", "UDP"]
    content {
      protocol       = egress.value
      port           = 53
      v4_cidr_blocks = ["${cidrhost(local.network.vm_cidr, 2)}/32", "169.254.169.254/32"]
    }
  }
}
