# Changelog

All notable changes to this module are documented here. Format
follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/);
versioning follows [SemVer](https://semver.org/).

This module is pre-1.0 and tracks Rune's own pre-1.0 development.
Breaking changes can land on any minor bump (`0.x.0`) until
`v1.0.0`. Patch bumps (`0.x.y`) stay backwards-compatible.

## [Unreleased]

## [0.0.1] - 2026-12-23

### Added
- Initial public release. Mirrors the shape of
  `terraform-digitalocean-rune` so operators can switch providers
  with a one-line module source swap.
- Single-server provisioning on Hetzner Cloud (`hcloud_server`,
  optional `hcloud_firewall` + `hcloud_firewall_attachment`).
- Cloud-init installs Rune with the installer from the tag in
  `rune_version`, never from a branch. The default is v0.0.1-dev.153, the
  first release with the fix for GHSA-gx7f-hvxj-966q, and `rune_version`
  has to be a full release tag, v0.0.1-dev.153 or newer.
- runed runs as the `rune` user, from the unit the installer writes. The
  runefile is `/etc/rune/runefile.toml`; `runed_environment` is read from
  `/etc/rune/runed.env` through a drop-in, which also gives runed the
  `disk` group so that it can format and mount block volumes.
- `node_role` toggle between `edge` (binds :80/:443, runs ACME) and
  `worker`.
- Optional `bootstrap = true` flow: SSHes in, runs
  `rune admin bootstrap` against `grpc_port`, copies the token to disk,
  outputs the ready-to-paste `rune login` command.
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
