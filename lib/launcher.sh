#!/usr/bin/env bash
# The generated entry point calls this only after unpacking all components.
launch() {
  local slug=$1 root=$2 mode=${3-install} payload tool file
  shift 2
  case "$mode:$#" in
    install:0|install:1|check:1) ;;
    update:2) [[ $2 =~ ^[1-9][0-9]{2,8}$ ]] || { echo "Invalid CT ID." >&2; return 1; } ;;
    *) echo "Usage: bash ct/$slug.sh [check | install | update CTID]" >&2; return 1 ;;
  esac
  local guest="$root/install/$slug-install.sh"
  local host="$root/host.sh"
  for file in "$host" "$guest"; do
    bash -n "$file"
  done
  if [[ $mode == check ]]; then
    echo "Validated $slug (static checks only)."
    return 0
  fi
  (( EUID == 0 )) || { echo "Run on the Proxmox VE host as root." >&2; return 1; }
  for tool in pveversion pct curl sha256sum; do
    command -v "$tool" >/dev/null || { echo "Missing command: $tool" >&2; return 1; }
  done
  pveversion >/dev/null
  payload=$(< "$host")
  if [[ $mode == update ]]; then
    pct exec "$2" -- bash -c "$payload" pve-update update "$slug"
  else
    COMMUNITY_SCRIPTS_ROOT="$root" bash -c "$payload" pve-install install "$slug"
  fi
}
