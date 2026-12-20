resource "yandex_ydb_database_serverless" "db" {
  name                = "${var.name}-db"
  deletion_protection = true
  # Discovery may lag behind database creation. Only affects new databases.
  sleep_after = 180
  lifecycle { prevent_destroy = true }
}
resource "yandex_ydb_table" "snippets" {
  connection_string = yandex_ydb_database_serverless.db.ydb_full_endpoint
  path              = "snippets"
  primary_key       = ["id"]
  dynamic "column" {
    for_each = ["id", "title", "description", "language", "code", "created_at", "updated_at"]
    content {
      name     = column.value
      type     = endswith(column.value, "_at") ? "Timestamp" : "Utf8"
      not_null = column.value == "id"
    }
  }
  lifecycle { prevent_destroy = true }
}
locals {
  endpoint = trimprefix(yandex_ydb_database_serverless.db.ydb_api_endpoint, "grpcs://")
  database = yandex_ydb_database_serverless.db.database_path
}
