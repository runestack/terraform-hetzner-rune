# ignore_changes keeps Terraform from replacing a server, and with it all data on
# it, when the version, the SSH key or the image changes.
#
# A mocked provider never plans a replacement, so these compare the values that
# would cause one. A comparison of the server's id would always pass.

mock_provider "hcloud" {
  # Made-up ids are letters, and the firewall takes only numbers.
  mock_resource "hcloud_server" {
    defaults = { id = "1" }
  }
  mock_resource "hcloud_firewall" {
    defaults = { id = "2" }
  }
}

variables {
  ssh_keys = ["1"]
}

run "first_apply" {
}

run "a_new_version_key_and_image_keep_the_server" {
  command = plan
  variables {
    rune_version = "v0.0.1-dev.154"
    ssh_keys     = ["2"]
    image        = "image-2"
  }
  assert {
    condition     = strcontains(local.user_data, "v0.0.1-dev.154")
    error_message = "The new version isn't in the new user data, so this test shows nothing."
  }
  assert {
    condition     = strcontains(hcloud_server.this.user_data, "v0.0.1-dev.153") && !strcontains(hcloud_server.this.user_data, "v0.0.1-dev.154")
    error_message = "New user data would replace the server."
  }
  assert {
    condition     = join(",", hcloud_server.this.ssh_keys) == "1"
    error_message = "A new SSH key would replace the server."
  }
  assert {
    condition     = hcloud_server.this.image == "ubuntu-24.04"
    error_message = "A new image would replace the server."
  }
}
