resource "yandex_alb_target_group" "api" {
  name = "${var.name}-targets"
  target {
    subnet_id  = yandex_vpc_subnet.vm.id
    ip_address = yandex_compute_instance.api.network_interface[0].ip_address
  }
}
resource "yandex_alb_backend_group" "api" {
  name = "${var.name}-api"
  http_backend {
    name             = "api"
    weight           = 1
    port             = 4000
    target_group_ids = [yandex_alb_target_group.api.id]
    healthcheck {
      healthcheck_port    = 4000
      interval            = "5s"
      timeout             = "2s"
      healthy_threshold   = 2
      unhealthy_threshold = 3
      http_healthcheck { path = "/health" }
    }
  }
}
resource "yandex_alb_backend_group" "ui" {
  name = "${var.name}-ui"
  http_backend {
    name           = "ui"
    weight         = 1
    storage_bucket = yandex_storage_bucket.ui.bucket
  }
}
resource "yandex_alb_http_router" "main" { name = var.name }
resource "yandex_alb_virtual_host" "main" {
  name           = var.name
  http_router_id = yandex_alb_http_router.main.id
  authority      = var.tls == null ? ["*"] : [var.tls.domain]
  dynamic "route" {
    for_each = [
      { name = "api-root", exact = "/api", prefix = null, api = true },
      { name = "api", exact = null, prefix = "/api/", api = true },
      { name = "health", exact = "/health", prefix = null, api = true },
      { name = "index", exact = "/", prefix = null, api = false },
    { name = "static", exact = null, prefix = "/", api = false }]
    content {
      name = route.value.name
      http_route {
        http_match {
          path {
            exact  = route.value.exact
            prefix = route.value.prefix
          }
        }
        http_route_action {
          backend_group_id = route.value.api ? yandex_alb_backend_group.api.id : yandex_alb_backend_group.ui.id
          prefix_rewrite   = route.value.name == "index" ? "/index.html" : null
          timeout          = "15s"
        }
      }
    }
  }
}
resource "yandex_vpc_address" "edge" {
  name = "${var.name}-ip"
  external_ipv4_address { zone_id = var.network.zone }
}
resource "yandex_alb_load_balancer" "main" {
  name               = var.name
  network_id         = yandex_vpc_network.main.id
  security_group_ids = [yandex_vpc_security_group.alb.id]
  allocation_policy {
    dynamic "location" {
      for_each = yandex_vpc_subnet.alb
      content {
        zone_id   = location.key
        subnet_id = location.value.id
      }
    }
  }
  listener {
    name = "http"
    endpoint {
      ports = [80]
      address {
        external_ipv4_address { address = local.ip }
      }
    }
    http {
      dynamic "handler" {
        for_each = var.tls == null ? [1] : []
        content { http_router_id = yandex_alb_http_router.main.id }
      }
      dynamic "redirects" {
        for_each = var.tls == null ? [] : [1]
        content { http_to_https = true }
      }
    }
  }
  dynamic "listener" {
    for_each = var.tls[*]
    content {
      name = "https"
      endpoint {
        ports = [443]
        address {
          external_ipv4_address { address = local.ip }
        }
      }
      tls {
        default_handler {
          certificate_ids = [listener.value.certificate_id]
          http_handler { http_router_id = yandex_alb_http_router.main.id }
        }
      }
    }
  }
  depends_on = [yandex_alb_virtual_host.main]
}
