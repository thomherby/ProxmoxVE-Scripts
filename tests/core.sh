#!/usr/bin/env bash
# Exercise the real dispatcher and PVE resolver against a local upstream tree.
# No start, build_container, pct, package operations or real network requests.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
export fixture
fixture=$(realpath "${1:?Pass a local checkout of the pinned community-scripts/core}")
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/ct" "$tmp/install"
cp install/archyne-install.sh "$tmp/install/archyne-install.sh"
export COMMUNITY_SCRIPTS_ROOT="$tmp"
export COMMUNITY_SCRIPTS_NO_PREFETCH=1 COMMUNITY_SCRIPTS_ALLOW_UNOFFICIAL=1
# Replace transport only. Never resolve an unknown path from the Internet.
curl() {
  local url="" dest=""
  while (( $# )); do
    case "$1" in
      -o) dest=$2; shift ;;
      https://*) url=$1 ;;
    esac
    shift
  done
  [[ $url == "$COMMUNITY_SCRIPTS_CORE_URL/"*.func ]] || return 22
  local file="$fixture/${url#"$COMMUNITY_SCRIPTS_CORE_URL/"}"
  if [[ -n $dest ]]; then cp "$file" "$dest"; else cat "$file"; fi
}
pveversion() { echo 'pve-manager/9.0.0/test'; }
export -f curl pveversion
# Run in a separate process because upstream sets traps and shell options.
bash -c "$(cat lib/bootstrap.sh)
APP=archyne
variables
diagnostics_check
[[ \$DIAGNOSTICS == no && \$var_install == archyne-install ]] || exit 1
_pve_fetch_install_script
[[ \$_install_script == \"\$(cat \"\$COMMUNITY_SCRIPTS_ROOT/install/archyne-install.sh\")\" ]] || exit 1
[[ \$(_cs_remote_url install/missing.sh) == file:///dev/null/install/missing.sh ]] || exit 1
echo 'Local installer resolved by the pinned PVE backend.'" test install archyne
