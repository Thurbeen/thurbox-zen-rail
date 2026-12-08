#!/usr/bin/env bash
set -euo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd)
cd "$REPO"

for tool in stylua selene shellcheck tmux git thurbox thurbox-cli fleet; do
  command -v "$tool" >/dev/null || {
    echo "missing: $tool" >&2
    exit 2
  }
done

if [ -n "$(git status --porcelain)" ]; then
  echo "commit first: the end-to-end test installs this repository's HEAD" >&2
  exit 2
fi

stylua --check mods lib
selene mods lib
shellcheck scripts/check.sh tests/sandbox.sh tests/e2e.sh tests/independence.sh tests/recipe.sh tests/media.sh demo/record.sh
bash tests/independence.sh
bash tests/recipe.sh
bash tests/media.sh
bash tests/e2e.sh
