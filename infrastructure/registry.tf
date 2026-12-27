resource "yandex_container_registry" "images" {
  name = "${local.project_name}-registry"
  lifecycle { prevent_destroy = true }
}

resource "yandex_container_registry_iam_binding" "runtime" {
  registry_id = yandex_container_registry.images.id
  role        = "container-registry.images.puller"
  members     = ["serviceAccount:${yandex_iam_service_account.api.id}"]
}
