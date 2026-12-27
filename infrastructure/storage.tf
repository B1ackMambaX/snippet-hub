resource "yandex_storage_bucket" "ui" {
  # Для IAM-токена пользователя каталог нужно указать в самом ресурсе бакета.
  folder_id     = var.folder_id
  bucket        = var.bucket_name
  force_destroy = false
  anonymous_access_flags {
    read        = true
    list        = false
    config_read = false
  }
  lifecycle { prevent_destroy = true }
}
