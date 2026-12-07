#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

status=0

fail() {
  echo "FAIL: $*" >&2
  status=1
}

while IFS= read -r path; do
  fail "commits media, publish it as a release asset instead: $path"
done < <(git ls-files | grep -i -E '\.(png|jpe?g|gif|webp|bmp|tiff?|mp4|webm|mov|mkv|avi|cast)$|(^|/)(media|captures)/' || true)

for script in demo/*.sh; do
  [ -f "$script" ] || continue
  grep -q -E '"theme": *"doom"' "$script" || fail "$script does not set the thurbox theme to doom"
  while IFS= read -r hit; do
    fail "$script reads the theme from a variable: $hit"
  done < <(grep -n -i -E '\$\{?[a-z_]*theme|"theme": *"(%s|\$)' "$script" || true)
done

[ "$status" = 0 ] && echo "media: no media committed, demos pin the doom theme"
exit "$status"
