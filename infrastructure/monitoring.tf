locals {
  alb_labels = "service=\"application-load-balancer\", load_balancer=\"${yandex_alb_load_balancer.main.name}\", zone=\"-\", backend=\"-\", backend_group=\"-\", http_router=\"-\", virtual_host=\"-\", route=\"-\""
  rates      = "${local.alb_labels}, name=\"load_balancer.requests_count_per_second\""
  errors     = "series_sum({${local.rates}, code=\"5??\"})"
  charts = [
    { id = "requests", title = "ALB · запросы/с", query = "series_sum({${local.rates}, code=\"???\"})" },
    { id = "errors", title = "ALB · HTTP 5xx/с", query = local.errors },
    { id = "latency", title = "ALB · p95, мс", query = "histogram_percentile(95, \"bin\", series_sum(\"bin\", {${local.alb_labels}, name=\"load_balancer.requests_latency_milliseconds\", bin=\"*\"}))" },
    { id = "cpu", title = "API · средняя загрузка vCPU, %", query = "series_avg({service=\"compute\", name=\"cpu_utilization\", resource_type=\"vm\", resource_id=\"${yandex_compute_instance.api.id}\", cpu_name=\"*\"})" }
  ]
}
resource "yandex_monitoring_dashboard" "main" {
  name      = "${local.project_name}-overview"
  title     = "${local.project_name} · HTTP / Compute"
  folder_id = var.folder_id
  dynamic "widgets" {
    for_each = local.charts
    content {
      chart {
        chart_id = widgets.value.id
        title    = widgets.value.title
        queries {
          downsampling {
            max_points       = 500
            grid_aggregation = "GRID_AGGREGATION_AVG"
            gap_filling      = "GAP_FILLING_NULL"
          }
          target {
            text_mode = true
            hidden    = false
            query     = widgets.value.query
          }
        }
      }
      position {
        x = (widgets.key % 2) * 12
        y = floor(widgets.key / 2) * 8
        w = 12
        h = 8
      }
    }
  }
}
