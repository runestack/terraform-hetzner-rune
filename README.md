# terraform-hetzner-rune

Provision a [Rune](https://github.com/runestack/rune) node on
Hetzner Cloud: server, firewall, cloud-init installation, and an
optional one-shot admin bootstrap.

> Open-source Terraform module. Tracks Rune releases under
> `var.rune_version`.

## Features

- **Single-server** provisioning with sensible defaults
  (Ubuntu 24.04, `cx23`, `nbg1`). When Hetzner has none of that size
  left, set another `server_type` or `location`.
- **Cloud-init** writes a templated `runefile.toml`, then runs
  `install-server.sh` from the tag in `var.rune_version`, which
  installs that release.
- **Edge or worker** role via `var.node_role`. Edge nodes bind
  :80/:443, open them in the firewall, and run the ACME
  orchestrator for `tls.mode = auto` services.
- **Optional bootstrap** (`var.bootstrap = true`) that waits for
  the gRPC port, runs `rune admin bootstrap`, copies the token
  locally, and emits a ready-to-paste `rune login` command as an
  output.
- **Hetzner Cloud volumes** can be attached as Rune `Volume`
  resources via the `hcloud-volume` storage driver — see
  [Hetzner Cloud volumes](#hetzner-cloud-volumes) below.

## Quick start

```hcl
module "rune" {
  source  = "runestack/rune/hetzner"
  version = "0.0.1"

  ssh_keys = ["my-laptop"]

  node_role  = "edge"
  acme_email = "ops@example.com"
}

output "ipv4_address" {
  value = module.rune.ipv4_address
}

output "grpc_endpoint" {
  value = module.rune.grpc_endpoint
}
```

```bash
export HCLOUD_TOKEN="<your-hcloud-token>"
terraform init
terraform apply
```

Then point your DNS at `module.rune.ipv4_address` and SSH in to
bootstrap, or set `bootstrap = true` to do it automatically.

## Examples

| Path | What it shows |
|---|---|
| [`examples/minimal`](./examples/minimal) | Single worker node, no TLS. |
| [`examples/edge-with-tls`](./examples/edge-with-tls) | Edge node with ACME-managed TLS. |
| [`examples/with-bootstrap`](./examples/with-bootstrap) | Edge + automated `rune admin bootstrap`. |

## Hetzner Cloud volumes

The matching `hcloud-volume` storage driver (in the Rune binary)
provisions and attaches Hetzner Cloud Block Storage volumes. The
driver resolves Rune nodes to Hetzner servers via
`GET /v1/servers?name=<hostname>`, so **the node's OS hostname must
equal the Hetzner server name** (`var.name`, default
`rune-<environment>`). This module sets it for you on first boot
via cloud-init.

A later change of `name`, or of `environment` while `name` is empty, renames the
server but not its hostname, and Rune can't attach volumes anymore. So change the
hostname with it, on the server:

```bash
hostnamectl set-hostname <new-name>
systemctl restart runed
```

To use it, after the node is up:

```bash
rune create secret hcloud-api-token \
  --from-literal=token=<your-hcloud-token> \
  -n shared

cat <<'EOF' | rune cast -
storageClass:
  name: hcloud-volumes-nbg1
  driver: hcloud-volume
  parameters:
    location: nbg1
    fsType: ext4
    apiToken: secret:hcloud-api-token.shared.rune/token
EOF
```

Notes:
- Hetzner Cloud volumes are **location-pinned** — create one
  StorageClass per location for multi-location clusters and use
  `allowedTopologies` to keep claims targeted.
- Hetzner does **not support volume snapshots**; the driver
  advertises `Capabilities.Snapshots = false`, so
  `rune snapshot create / restore` against an `hcloud-volume`
  class is rejected at cast time.
- Expand is **offline only** — the volume must be unbound before
  `rune volume resize` succeeds.

See the [persistent storage guide](https://docs.runestack.io/guides/persistent-storage/)
for the full operator walk-through.

## After `terraform apply`

If you set `bootstrap = true`, you're done — paste the
`rune_login_command` output. Otherwise:

```bash
ssh root@$(terraform output -raw ipv4_address) \
  'rune admin bootstrap --out-file /tmp/rune-admin.token'

scp root@$(terraform output -raw ipv4_address):/tmp/rune-admin.token \
  ./rune-admin.token

rune login dev \
  --server $(terraform output -raw grpc_endpoint) \
  --token-file ./rune-admin.token
```

## Dashboard

Without TLS, which this module has no option for yet, runed serves the dashboard and
the HTTP API on the server's own `127.0.0.1` only. To open them from your
machine, start an SSH tunnel:

```bash
ssh -N -L 7861:127.0.0.1:7861 root@$(terraform output -raw ipv4_address)
```

Then go to the `http_endpoint` output, `http://127.0.0.1:7861`. With another
`http_port`, use that instead of 7861.

## Cloud-init is at-most-once

Cloud-init runs **only on first boot**. Changing `var.rune_version`
or any value rendered into `runefile.toml` after the server exists
will NOT take effect on the running server. To prevent accidental
data loss, the server has `lifecycle { ignore_changes = [user_data, ssh_keys, image] }`
in [`main.tf`](main.tf) — bumping `var.rune_version` advances the
variable in code without triggering a destroy/recreate. Existing
servers are upgraded out-of-band; new servers created from scratch
still pick up the current value.

So a new version of this module, or a new `rune_version`, changes nothing
on servers that already exist: they keep running the release they were
created with until you upgrade them.

But the firewall follows a changed `grpc_port`, `http_port` or `node_role` at once, while
`runed` keeps its runefile. So first make the same change in `/etc/rune/runefile.toml`
on the server, and run `systemctl restart runed`.

A changed `ssh_keys` or `image` only affects new servers too. To change the SSH
keys of a server that exists, edit `/root/.ssh/authorized_keys` on it.

### Upgrade paths

| Scenario | Path |
| --- | --- |
| Routine version bump on an existing server | On the server, run the new release's `upgrade-server.sh`, e.g. `curl -fsSL https://raw.githubusercontent.com/runestack/rune/refs/tags/v0.0.1-dev.153/scripts/upgrade-server.sh \| sudo bash -s -- --version v0.0.1-dev.153`. It swaps the binaries, restarts `runed`, and rolls back automatically on failure. Then set `var.rune_version` to the same release, so new servers start there too. |
| Force a fresh server on a new version | `terraform apply -replace=module.rune.hcloud_server.this` — bypasses `ignore_changes` and recreates. **Wipes** `/var/lib/rune` (KEK, BadgerDB store) and any host-local volumes. Hetzner Cloud volumes provisioned via `hcloud-volume` survive; see [Hetzner Cloud volumes](#hetzner-cloud-volumes). |
| Re-render `runefile.toml` only | Out-of-band: edit `/etc/rune/runefile.toml` on the host and `systemctl restart runed`. |

## If the first boot fails

The log is `/var/log/user-data.log` on the server. cloud-init doesn't run its
script again, so neither a restart nor another `terraform apply` repairs it. Fix
the cause, then run the script yourself. It writes `/etc/rune/runefile.toml` anew, so
correct a wrong runefile in the script:

```bash
bash /var/lib/cloud/instance/scripts/part-001
```

Or start over with a new server, as long as there is nothing on this one yet:
`terraform apply -replace=module.rune.hcloud_server.this`.

## Delete the server

`terraform destroy` deletes the server with everything on its disk: `/var/lib/rune`
(KEK, BadgerDB store) and all host-local volumes. Hetzner Cloud volumes that Rune
created aren't in Terraform's state. They stay, and cost money until you delete
them. The admin token file on your machine stays too, and is of no more use.

Changing `location` deletes the same data, because Terraform then replaces the
server. Before you apply, look for `must be replaced` in the plan.

## Replace the admin token

Bootstrapping works once per server: `rune admin bootstrap` refuses while an
admin token exists. So `terraform apply -replace` of the bootstrap step fails
on a server that stays. Create a new token with the current one instead:

```bash
rune admin token create --name admin-2 --subject-id root \
  --out-file ./new-admin.token
```

The server lists and revokes tokens only for clients on the server itself. So
open an SSH tunnel:

```bash
ssh -N -L 17863:127.0.0.1:7863 root@$(terraform output -raw ipv4_address)
```

With another `grpc_port`, use that instead of 7863. In another terminal, log in through
the tunnel with the new token, and revoke the old one:

```bash
rune login dev-tunnel --server localhost:17863 \
  --token-file ./new-admin.token
rune admin token list --json   # the "id" of the old one, bootstrap-admin-...
rune admin token revoke --id <id>
```

Then log in as before, but with `./new-admin.token`, and remove the tunnel's
context with `rune context delete dev-tunnel`.

## If the bootstrap step keeps failing

When the step was interrupted, or ran on a server that was already bootstrapped,
every apply repeats it and fails with `cluster already bootstrapped`. Don't
replace the server for this. Look for the token at `bootstrap_token_path` on
your machine. If it never got there, copy `/tmp/rune-admin.token` from the
server, and delete it there. Then tell Terraform that the step is done:

```bash
terraform untaint 'module.rune.null_resource.bootstrap[0]'
```

## Compatibility

- Terraform `>= 1.5.0`
- `hetznercloud/hcloud` provider `>= 1.45, < 2.0`
- Ubuntu 24.04 LTS (older releases may work; not supported)
- The `hcloud-volume` driver requires Rune `>= v0.0.1-dev.46`.

## Related modules

| Cloud | Module |
|---|---|
| DigitalOcean | [`runestack/rune/digitalocean`](https://github.com/runestack/terraform-digitalocean-rune) |
| Hetzner Cloud | This repo |
| AWS | `runestack/rune/aws` |
| GCP | `runestack/rune/google` |
| Azure | `runestack/rune/azurerm` *(planned)* |

## Contributing

Issues and PRs welcome. Please run `terraform fmt -recursive` and
`terraform validate` (in the root and each `examples/*` directory)
before opening a PR; CI will block otherwise.

## License

MIT — see [LICENSE](./LICENSE).
