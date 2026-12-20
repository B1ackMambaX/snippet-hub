resource "yandex_storage_bucket" "ui" {
  bucket        = var.bucket
  force_destroy = false
  anonymous_access_flags {
    read        = true
    list        = false
    config_read = false
  }
  lifecycle { prevent_destroy = true }
}
