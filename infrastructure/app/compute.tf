data "yandex_compute_image" "ubuntu" { family = "ubuntu-2404-lts" }
locals {
  user_data = templatefile("${path.module}/cloud-init.yaml.tftpl", { image = var.image, endpoint = local.endpoint, database = local.database })
}
resource "terraform_data" "release" { triggers_replace = sha256(local.user_data) }
resource "yandex_compute_instance" "api" {
  name               = "${var.name}-api"
  zone               = var.network.zone
  platform_id        = "standard-v3"
  service_account_id = yandex_iam_service_account.api.id
  resources {
    cores  = var.vm.cores
    memory = var.vm.memory_gb
  }
  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      size     = var.vm.disk_gb
    }
  }
  network_interface {
    subnet_id          = yandex_vpc_subnet.vm.id
    nat                = false
    security_group_ids = [yandex_vpc_security_group.vm.id]
  }
  metadata   = { user-data = local.user_data }
  depends_on = [yandex_ydb_table.snippets, yandex_ydb_database_iam_member.read]
  lifecycle {
    replace_triggered_by = [terraform_data.release]
    ignore_changes       = [boot_disk[0].initialize_params[0].image_id]
    precondition {
      condition     = can(regex("^cr.yandex/${var.registry_id}/snippethub@sha256:[a-f0-9]{64}$", var.image)) && startswith(var.image, "cr.yandex/")
      error_message = "Use the digest reference from build-image.sh for this registry."
    }
    precondition {
      condition     = can(regex("^[A-Za-z0-9.-]+:2135$", local.endpoint)) && startswith(local.database, "/")
      error_message = "Check YDB API endpoint (host:2135) and database path."
    }
  }
}
