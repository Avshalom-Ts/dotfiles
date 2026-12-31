#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$(realpath "$0")")/.."
mode=${1:-status}
state="$HOME/.local/state/omarchy/dotfiles"
list=manifests/themes.txt
local_list="$state/themes-local.txt"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
label=Themes
review_inventory=current
awk 'NF && !/^#/' "$list" | sort -u > "$tmp/always"
for dir in "$HOME/.config/omarchy/themes"/*; do
  [[ -e "$dir/.git" ]] || continue
  url=$(git -C "$dir" config --get remote.origin.url) || continue
  if [[ ! $url =~ ^(https://[^/@]+/|git@[^:]+:|ssh://git@[^/]+/)[^[:space:]?#@]+$ ]]; then
    echo "Skipping unsupported theme origin in $dir" >&2
    continue
  fi
  printf '%s\n' "$url"
done | sort -u > "$tmp/current"

# Offer legacy unpinned selections again so they can be made local or deferred.
awk 'NF && !/^#/ {print $1}' manifests/themes.lock | sort -u > "$tmp/approved"
comm -23 "$tmp/always" "$tmp/approved" > "$tmp/revisit"
if [[ -s $tmp/revisit ]]; then
  echo "Saved themes awaiting approval. Use dotfiles approve themes, Ctrl-L for local only, or Ctrl-D to defer:"
  cat "$tmp/revisit"
fi
source scripts/review.sh
