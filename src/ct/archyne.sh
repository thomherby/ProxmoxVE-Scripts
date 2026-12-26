#!/usr/bin/env bash
# Copyright (c) 2021-2026 community-scripts ORG
# Adapted from community-scripts/DevScripts AGENTS.md (MIT, see LICENSE).
# Source: https://github.com/archyne/archyne
# shellcheck disable=SC2034
APP="archyne"
[[ ${script_slug:-} == "$APP" ]] || { echo "Run the generated ct/archyne.sh." >&2; exit 1; }
var_tags="${var_tags:-diagrams}"
var_cpu="${var_cpu:-1}"
var_ram="${var_ram:-512}"
var_disk="${var_disk:-4}"
var_os="${var_os:-debian}"
var_version="${var_version:-13}"
var_unprivileged="${var_unprivileged:-1}"
var_arm64="${var_arm64:-yes}"

header_info "$APP"
variables
export DIAGNOSTICS=no
color
catch_errors
[[ ${var_install:-} == "$APP-install" ]] || exit 1

function update_script() {
  [[ ${script_mode:-} == update ]] || exit 1
  header_info
  check_container_storage
  check_container_resources
  if [[ ! -x /usr/local/sbin/archyne-release || ! -L /opt/archyne/current ||
        ! -f /etc/nginx/sites-enabled/archyne ]]; then
    msg_error "Missing Archyne installation. Check the CT ID and restore from backup."
    exit 1
  fi
  msg_info "Checking the Archyne web release"
  /usr/local/sbin/archyne-release update
  msg_ok "Archyne is up to date and serving HTTPS"
  exit 0
}

start
[[ ${script_mode:-} == install ]] || exit 1
if [[ ${CT_TYPE:-} != 1 || $var_os != debian || $var_version != 13 ]]; then
  msg_error "Archyne requires an unprivileged Debian 13 LXC."
  exit 1
fi
build_container
description
msg_ok "Archyne is available at https://${IP}/"
echo "Trust or replace the self-signed certificate before using offline features."
