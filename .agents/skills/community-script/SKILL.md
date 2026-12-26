---
name: community-script
description: Create or update an independent Proxmox VE installer from an application URL in thomherby/ProxmoxVE-Scripts. Use for Community Script requests with an LXC, CT or VM target.
---

# Community Script

Read AGENTS.md and README.md. Use the official app docs, supported platforms, latest stable artifacts and published digests. Compare the Community Scripts and DevScripts catalogs, the pinned Core revision and this repository. Preserve upstream notices. Respect an explicit LXC or VM choice. Ask before changing platform or using Docker.

1. Confirm the public destination and inspect origin/main, existing branches and open PRs. Resume matching work or start one app branch from current main. Use bash tools/new-app.sh <slug> for a new LXC, feat/vm-<slug> for a VM or fix/lxc-<slug>-<topic> for fixes.
2. Complete source files, metadata, upgrades, health checks, recovery instructions and tests. Keep app data and configuration on update. Run python3 tools/build.py for LXC. Never edit a generated entry point by hand. Follow vm/README.md for VM work.
3. Run bash tests/check.sh and test the pinned Core resolver for integration changes. Check the full diff and no-reply author and committer identities. Scan all new commits for sensitive data before pushing.
4. Use bash tools/open-pr.sh <slug> for LXC or equivalent GitHub tools. Verify the remote diff, CI, and the branch-specific download. Include a copyable test command, resource estimates, update behavior, limitations and PR link in the response. Clearly distinguish simulations from live results.
5. Keep the PR open for live testing and owner approval. Never deploy a guest as a side effect of writing scripts.
