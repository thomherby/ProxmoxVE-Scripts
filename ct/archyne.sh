#!/usr/bin/env bash
# Standalone Archyne LXC installer for Proxmox VE
# MIT License
# 
# Copyright (c) 2021-2026 tteck | community-scripts ORG
# 
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
# 
# The above copyright notice and this permission notice shall be included in all
# copies or substantial portions of the Software.
# 
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.
set -euo pipefail
case ${1:-install}:$# in
  install:0|install:1) args=(install archyne) ;;
  check:1) args=(check archyne) ;;
  update:2) args=(update archyne "$2") ;;
  *) echo "Usage: archyne.sh [check | install | update CTID]" >&2; exit 1 ;;
esac
dir=$(mktemp -d)
trap 'rm -rf -- "$dir"' EXIT
mkdir "$dir"/{ct,install,lib}
cat > "$dir/run.sh" <<'ARCHYNE_COMPONENT'
#!/usr/bin/env bash
# Run from a trusted, local checkout on the PVE host.
set -euo pipefail

fail() { printf '%s\n' "$*" >&2; exit 1; }
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
mode=${1:-}
slug=${2:-}
case "$mode:$#" in
  check:2|install:2) ;;
  update:3) [[ $3 =~ ^[1-9][0-9]{2,8}$ ]] || fail "Invalid CT ID." ;;
  *) fail "Usage: bash run.sh {check APP | install APP | update APP CTID}" ;;
esac
[[ $slug =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || fail "Invalid app slug."
ct="$root/ct/$slug.sh"
installer="$root/install/$slug-install.sh"
for file in "$ct" "$installer"; do
  [[ -s $file && -f $file && ! -L $file ]] || fail "Missing or invalid file: $file"
  bash -n "$file"
  grep -Fq 'PRIVATE_TODO' "$file" && fail "Unfinished template: $file"
done
grep -Fxq "APP=\"$slug\"" "$ct" || fail "APP must match the file name."
grep -Fxq "printf '%s\\n' '$slug' > /etc/proxmoxve-private-app" "$installer" ||
  fail "Missing application marker for $slug."
if [[ $mode == check ]]; then
  printf 'Validated %s (static checks only).\n' "$slug"
  exit 0
fi

(( EUID == 0 )) || fail "Run on the Proxmox VE host as root."
for tool in pveversion pct curl sha256sum; do
  command -v "$tool" >/dev/null || fail "Missing command: $tool"
done
pveversion >/dev/null || fail "Cannot identify PVE."
# Keep stdin attached to the terminal for upstream menus. Only code and
# the slug go to the guest, never the host checkout or its Git credentials.
payload=$(cat "$root/lib/bootstrap.sh" "$ct")
if [[ $mode == update ]]; then
  exec pct exec "$3" -- bash -c "$payload" private-update update "$slug"
fi
export COMMUNITY_SCRIPTS_ROOT="$root"
exec bash -c "$payload" private-install install "$slug"
ARCHYNE_COMPONENT
cat > "$dir/ct/archyne.sh" <<'ARCHYNE_COMPONENT'
#!/usr/bin/env bash
# Copyright (c) 2021-2026 community-scripts ORG
# Adapted from community-scripts/DevScripts AGENTS.md (MIT, see LICENSE).
# Source: https://github.com/archyne/archyne
# shellcheck disable=SC2034
APP="archyne"
[[ ${private_slug:-} == "$APP" ]] || { echo "Use run.sh." >&2; exit 1; }
var_tags="${var_tags:-private;diagrams}"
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
  [[ ${private_mode:-} == update ]] || exit 1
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
[[ ${private_mode:-} == install ]] || exit 1
if [[ ${CT_TYPE:-} != 1 || $var_os != debian || $var_version != 13 ]]; then
  msg_error "Archyne requires an unprivileged Debian 13 LXC."
  exit 1
fi
build_container
description
msg_ok "Archyne is available at https://${IP}/"
echo "Trust or replace the self-signed certificate before using offline features."
ARCHYNE_COMPONENT
cat > "$dir/install/archyne-install.sh" <<'ARCHYNE_COMPONENT'
#!/usr/bin/env bash
# Copyright (c) 2021-2026 community-scripts ORG
# Adapted from community-scripts/DevScripts AGENTS.md (MIT, see LICENSE).
# Source: https://github.com/archyne/archyne
# shellcheck disable=SC1091
source /dev/stdin <<<"${FUNCTIONS_FILE_PATH:?Run through Community Scripts}"
color
verb_ip6
catch_errors

if ! (source /etc/os-release && [[ $ID == debian && $VERSION_ID == 13 ]]) ||
  [[ ! -d /run/systemd/system || $EUID != 0 ]] || command -v pveversion >/dev/null; then
  msg_error "Expected a fresh Debian 13 systemd container."
  exit 1
fi
for path in /opt/archyne /etc/nginx /etc/ssl/archyne /usr/local/sbin/archyne-release /etc/proxmoxve-private-app; do
  if [[ -e $path || -L $path ]]; then
    msg_error "Refusing to overwrite $path. Use a fresh container."
    exit 1
  fi
done
setting_up_container
network_check
update_os

msg_info "Installing Archyne dependencies"
install_packages_with_retry nginx ca-certificates curl openssl jq tar gzip util-linux
msg_ok "Installed Archyne dependencies"

msg_info "Configuring HTTPS for Archyne"
create_self_signed_cert archyne
install -d -m 0755 /opt/archyne /opt/archyne/releases
cat > /etc/nginx/sites-available/archyne <<'NGINX'
server {
    listen 80;
    server_name _;
    return 301 https://$host$request_uri;
}
server {
    listen 443 ssl;
    server_name _;
    ssl_certificate /etc/ssl/archyne/archyne.crt;
    ssl_certificate_key /etc/ssl/archyne/archyne.key;
    root /opt/archyne/current/dist;
    # npm normalizes file timestamps across releases.
    etag off;
    if_modified_since off;
    add_header Cache-Control "no-cache" always;
    add_header Cross-Origin-Opener-Policy same-origin always;
    add_header Cross-Origin-Embedder-Policy require-corp always;
    add_header X-Content-Type-Options nosniff always;
    location = /manifest.webmanifest { default_type application/manifest+json; }
    location / { try_files $uri $uri/ =404; }
}
NGINX
nginx_enable_site archyne
msg_ok "Configured HTTPS for Archyne"

# The guest uses the same transaction on first install and on host-driven updates.
# GitHub publishes desktop binaries. The static web build ships in the npm tarball.
cat > /usr/local/sbin/archyne-release <<'RELEASE'
#!/usr/bin/env bash
set -euo pipefail
umask 022
fail() { echo "Archyne: $*" >&2; exit 1; }
root=/opt/archyne
cert=/etc/ssl/archyne/archyne.crt
registry=https://registry.npmjs.org/archyne
exec 9<"$root"
flock -n 9 || fail "Another release operation is running."

healthy() {
  local dir=$1 version=$2 entry file
  systemctl is-active --quiet nginx || return 1
  grep -Fq "const VERSION = \"$version-" "$dir/dist/sw.js" || return 1
  entry=$(grep -m1 -oE 'assets/main-[[:alnum:]_-]+\.js' "$dir/dist/index.html") || return 1
  [[ -n $entry && -s "$dir/dist/$entry" ]] || return 1
  for file in index.html sw.js "$entry"; do
    curl -q -fsS --noproxy '*' --cacert "$cert" --max-time 15 \
      "https://127.0.0.1/${file%index.html}" | cmp -s "$dir/dist/$file" - || return 1
  done
}

old=
case ${1:-} in
  install)
    [[ ! -e "$root/current" && ! -L "$root/current" ]] || fail "Already installed."
    ;;
  update)
    old=$(readlink "$root/current") || fail "Missing current release."
    [[ $old =~ ^releases/([0-9]+\.[0-9]+\.[0-9]+)$ ]] || fail "Unexpected release path."
    installed=${BASH_REMATCH[1]}
    healthy "$root/$old" "$installed" || fail "Check nginx, the TLS certificate and the installed build before updating."
    ;;
  *) fail "Expected install or update." ;;
esac

work=$(mktemp -d "$root/.stage.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
fetch() {
  curl -q -fsS --proto '=https' --connect-timeout 10 --max-time 180 --retry 2 "$1" -o "$2"
}
fetch "$registry/latest" "$work/meta"
version=$(jq -er 'select(.name == "archyne") | .version' "$work/meta")
[[ $version =~ ^2\.[0-9]+\.[0-9]+$ ]] || fail "Review unsupported release $version before upgrading."
if [[ -n $old ]]; then
  if [[ $installed == "$version" ]]; then
    echo "Archyne $installed is healthy. No changes needed."
    exit 0
  fi
  dpkg --compare-versions "$version" gt "$installed" || fail "Refusing downgrade to $version."
fi

target="releases/$version"
[[ ! -e "$root/$target" && ! -L "$root/$target" ]] || fail "Inspect existing $target before retrying."
expected=$(jq -er '.dist.integrity' "$work/meta")
fetch "$registry/-/archyne-$version.tgz" "$work/web.tgz"
actual=$(openssl dgst -sha512 -binary "$work/web.tgz" | openssl base64 -A)
[[ $expected == "sha512-$actual" ]] || fail "npm SHA-512 integrity check failed."
# Reject links and special files before extracting any part of the package.
tar -tvzf "$work/web.tgz" | awk '/^[-d]/ {next} {bad=1} END {exit bad}' ||
  fail "Unsafe package contents."
tar -xzf "$work/web.tgz" --no-same-owner --no-same-permissions -C "$work" \
  package/dist package/package.json package/LICENSE package/NOTICE package/THIRD-PARTY-NOTICES.md
jq -e --arg v "$version" '.name == "archyne" and .version == $v' "$work/package/package.json" >/dev/null ||
  fail "Unexpected package identity."
grep -Fq '<title>Archyne' "$work/package/dist/index.html" || fail "Missing editor."
mv -T "$work/package" "$root/$target"
ln -s "$target" "$work/next"
mv -Tf "$work/next" "$root/current"
if ! healthy "$root/$target" "$version"; then
  if [[ -n $old ]]; then
    ln -s "$old" "$work/restore"
    mv -Tf "$work/restore" "$root/current"
    healthy "$root/$old" "$installed" || fail "Rollback unhealthy. Check nginx and restore the CT backup."
  else
    unlink "$root/current"
  fi
  mv -T "$root/$target" "$work/rejected"
  fail "HTTPS verification failed. Reverted activation of $version."
fi
echo "Serving Archyne $version."
RELEASE
chmod 0755 /usr/local/sbin/archyne-release
msg_info "Installing the Archyne web editor"
/usr/local/sbin/archyne-release install
msg_ok "Verified Archyne over HTTPS"

motd_ssh
customize
cleanup_lxc
printf '%s\n' 'archyne' > /etc/proxmoxve-private-app
ARCHYNE_COMPONENT
cat > "$dir/lib/bootstrap.sh" <<'ARCHYNE_COMPONENT'
#!/usr/bin/env bash
# The launcher prepends this file to the CT script in a fresh Bash process.
private_mode=${1:?Missing action}
private_slug=${2:?Missing slug}
case "$private_mode" in
  install)
    command -v pveversion >/dev/null || exit 1
    [[ -s ${COMMUNITY_SCRIPTS_ROOT:?}/install/$private_slug-install.sh ]] || exit 1
    ;;
  update)
    if command -v pveversion >/dev/null || [[ ! -f /etc/proxmoxve-private-app ]] ||
      [[ $(< /etc/proxmoxve-private-app) != "$private_slug" ]]; then
      echo "Refusing update: wrong container or missing application marker." >&2
      exit 1
    fi
    unset COMMUNITY_SCRIPTS_ROOT
    ;;
  *) exit 1 ;;
esac
shift 2

# Prevent Git origin detection and any remote fallback for private app scripts.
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

# Keep private runs out of the host's shared diagnostics preferences.
diagnostics_check() { export DIAGNOSTICS=no; }

# A private slug has no entry in the public catalog. Avoid sending it to
# public header, status and breaking-change endpoints. Keep OS checks intact.
get_header() { return 1; }
runtime_script_status_guard() { return 0; }
check_breaking_change_guard() { return 0; }
ARCHYNE_COMPONENT
bash "$dir/run.sh" "${args[@]}"
