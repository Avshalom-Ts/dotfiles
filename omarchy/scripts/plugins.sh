#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$(realpath "$0")")/.."
mode=${1:-status}
state="$HOME/.local/state/omarchy/dotfiles"
list=manifests/plugins.txt
local_list="$state/plugins-local.txt"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
label=Plugins
review_inventory=current
if [[ $mode == apply ]]; then
  [[ $# == 1 || ( $# == 2 && $2 == --dry-run ) ]] || exit 2
fi
awk 'NF && !/^#/' "$list" | sort -u > "$tmp/always"
: > "$tmp/current"
for dir in "$HOME/.config/omarchy/plugins"/*; do
  [[ -e "$dir/.git" ]] || continue
  url=$(git -C "$dir" config --get remote.origin.url)
  if [[ ! $url =~ ^(https://[^/@]+/|git@[^:]+:|ssh://git@[^/]+/)[^[:space:]?#@]+$ ]]; then
    echo "Check origin for $dir before saving it" >&2
    exit 1
  fi
  printf '%s\n' "$url" >> "$tmp/current"
  id=${dir##*/}
  [[ $mode == apply ]] || continue
  grep -Fxq -- "$url" "$tmp/always" || continue
  for patch in "$PWD/patches/plugins/$id.patch" "$state/patches/plugins/$id.patch"; do
    [[ -f $patch ]] || continue
    if [[ $(head -n1 "$patch") != "Origin: $url" ]]; then
      echo "Wrong repository for $patch" >&2
      exit 1
    fi
    if git -C "$dir" apply --reverse --check "$patch" 2>/dev/null; then
      echo "Already applied $patch"
    elif git -C "$dir" apply --check "$patch"; then
      echo "Apply $patch"
      if [[ ${2:-} != --dry-run ]]; then git -C "$dir" apply "$patch"; fi
    else
      echo "Patch conflict in $patch. Review the checkout before retrying." >&2
      exit 1
    fi
  done
done
if [[ $mode == apply ]]; then exit 0; fi
sort -u -o "$tmp/current" "$tmp/current"
source scripts/review.sh
