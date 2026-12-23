# Changelog

All notable changes to this module are documented here. Format
follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/);
versioning follows [SemVer](https://semver.org/).

This module is pre-1.0 and tracks Rune's own pre-1.0 development.
Breaking changes can land on any minor bump (`0.x.0`) until
`v1.0.0`. Patch bumps (`0.x.y`) stay backwards-compatible.

## [Unreleased]

### Security
- New servers get v0.0.1-dev.153 by default, instead of v0.0.1-dev.46.
  Releases before v0.0.1-dev.153 let a service's secret or configmap mount
  write files outside its directory (GHSA-gx7f-hvxj-966q), so `rune_version`
  now has to be v0.0.1-dev.153 or newer.
- The installer comes from the tag in `rune_version`, not from rune's
  `master` branch, which holds an installer from November 2025. So
  `rune_version` has to be a full release tag such as `v0.0.1-dev.153`.

### Changed
- runed now runs as the `rune` user, from the unit the installer writes,
  as on any other Rune server. The runefile stays at
  `/etc/rune/runefile.toml`, and `runed_environment` is still read from
  `/etc/rune/runed.env`, now through a drop-in.
- The bootstrap step connects to `grpc_port`, also when it isn't 7863.
- runed gets the `disk` group through that drop-in, so that it can format
  and mount block volumes as the `rune` user.

**Breaking:** a configuration that sets `rune_version` to an older
release, or to a branch, no longer plans, also when its server exists
already. Set it to v0.0.1-dev.153 or newer. That doesn't touch an
existing server: it ignores user data changes, so with the default
`rune_version` a plan after updating the module shows nothing new for
it. To upgrade one, run the release's `upgrade-server.sh` on it, as
the README's upgrade table describes.

## [0.0.1] - 2026-05-15

### Added
- Initial public release. Mirrors the shape of
  `terraform-digitalocean-rune` so operators can switch providers
  with a one-line module source swap.
- Single-server provisioning on Hetzner Cloud (`hcloud_server`,
  optional `hcloud_firewall` + `hcloud_firewall_attachment`).
- Cloud-init installs `runed` via the upstream installer pinned to
  `var.rune_version` (default `v0.0.1-dev.46`).
- `node_role` toggle between `edge` (binds :80/:443, runs ACME) and
  `worker`.
- Optional `bootstrap = true` flow: SSHes in, runs
  `rune admin bootstrap`, copies the token to disk, outputs the
  ready-to-paste `rune login` command.
- `var.docker_registries` / `var.runed_environment` for registry
  credential bootstrapping into Rune Secrets (same shape as the
  DigitalOcean module).
- Examples: `minimal`, `edge-with-tls`, `with-bootstrap`.

### Storage
- Companion `hcloud-volume` storage driver landed in
  `rune v0.0.1-dev.46`. Provision and attach Hetzner Cloud Block
  Storage volumes as Rune `Volume` resources by creating a
  StorageClass with `driver: hcloud-volume` and
  `parameters.location` set to the server's Hetzner location.
  Snapshots are unsupported (Hetzner has no volume-snapshot API).
  Expand is supported but offline only.

[Unreleased]: https://github.com/runestack/terraform-hetzner-rune/compare/v0.0.1...HEAD
[0.0.1]: https://github.com/runestack/terraform-hetzner-rune/releases/tag/v0.0.1
