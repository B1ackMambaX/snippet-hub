locals {
  ip = yandex_alb_load_balancer.main.listener[0].endpoint[0].address[0].external_ipv4_address[0].address
}
output "registry_id" { value = yandex_container_registry.images.id }
output "dashboard_id" { value = yandex_monitoring_dashboard.main.id }
output "alert_query" { value = local.errors }
output "table_write_grant" {
  value = "GRANT 'ydb.tables.modify' ON `${local.database}/snippets` TO `${yandex_iam_service_account.api.id}@as`;"
}
output "runtime_sa" { value = yandex_iam_service_account.api.id }
output "frontend_url" { value = "http://${local.ip}" }
output "alb_public_ip" { value = local.ip }
output "bucket_name" { value = yandex_storage_bucket.ui.bucket }
output "vm_id" { value = yandex_compute_instance.api.id }
output "ydb_endpoint" { value = local.endpoint }
output "ydb_database" { value = local.database }
