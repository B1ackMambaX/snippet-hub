variable "cloud_id" { type = string }
variable "folder_id" { type = string }
variable "project_name" {
  type    = string
  default = "snippethub"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,34}[a-z0-9]$", var.project_name))
    error_message = "Use a short lowercase resource prefix."
  }
}
variable "bucket_name" { type = string }
variable "public_http" {
  type        = bool
  default     = false
  description = "Allow anyone to use the unauthenticated CRUD API and UI over HTTP."
}
variable "allowed_ingress_cidrs" {
  type    = list(string)
  default = []
  validation {
    condition = var.public_http ? length(var.allowed_ingress_cidrs) == 0 : (
      length(var.allowed_ingress_cidrs) > 0 && alltrue([for c in var.allowed_ingress_cidrs : can(cidrnetmask(c)) && !endswith(c, "/0")])
    )
    error_message = "Set public_http=true without CIDRs, or provide trusted IPv4 ranges with public_http=false."
  }
}
variable "backend_image" {
  type        = string
  default     = ""
  description = "Leave empty only for targeted registry bootstrap."
}
variable "network" {
  type    = object({ zone = string, vm_cidr = string, alb_subnets = map(string) })
  default = { zone = "ru-central1-a", vm_cidr = "10.10.1.0/24", alb_subnets = { ru-central1-a = "10.10.11.0/24", ru-central1-b = "10.10.12.0/24" } }
  validation {
    condition     = length(var.network.alb_subnets) >= 2 && contains(keys(var.network.alb_subnets), var.network.zone) && length(distinct([for c in concat([var.network.vm_cidr], values(var.network.alb_subnets)) : try(cidrhost(c, 0), "")])) == length(var.network.alb_subnets) + 1 && alltrue([for c in concat([var.network.vm_cidr], values(var.network.alb_subnets)) : can(cidrnetmask(c)) && endswith(c, "/24")])
    error_message = "Use distinct IPv4 /24 networks, with at least two ALB zones including the VM zone."
  }
}
variable "vm" {
  type    = object({ cores = number, memory_gb = number, disk_gb = number })
  default = { cores = 2, memory_gb = 4, disk_gb = 20 }
}
provider "yandex" {
  cloud_id  = var.cloud_id
  folder_id = var.folder_id
  zone      = var.network.zone
}
module "registry" {
  source = "./registry"
  name   = var.project_name
}
module "app" {
  source      = "./app"
  name        = var.project_name
  folder_id   = var.folder_id
  registry_id = module.registry.id
  image       = var.backend_image
  bucket      = var.bucket_name
  network     = var.network
  vm          = var.vm
  allowed     = var.public_http ? ["0.0.0.0/0"] : var.allowed_ingress_cidrs
}
# Operator-reviewed commands, never executed by Terraform.
output "table_write_grant" {
  value = "GRANT 'ydb.tables.modify' ON `${module.app.ydb_database}/snippets` TO `${module.app.runtime_sa}@as`;"
}
output "dashboard_id" { value = module.app.dashboard_id }
output "alert_query" { value = module.app.alert_query }
output "registry_id" { value = module.registry.id }
output "backend_image" { value = var.backend_image }
output "registry_prefix" { value = "cr.yandex/${module.registry.id}" }
output "runtime_sa" { value = module.app.runtime_sa }
output "frontend_url" { value = module.app.frontend_url }
output "alb_public_ip" { value = module.app.alb_public_ip }
output "bucket_name" { value = module.app.bucket_name }
output "vm_id" { value = module.app.vm_id }
output "ydb_endpoint" { value = module.app.ydb_endpoint }
output "ydb_database" { value = module.app.ydb_database }
