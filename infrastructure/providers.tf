terraform {
  required_version = ">= 1.10, < 2.0"

  # Separate, private operator-provisioned bucket. Never use the frontend bucket.
  backend "s3" {
    endpoints                   = { s3 = "https://storage.yandexcloud.net" }
    key                         = "snippethub/terraform.tfstate"
    region                      = "ru-central1"
    use_lockfile                = true
    use_path_style              = true
    skip_region_validation      = true
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
  }

  required_providers {
    yandex = { source = "yandex-cloud/yandex", version = "= 0.268.0" }
  }
}
