variable "hcloud_token" {
  type      = string
  sensitive = true
}

variable "ssh_key_name" {
  type = string
}

variable "environment" {
  type    = string
  default = "edge"
}

variable "location" {
  type    = string
  default = "nbg1"
}

variable "acme_email" {
  type        = string
  description = "Required: Let's Encrypt account email."
}
