#!/usr/bin/env bash
# Copyright (c) 2021-2026 community-scripts ORG
# Adapted from community-scripts/DevScripts AGENTS.md (MIT, see LICENSE).
# Source: APP_TODO
# shellcheck disable=SC2034
APP="__SLUG__"
[[ ${script_slug:-} == "$APP" ]] || { echo "Run the generated ct file." >&2; exit 1; }
var_tags="${var_tags:-utility}"
var_cpu="${var_cpu:-1}"
var_ram="${var_ram:-512}"
var_disk="${var_disk:-4}"
var_os="${var_os:-debian}"
var_version="${var_version:-13}"
var_unprivileged="${var_unprivileged:-1}"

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
  # APP_TODO: check version, preserve data, upgrade and verify service health.
  msg_error "This updater is unfinished."
  exit 1
}

start
[[ ${script_mode:-} == install ]] || exit 1
build_container
description
msg_ok "Completed successfully!"
