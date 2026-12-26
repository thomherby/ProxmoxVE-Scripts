#!/usr/bin/env bash
# Copyright (c) 2021-2026 community-scripts ORG
# Adapted from community-scripts/DevScripts AGENTS.md (MIT, see LICENSE).
# Source: APP_TODO
# shellcheck disable=SC1091
source /dev/stdin <<<"${FUNCTIONS_FILE_PATH:?Run through Community Scripts}"
color
verb_ip6
catch_errors
setting_up_container
network_check
update_os

# APP_TODO: replace this stop with installation, configuration and a health check.
install_application() {
  msg_error "This installer is unfinished."
  return 1
}
install_application

motd_ssh
customize
cleanup_lxc
printf '%s\n' '__SLUG__' > /etc/proxmoxve-private-app
