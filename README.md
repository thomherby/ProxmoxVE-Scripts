# ProxmoxVE-Scripts

Independent Proxmox VE installers using the [Community Scripts Core](https://github.com/community-scripts/core/tree/079776e8192b01544181d2673f008746c26c68bb). MIT licensed. See [LICENSE](LICENSE).

## Application catalog

<!-- catalog:start -->
| LXC | Purpose | vCPU / MiB / GiB | Access | Source |
|---|---|---|---|---|
| [Archyne](https://github.com/archyne/archyne) | Visual Mermaid diagram editor | 1 / 512 / 4 | HTTPS 443 | [Script](ct/archyne.sh) |
<!-- catalog:end -->

## Archyne LXC

[Archyne](https://github.com/archyne/archyne) is a browser-based Mermaid editor. This installer serves its static npm build through nginx in an unprivileged Debian 13 container. The tested resource settings were 1 vCPU, 512 MiB RAM and 4 GiB disk.

**Verified on Proxmox VE 9.2.25 (amd64)**

The Advanced Install option created an unprivileged Debian 13 LXC and installed Archyne 2.0.1. The nginx configuration and HTTPS health checks passed. A subsequent update from the Proxmox host verified the running version and skipped reinstallation because 2.0.1 was current.

The upgrade from 2.0.0 to 2.0.1 was tested locally with nginx. Rollback was tested with simulated failures.

Review the [script](ct/archyne.sh), host capacity, storage and network before running as root. Use a disposable test environment first.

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

## Add an LXC

Start from an up-to-date, clean checkout of `main` on a development machine.
Use a lowercase slug. For example, this creates `feat/lxc-example-app` and
switches to it after checking the local and remote branches.

```bash
bash tools/new-app.sh example-app
```

| Path | Role |
|---|---|
| `src/ct/<slug>.sh` | Editable host settings and in-guest update function |
| `install/<slug>-install.sh` | Guest installation, service setup and health check |
| `json/<slug>.json` | Catalog metadata and resource defaults |
| `lib/` | Shared launcher and pinned Core bootstrap |
| `ct/<slug>.sh` | Generated standalone entry point for users |
| `templates/` | Starting files for the generator |
| `vm/` | Separate VM workflow |

Replace all template stubs. Add release, rollback and wrong-target tests,
document recovery and update the changelog. Keep the source URLs and
resource defaults in sync. Run the following from the project root.

```bash
python3 tools/build.py
bash tests/check.sh
git diff --check
```

The builder updates the catalog and assembles each CT from the same
checkout. Only the generated file is fetched from this repository at
runtime. The installer uses the upstream Core and downloads application
packages separately. No Python build dependency is added to Proxmox.
Existing guests retain the original `/etc/proxmoxve-private-app` marker.

Review all files, use your GitHub no-reply commit identity and commit
the changes including generated files. Publish from the app branch with
an authenticated GitHub CLI.

```bash
bash tools/open-pr.sh example-app
```

This runs local checks, pushes the branch, opens or reuses its PR against
`main` and prints a branch-specific test command. Use `fix/lxc-<slug>-<topic>`
for fixes. Only merge after successful checks, a disposable Proxmox test
and explicit owner approval. Delete the branch after merging if desired.
The stable URL uses `main` in place of the feature branch.

## Validation

Development checks require Git, Bash, Python 3, ShellCheck, jq, OpenSSL,
dpkg, flock and standard GNU tools. GitHub Actions checks pushes and PRs.
The sensitive data scan uses patterns for common tokens, keys, email
addresses, local hostnames and private IPv4 addresses. Review changes
manually before publishing. CI runs after the push and cannot prevent
the initial exposure of a secret.

For Core integration changes run `bash tests/core.sh /path/to/core` as an
unprivileged user with a trusted checkout of the revision in
`lib/bootstrap.sh`. It simulates HTTP transport and PVE detection and
verifies the upstream resolver returns the local guest installer.
