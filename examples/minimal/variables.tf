variable "hcloud_token" {
  type        = string
  description = "Hetzner Cloud API token."
  sensitive   = true
}

variable "ssh_key_name" {
  type        = string
  description = "Name of an SSH key already uploaded to your Hetzner Cloud project."
}
