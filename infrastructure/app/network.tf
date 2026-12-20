resource "yandex_vpc_network" "main" { name = var.name }
resource "yandex_vpc_gateway" "nat" {
  name = "${var.name}-nat"
  shared_egress_gateway {}
}
resource "yandex_vpc_route_table" "private" {
  network_id = yandex_vpc_network.main.id
  name       = "${var.name}-egress"
  static_route {
    destination_prefix = "0.0.0.0/0"
    gateway_id         = yandex_vpc_gateway.nat.id
  }
}
resource "yandex_vpc_subnet" "vm" {
  name           = "${var.name}-private"
  zone           = var.network.zone
  network_id     = yandex_vpc_network.main.id
  v4_cidr_blocks = [var.network.vm_cidr]
  route_table_id = yandex_vpc_route_table.private.id
}
resource "yandex_vpc_subnet" "alb" {
  for_each       = var.network.alb_subnets
  name           = "${var.name}-${each.key}"
  zone           = each.key
  network_id     = yandex_vpc_network.main.id
  v4_cidr_blocks = [each.value]
}
resource "yandex_vpc_security_group" "alb" {
  name       = "${var.name}-edge"
  network_id = yandex_vpc_network.main.id
  dynamic "ingress" {
    for_each = var.tls == null ? [80] : [80, 443]
    content {
      protocol       = "TCP"
      port           = ingress.value
      v4_cidr_blocks = var.allowed
    }
  }
  ingress {
    protocol          = "TCP"
    port              = 30080
    predefined_target = "loadbalancer_healthchecks"
  }
  egress {
    protocol       = "TCP"
    port           = 4000
    v4_cidr_blocks = [var.network.vm_cidr]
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
  name       = "${var.name}-api"
  network_id = yandex_vpc_network.main.id
  ingress {
    protocol          = "TCP"
    port              = 4000
    security_group_id = yandex_vpc_security_group.alb.id
  }
  # Ubuntu mirrors and metadata, HTTPS (CR), YDB TLS.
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
      v4_cidr_blocks = ["${cidrhost(var.network.vm_cidr, 2)}/32", "169.254.169.254/32"]
    }
  }
}
