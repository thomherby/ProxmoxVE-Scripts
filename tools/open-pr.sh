#!/usr/bin/env bash
# Validate and publish a reviewed LXC branch. Never merge.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
fail() { echo "$*" >&2; exit 1; }
[[ $# == 1 && $1 =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || fail "Expected one application slug."
slug=$1
repo=thomherby/ProxmoxVE-Scripts
branch=$(git branch --show-current)
[[ $branch == "feat/lxc-$slug" || $branch == "fix/lxc-$slug-"?* ]] ||
  fail "Expected the feature or fix branch for $slug."
[[ $branch =~ ^[a-z0-9/-]+$ ]] || fail "Use a lowercase branch name with hyphens."
[[ -f ct/$slug.sh ]] || fail "Missing generated CT."
[[ -z $(git status --porcelain) ]] || fail "Review and commit your changes first."
case $(git remote get-url --push origin) in
  "https://github.com/$repo"| "https://github.com/$repo.git"| "git@github.com:$repo.git") ;;
  *) fail "Unexpected origin." ;;
esac
command -v gh >/dev/null || fail "Install and authenticate the GitHub CLI."
git fetch origin main
base=$(git merge-base HEAD FETCH_HEAD)
[[ $base != "$(git rev-parse HEAD)" ]] || fail "No changes to publish."
git diff --check "$base" HEAD
python3 tests/sensitive.py --history "$base"
bash tests/check.sh
url="https://raw.githubusercontent.com/$repo/$branch/ct/$slug.sh"
command_line="bash -c \"\$(curl -fsSL $url)\""
body=$(printf '## %s LXC\n\nLocal static and fixture checks passed. See the diff and changelog for details.\n\nReview the script, host capacity, network and storage before testing in a disposable CT.\n\n~~~bash\n%s\n~~~\n\n- [ ] GitHub Actions passed\n- [ ] Proxmox install, health and update verified\n- [ ] Owner approved the merge' "$slug" "$command_line")
title="Add $slug LXC"
if [[ $branch == fix/* ]]; then title="Fix $slug LXC"; fi
existing=$(gh pr list --repo "$repo" --base main --head "$branch" --state open --json url --jq '.[0].url // empty')
git push -u origin "HEAD:refs/heads/$branch"
if [[ -n $existing ]]; then
  echo "$existing"
else
  gh pr create --repo "$repo" --base main --head "$branch" --title "$title" --body "$body"
fi
echo "$command_line"
