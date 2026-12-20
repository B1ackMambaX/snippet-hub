variable "name" { type = string }
variable "folder_id" { type = string }
variable "registry_id" { type = string }
variable "image" { type = string }
variable "bucket" { type = string }
variable "allowed" { type = list(string) }
variable "network" { type = object({ zone = string, vm_cidr = string, alb_subnets = map(string) }) }
variable "vm" { type = object({ cores = number, memory_gb = number, disk_gb = number }) }
variable "tls" { type = object({ domain = string, certificate_id = string }) }
