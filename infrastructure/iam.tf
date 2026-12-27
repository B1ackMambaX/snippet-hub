resource "yandex_iam_service_account" "api" { name = "${local.project_name}-runtime" }
resource "yandex_ydb_database_iam_member" "read" {
  database_id = yandex_ydb_database_serverless.db.id
  role        = "ydb.viewer"
  member      = "serviceAccount:${yandex_iam_service_account.api.id}"
}
