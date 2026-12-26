# ProxmoxVE-Scripts

Independent Proxmox VE installers using the [Community Scripts Core](https://github.com/community-scripts/core/tree/079776e8192b01544181d2673f008746c26c68bb). MIT licensed. See [LICENSE](LICENSE).

## Archyne LXC

[Archyne](https://github.com/archyne/archyne) is a browser-based Mermaid editor. This installer serves its static npm build through nginx in an unprivileged Debian 13 container. Estimated defaults are 1 vCPU, 512 MiB RAM and 4 GiB disk.

**Status** — Local checks passed. Live Proxmox validation is pending. Review the [script](ct/archyne.sh), host capacity, storage and network before running as root. Use a disposable test environment first.

### Install

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/thomherby/ProxmoxVE-Scripts/main/ct/archyne.sh)"
```

For reproducibility replace main with a reviewed commit SHA. The installer uses HTTPS on port 443 with a self-signed certificate and redirects port 80. Verify the fingerprint before trusting it. Restrict access to trusted networks because the editor has no authentication. Back up diagram files separately on the client.

### Update

Back up the container and replace 123 with its verified running CT ID.

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/thomherby/ProxmoxVE-Scripts/main/ct/archyne.sh)" archyne update 123
```

The guest helper checks npm SHA-512 integrity, accepts stable 2.x releases and restores the previous symlink on failed HTTPS checks. Inspect nginx logs, certificate validity and /opt/archyne/current if verification fails. Keep a known good release when pruning inactive builds under /opt/archyne/releases. Restore the CT backup if rollback fails.

### Local validation

Run `bash ct/archyne.sh check` to validate the embedded script pair without creating a container.
