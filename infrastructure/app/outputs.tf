locals { ip = yandex_vpc_address.edge.external_ipv4_address[0].address }
output "runtime_sa" { value = yandex_iam_service_account.api.id }
output "frontend_url" { value = var.tls == null ? "http://${local.ip}" : "https://${var.tls.domain}" }
output "alb_public_ip" { value = local.ip }
output "bucket_name" { value = yandex_storage_bucket.ui.bucket }
output "vm_id" { value = yandex_compute_instance.api.id }
output "ydb_endpoint" { value = local.endpoint }
output "ydb_database" { value = local.database }
