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

# Edge node terminating ACME-managed TLS for one or more services
# whose `expose.host` resolves to the server's IP.
module "rune" {
  source = "../.."

  environment = var.environment
  location    = var.location
  ssh_keys    = [var.ssh_key_name]

  node_role  = "edge"
  acme_email = var.acme_email
}

output "ipv4_address" { value = module.rune.ipv4_address }
output "grpc_endpoint" { value = module.rune.grpc_endpoint }

output "next_steps" {
  value = <<-EOT
    1. Point your DNS A record at: ${module.rune.ipv4_address}
    2. Wait for cloud-init: ssh root@${module.rune.ipv4_address} 'tail -f /var/log/user-data.log'
    3. Bootstrap:           ssh root@${module.rune.ipv4_address} 'rune admin bootstrap --out-file /tmp/rune-admin.token'
    4. Login + cast a service with expose.host + tls.mode = auto.
  EOT
}
