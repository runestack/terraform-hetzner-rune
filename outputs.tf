output "server_id" {
  description = "Hetzner Cloud server ID."
  value       = hcloud_server.this.id
}

output "server_name" {
  description = "Server name (var.name when set, otherwise 'rune-<environment>')."
  value       = hcloud_server.this.name
}

output "ipv4_address" {
  description = "Public IPv4 address of the server."
  value       = hcloud_server.this.ipv4_address
}

output "ipv6_address" {
  description = "Public IPv6 address of the server (empty if disabled)."
  value       = hcloud_server.this.ipv6_address
}

output "location" {
  description = "Hetzner location the server lives in."
  value       = hcloud_server.this.location
}

output "grpc_endpoint" {
  description = "Address to point the rune CLI `--server` flag at."
  value       = "${hcloud_server.this.ipv4_address}:${var.grpc_port}"
}

output "http_endpoint" {
  description = "URL of the dashboard and the HTTP API. runed serves them on the server's own 127.0.0.1 only: open an SSH tunnel first (see Dashboard in the README)."
  value       = "http://127.0.0.1:${var.http_port}"
}

output "firewall_id" {
  description = "Firewall ID (empty when create_firewall = false)."
  value       = var.create_firewall ? hcloud_firewall.this[0].id : ""
}

# --- Bootstrap outputs (empty when bootstrap = false) ---

output "bootstrap_token_path" {
  description = "Local path where the admin bootstrap token was written. Empty when bootstrap = false."
  value       = var.bootstrap ? abspath(var.bootstrap_token_path) : ""
}

output "rune_login_command" {
  description = "Ready-to-paste `rune login` command. Empty when bootstrap = false."
  value       = var.bootstrap ? local.rune_login_command : ""
}
