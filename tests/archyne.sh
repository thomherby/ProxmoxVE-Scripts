#!/usr/bin/env bash
# Exercise the guest release transaction without networking or system services.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export tmp
reject() {
  if "$@" >"$tmp/log" 2>&1; then
    echo "Unexpected success: $*" >&2
    exit 1
  fi
}

# The bootstrap must refuse a different guest before loading the Core.
sed "s|/etc/proxmoxve-private-app|$tmp/marker|g" lib/bootstrap.sh > "$tmp/boot"
echo another-app > "$tmp/marker"
reject bash "$tmp/boot" update archyne
grep -q 'wrong container' "$tmp/log"
reject bash src/ct/archyne.sh

# Simulate the menu result. The guest build must only run for a supported CT.
cat > "$tmp/menu" <<'MENU'
set -e
script_slug=archyne
script_mode=install
header_info() { :; }
variables() { var_install="$APP-install"; }
color() { :; }
catch_errors() { :; }
CT_TYPE=$1
start() { :; }
msg_error() { echo "$*" >&2; }
build_container() { touch "$tmp/build"; }
description() { :; }
msg_ok() { :; }
MENU
cat src/ct/archyne.sh >> "$tmp/menu"
reject bash "$tmp/menu" 0
reject env var_version=12 bash "$tmp/menu" 1
[[ ! -e $tmp/build ]]
bash "$tmp/menu" 1 >/dev/null
[[ -e $tmp/build ]]

sed -n "/^cat .*<<'RELEASE'/,/^RELEASE$/p" install/archyne-install.sh |
  sed '1d;$d' > "$tmp/release"
grep -qx 'root=/opt/archyne' "$tmp/release"
bash -n "$tmp/release"
shellcheck "$tmp/release"
sed -i "s|^root=/opt/archyne$|root=$tmp|" "$tmp/release"
cd "$tmp"
mkdir -p releases package/dist/assets
touch package/{LICENSE,NOTICE,THIRD-PARTY-NOTICES.md}
echo '<title>Archyne</title><script src="./assets/main-test.js"></script>' > package/dist/index.html

systemctl() { [[ ! -e $tmp/inactive ]]; }
curl() {
  local url="" out=""
  while (( $# )); do
    case $1 in
      https://*) url=$1 ;;
      -o) out=$2; shift ;;
    esac
    shift
  done
  case $url in
    https://registry.npmjs.org/archyne/latest) cp "$tmp/meta" "$out" ;;
    https://registry.npmjs.org/archyne/-/archyne-*.tgz) cp "$tmp/package.tgz" "$out" ;;
    https://127.0.0.1/*)
      local path=${url#https://127.0.0.1/}
      if [[ $path == sw.js && $(readlink "$tmp/current") == releases/2.0.2 && -e $tmp/stale ]]; then
        echo stale
      else
        cat "$tmp/current/dist/${path:-index.html}"
      fi ;;
    *) return 22 ;;
  esac
}
export -f systemctl curl

publish() {
  local integrity
  printf '{"name":"archyne","version":"%s"}\n' "$1" > package/package.json
  printf 'const VERSION = "%s-test";\n' "$1" > package/dist/sw.js
  echo "$1" > package/dist/assets/main-test.js
  tar -czf package.tgz package
  integrity=$(openssl dgst -sha512 -binary package.tgz | openssl base64 -A)
  printf '{"name":"archyne","version":"%s","dist":{"integrity":"sha512-%s"}}\n' "$1" "$integrity" > meta
}

publish 2.0.1
reject bash release update
bash release install
reject bash release install
mv package.tgz saved
bash release update
touch inactive
reject bash release update
rm inactive
publish 2.0.0
reject bash release update
publish 3.0.0
reject bash release update
publish 2.0.2
echo corrupt >> package.tgz
reject bash release update
grep -q 'integrity check failed' log
ln -s /dev/null package/dist/link
publish 2.0.2
reject bash release update
grep -q 'Unsafe package' log
rm package/dist/link
publish 2.0.2
touch stale
reject bash release update
grep -q 'Reverted activation' log
[[ $(readlink current) == releases/2.0.1 && ! -e releases/2.0.2 ]]
rm stale
bash release update
[[ $(readlink current) == releases/2.0.2 && -f releases/2.0.1/dist/index.html ]]
echo "Archyne release and rollback tests passed."
