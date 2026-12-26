# ---------------------------------------------------------------
# terraform-hetzner-rune
#
# Provisions a single Hetzner Cloud server running the Rune server
# (`runed`). Cloud-init installs Rune via the upstream installer
# script and writes a runefile.toml shaped by this module's inputs.
#
# Optional bootstrap (var.bootstrap = true) SSHes in once the
# server is reachable, runs `rune admin bootstrap`, copies the
# token locally, and emits the `rune login` command as an output.
# ---------------------------------------------------------------

locals {
  # Whether rune_version is a release tag, v0.0.1-dev.153 or newer. The
  # installer is fetched from that tag, so a branch name or "latest" would run
  # whatever it holds at boot time. Older releases let a service's secret or
  # configmap mount write outside its directory (GHSA-gx7f-hvxj-966q).
  # Only the shapes Rune releases, vX.Y.Z with -dev.N or -rc.N or neither, and
  # no leading zeros: anything else names no release and would fail at boot.
  rune_dev_build = try(tonumber(regex("^v0\\.0\\.1-dev\\.(0|[1-9][0-9]*)$", var.rune_version)[0]), null)
  rune_version_ok = (
    local.rune_dev_build != null
    ? coalesce(local.rune_dev_build, 0) >= 153
    : can(regex("^v(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)(-(dev|rc)\\.(0|[1-9][0-9]*))?$", var.rune_version)) && !startswith(var.rune_version, "v0.0.0")
  )

  name = var.name != "" ? var.name : "rune-${var.environment}"

  # Sorted KEY=VALUE lines for /etc/rune/runed.env. Sorting keeps
  # the rendered user_data stable across applies when var iteration
  # order differs. The values are quoted, with the four characters escaped
  # that systemd reads specially inside double quotes.
  runed_env_file = join("\n", [
    for k in sort(keys(var.runed_environment)) :
    "${k}=\"${replace(var.runed_environment[k], "/([\"\\\\$`])/", "\\$1")}\""
  ])

  # The user_data script is rendered with module inputs. Cloud-init
  # is at-most-once: changing user_data does NOT re-run on existing
  # servers, so changes here only take effect on a fresh apply.
  user_data = templatefile("${path.module}/templates/user_data.sh.tftpl", {
    rune_version      = var.rune_version
    runefile          = local.runefile
    runed_environment = local.runed_env_file
  })

  # jsonencode leaves the DEL character as it is, and TOML allows it only escaped.
  runefile = replace(templatefile("${path.module}/templates/runefile.toml.tftpl", {
    grpc_address      = ":${var.grpc_port}"
    http_address      = ":${var.http_port}"
    cluster_cidr      = var.cluster_cidr
    node_role         = var.node_role
    log_level         = var.log_level
    log_format        = var.log_format
    metrics_addr      = var.metrics_addr
    acme_email        = var.acme_email
    docker_registries = var.docker_registries
  }), "\u007f", "\\u007f")

  base_labels = {
    rune             = "true"
    rune-environment = var.environment
  }
  server_labels = merge(local.base_labels, var.labels)
}

resource "hcloud_server" "this" {
  name        = local.name
  image       = var.image
  server_type = var.server_type
  location    = var.location
  ssh_keys    = var.ssh_keys
  backups     = var.enable_backups
  user_data   = local.user_data
  labels      = local.server_labels

  public_net {
    ipv4_enabled = true
    ipv6_enabled = var.enable_ipv6
  }

  lifecycle {
    # Cloud-init runs at-most-once per server, so a changed user_data
    # never re-executes on an existing host — but Terraform's default
    # is to mark the server for REPLACEMENT (destroy + create) on any
    # user_data drift. That would wipe /var/lib/rune (KEK, BadgerDB
    # store) and any host-local volumes, which is almost never what
    # an operator who just bumped `rune_version` actually wants.
    #
    # Ignoring user_data lets the variable advance freely in code
    # (semantically tracking the desired install) while in-place
    # upgrades happen out-of-band via `scripts/upgrade-server.sh`
    # over SSH. New servers created from scratch still pick up the
    # current `rune_version` via the rendered template.
    #
    # To deliberately force a fresh server at a new version
    # (greenfield / DR rebuild), use `terraform apply -replace=...`
    # or taint the server — both bypass this ignore_changes.
    # A changed SSH key or image would replace the server too.
    ignore_changes = [user_data, ssh_keys, image]

    precondition {
      condition     = local.rune_version_ok
      error_message = "rune_version must be a release tag, v0.0.1-dev.153 or newer, written in full, such as v0.0.1-dev.153."
    }
  }
}

resource "hcloud_firewall" "this" {
  count = var.create_firewall ? 1 : 0

  name   = "${local.name}-fw"
  labels = local.base_labels

  # SSH
  rule {
    direction  = "in"
    protocol   = "tcp"
    port       = "22"
    source_ips = var.ssh_allowed_cidrs
  }

  # rune gRPC + HTTP API
  rule {
    direction  = "in"
    protocol   = "tcp"
    port       = tostring(var.grpc_port)
    source_ips = var.api_allowed_cidrs
  }
  rule {
    direction  = "in"
    protocol   = "tcp"
    port       = tostring(var.http_port)
    source_ips = var.api_allowed_cidrs
  }

  # Edge ingress (only opened when this node terminates traffic)
  dynamic "rule" {
    for_each = var.node_role == "edge" ? [80, 443] : []
    content {
      direction  = "in"
      protocol   = "tcp"
      port       = tostring(rule.value)
      source_ips = var.ingress_allowed_cidrs
    }
  }

  # Extra ports the operator wants reachable (e.g. 8080 for an app)
  dynamic "rule" {
    for_each = var.extra_inbound_tcp_ports
    content {
      direction  = "in"
      protocol   = "tcp"
      port       = tostring(rule.value)
      source_ips = var.api_allowed_cidrs
    }
  }

  # ICMP — useful for ping and PMTUD
  rule {
    direction  = "in"
    protocol   = "icmp"
    source_ips = ["0.0.0.0/0", "::/0"]
  }
}

resource "hcloud_firewall_attachment" "this" {
  count       = var.create_firewall ? 1 : 0
  firewall_id = hcloud_firewall.this[0].id
  server_ids  = [hcloud_server.this.id]
}
