terraform {
  required_version = ">= 1.5.0"
  required_providers {
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = ">= 1.45, < 2.0"
    }
  }
}

provider "hcloud" {
  token = var.hcloud_token
}

module "rune" {
  source = "../.."

  environment = "dev"
  location    = "nbg1"
  ssh_keys    = [var.ssh_key_name]

  # Single worker node — no edge ingress, no ACME.
  node_role = "worker"
}

output "grpc_endpoint" { value = module.rune.grpc_endpoint }
output "ipv4_address" { value = module.rune.ipv4_address }
