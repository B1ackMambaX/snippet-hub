variable "name" { type = string }
resource "yandex_container_registry" "images" {
  name = "${var.name}-registry"
  lifecycle { prevent_destroy = true }
}
output "id" { value = yandex_container_registry.images.id }
