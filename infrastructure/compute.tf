data "yandex_compute_image" "ubuntu" { family = "ubuntu-2404-lts" }
locals {
  user_data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    registry = yandex_container_registry.images.id
    updater  = file("${path.module}/update-api.sh")
    endpoint = local.endpoint
    database = local.database
  })
}

resource "terraform_data" "cloud_init" { triggers_replace = sha256(local.user_data) }
resource "yandex_compute_instance" "api" {
  name               = "${local.project_name}-api"
  zone               = local.network.zone
  platform_id        = "standard-v3"
  service_account_id = yandex_iam_service_account.api.id
  resources {
    cores  = 2
    memory = 4
  }
  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      size     = 20
    }
  }
  network_interface {
    subnet_id          = yandex_vpc_subnet.vm.id
    nat                = false
    security_group_ids = [yandex_vpc_security_group.vm.id]
  }
  metadata = { user-data = local.user_data }
  depends_on = [
    yandex_ydb_table.snippets,
    yandex_ydb_database_iam_member.read,
    yandex_container_registry_iam_binding.runtime,
  ]
  lifecycle {
    replace_triggered_by = [terraform_data.cloud_init]
    ignore_changes       = [boot_disk[0].initialize_params[0].image_id]
    precondition {
      condition     = can(regex("^[A-Za-z0-9.-]+:2135$", local.endpoint)) && startswith(local.database, "/")
      error_message = "Проверьте адрес YDB (хост:2135) и путь к базе."
    }
  }
}
