#!/usr/bin/env bash
# Start a new app from a verified main or an existing app-specific branch.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
if [[ $# != 1 || ! $1 =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
  echo "Usage: bash tools/new-app.sh <lowercase-app-slug>" >&2
  exit 1
fi
slug=$1
branch="feat/lxc-$slug"
outputs=("src/ct/$slug.sh" "install/$slug-install.sh" "json/$slug.json")
for file in "${outputs[@]}" "ct/$slug.sh"; do
  if [[ -e $file || -L $file ]]; then
    echo "Refusing to overwrite $file." >&2
    exit 1
  fi
done
case $(git branch --show-current) in
  main)
    [[ -z $(git status --porcelain) ]] || { echo "Start with a clean main." >&2; exit 1; }
    git fetch origin main
    [[ $(git rev-parse HEAD) == "$(git rev-parse FETCH_HEAD)" ]] ||
      { echo "Synchronize main with origin/main first." >&2; exit 1; }
    remote=$(git ls-remote --heads origin "$branch")
    [[ -z $remote ]] || { echo "Resume the existing $branch branch." >&2; exit 1; }
    git switch -c "$branch"
    ;;
  "$branch") ;;
  *) echo "Run on main or $branch." >&2; exit 1 ;;
esac
set -C
templates=(ct-template.sh install-template.sh app.json)
for i in "${!outputs[@]}"; do
  sed "s/__SLUG__/$slug/g" "templates/${templates[i]}" > "${outputs[i]}"
done
echo "Complete the APP_TODO items, then run python3 tools/build.py and bash tests/check.sh."
