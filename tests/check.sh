#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
shopt -s nullglob
scripts=(lib/*.sh tools/*.sh tests/*.sh templates/*.sh src/ct/*.sh ct/*.sh install/*.sh vm/*.sh)
for file in "${scripts[@]}"; do bash -n "$file"; done
shellcheck "${scripts[@]}"
python3 tests/sensitive.py
python3 tools/build.py --check
for file in ct/*.sh; do
  bash "$file" check
  bash -c "$(cat "$file")" test check
done
bash tests/archyne.sh
bash tests/generator.sh
