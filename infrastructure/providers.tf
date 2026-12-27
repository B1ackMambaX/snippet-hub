provider "yandex" {
  cloud_id  = var.cloud_id
  folder_id = var.folder_id
  zone      = local.network.zone
}

terraform {
  required_version = ">= 1.10, < 2.0"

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
