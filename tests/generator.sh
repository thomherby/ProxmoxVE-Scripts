#!/usr/bin/env bash
# Use a disposable local origin to exercise the real feature branch workflow.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
git() {
  if [[ $* == 'remote get-url --push origin' ]]; then
    echo "https://github.com/thomherby/ProxmoxVE-Scripts.git"
  else
    command git "$@"
  fi
}
reject() {
  if "$@" >"$tmp/log" 2>&1; then
    echo "Unexpected success: $*" >&2
    exit 1
  fi
}
reject bash ct/archyne.sh update -1
reject bash ct/archyne.sh check extra
reject bash ct/archyne.sh unknown
git init -q -b main "$tmp/repo"
cp -r LICENSE README.md src ct install json lib tools templates tests "$tmp/repo/"
cd "$tmp/repo"
git add .
git -c user.name=test -c user.email=test@users.noreply.github.com commit -qm "Fixture"
git clone -q --bare . "$tmp/origin"
git remote add origin "$tmp/origin"
reject bash tools/new-app.sh ../bad
reject bash tools/new-app.sh archyne
touch untracked
reject bash tools/new-app.sh another-app
rm untracked
bash tools/new-app.sh another-app
[[ $(git branch --show-current) == feat/lxc-another-app ]]
reject bash tools/new-app.sh another-app
reject bash tools/new-app.sh wrong-branch
reject python3 tools/build.py
# A renamed copy simulates a second completed app without starting a guest.
sed 's/archyne/another-app/g' src/ct/archyne.sh > src/ct/another-app.sh
sed 's/archyne/another-app/g' install/archyne-install.sh > install/another-app-install.sh
sed 's/archyne/another-app/g' json/archyne.json > json/another-app.json
python3 tools/build.py
python3 tools/build.py --check
bash -c "$(cat ct/another-app.sh)" another-app check
git diff --exit-code -- ct/archyne.sh
grep -Fq 'ct/another-app.sh' README.md
echo '# branch-only change' >> install/another-app-install.sh
reject python3 tools/build.py --check
python3 tools/build.py
grep -Fq '# branch-only change' ct/another-app.sh
sed -i 's/"cpu": 1/"cpu": 2/' json/another-app.json
reject python3 tools/build.py
printf 'gh%s_%025d\n' p 0 > sample
reject python3 tests/sensitive.py
grep -q 'possible credential' "$tmp/log"
if grep -Fqf sample "$tmp/log"; then exit 1; fi
printf '%d.%d.%d.%d\n' 192 168 50 2 > sample
reject python3 tests/sensitive.py
grep -q 'private address' "$tmp/log"
echo "Generator, isolation and sensitive data fixtures passed."

# Keep the real local Git transport. Stub only the URL check and GitHub CLI.
rm sample
sed -i 's/"cpu": 2/"cpu": 1/' json/another-app.json
printf '#!/bin/bash\nexit 0\n' > tests/check.sh
git add .
git -c user.name=test -c user.email=test@users.noreply.github.com commit -qm "Add test application"
reject bash tools/open-pr.sh another-app
gh() {
  case "$1 $2" in
    "pr list") if [[ -e "$tmp/created" ]]; then echo "fixture-url"; fi ;;
    "pr create") echo "$*" >> "$tmp/created" ;;
    *) return 1 ;;
  esac
}
export tmp
export -f gh git
bash tools/open-pr.sh another-app > "$tmp/published"
grep -q 'feat/lxc-another-app/ct/another-app.sh' "$tmp/published"
grep -q -- '--base main --head feat/lxc-another-app' "$tmp/created"
bash tools/open-pr.sh another-app > "$tmp/repeated"
grep -q 'fixture-url' "$tmp/repeated"
[[ $(grep -c '^pr create ' "$tmp/created") == 1 ]]
[[ $(git rev-parse main) == "$(git --git-dir="$tmp/origin" rev-parse main)" ]]
echo "PR creation and reuse passed against a local origin."
