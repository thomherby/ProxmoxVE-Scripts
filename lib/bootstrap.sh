#!/usr/bin/env bash
# The launcher prepends this file to the CT script in a fresh Bash process.
script_mode=${1:?Missing action}
script_slug=${2:?Missing slug}
case "$script_mode" in
  install)
    command -v pveversion >/dev/null || exit 1
    [[ -s ${COMMUNITY_SCRIPTS_ROOT:?}/install/$script_slug-install.sh ]] || exit 1
    ;;
  update)
    if command -v pveversion >/dev/null || [[ ! -f /etc/proxmoxve-private-app ]] ||
      [[ $(< /etc/proxmoxve-private-app) != "$script_slug" ]]; then
      echo "Refusing update: wrong container or missing application marker." >&2
      exit 1
    fi
    unset COMMUNITY_SCRIPTS_ROOT
    ;;
  *) exit 1 ;;
esac
shift 2

# Prevent Git origin detection and any remote fallback for bundled app scripts.
unset COMMUNITY_SCRIPTS_CORE_DIR COMMUNITY_SCRIPTS_DIR _LXC_BUILD_DISPATCHED
unset LXC_PLATFORM var_count _CS_COUNT_INDEX
export DIAGNOSTICS=no
export COMMUNITY_SCRIPTS_URL=file:///dev/null
core_rev=079776e8192b01544181d2673f008746c26c68bb
core_sha256=3e2a8dc4eeedb58f6158df529c15a1ec50ac82f1e81d44184eb9da745fdc7515
export COMMUNITY_SCRIPTS_CORE_URL="https://raw.githubusercontent.com/community-scripts/core/$core_rev"

boot=$(mktemp) || exit 1
trap 'rm -f -- "$boot"' EXIT
curl -q --proto '=https' -fsS --connect-timeout 10 --max-time 45 --retry 2 \
  "$COMMUNITY_SCRIPTS_CORE_URL/core/build.func" -o "$boot" || exit 1
printf '%s  %s\n' "$core_sha256" "$boot" | sha256sum --check --status || {
  echo "Core bootstrap checksum mismatch." >&2
  exit 1
}
core_code=$(< "$boot")
rm -f -- "$boot"
trap - EXIT
# shellcheck disable=SC1090
source <(printf "%s\n" "$core_code")
unset core_code
for helper in variables start build_container _pve_fetch_install_script; do
  declare -F "$helper" >/dev/null || { echo "Missing core helper: $helper" >&2; exit 1; }
done

# Keep independent runs out of the host's shared diagnostics preferences.
diagnostics_check() { export DIAGNOSTICS=no; }

# An independent script has no entry in the public catalog. Avoid sending it to
# public header, status and breaking-change endpoints. Keep OS checks intact.
get_header() { return 1; }
runtime_script_status_guard() { return 0; }
check_breaking_change_guard() { return 0; }
