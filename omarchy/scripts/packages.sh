#!/usr/bin/env bash
# Only the portable list belongs in Git. Local choices stay on this PC.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$(realpath "$0")")/.."
list=manifests/packages.txt
state="$HOME/.local/state/omarchy/dotfiles"
local_list="$state/packages-local.txt"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mode=${1:-status}

# Pacman package names only. Never pass options from a manifest to sudo.
awk 'NF && $0 !~ /^[a-z0-9@_+][a-z0-9@._+-]*$/ {print "Invalid package at line " NR > "/dev/stderr"; exit 1} NF' \
  "$list" | sort -u > "$tmp/always"

if [[ $mode == restore ]]; then
  [[ $# == 1 || ( $# == 2 && $2 == --dry-run ) ]] || exit 2
  missing=()
  aur=()
  while read -r pkg; do
    pacman -Qq "$pkg" >/dev/null 2>&1 && continue
    if pacman -Si "$pkg" >/dev/null 2>&1; then
      missing+=("$pkg")
    elif grep -Fxq -- "$pkg" manifests/aur.txt; then
      aur+=("$pkg")
    else
      echo "Unavailable in pacman repositories, review manually: $pkg" >&2
    fi
  done < "$tmp/always"
  if (( ${#missing[@]} )); then
    echo "Install selected packages: ${missing[*]}"
    if [[ ${2:-} != --dry-run ]]; then sudo pacman -S --needed "${missing[@]}"; fi
  fi
  if (( ${#aur[@]} )); then
    echo "Build selected AUR packages with yay: ${aur[*]}"
    if [[ ${2:-} != --dry-run ]]; then
      command -v yay >/dev/null || { echo "Install yay to restore AUR packages." >&2; exit 1; }
      yay -S --aur --needed "${aur[@]}"
    fi
  fi
  exit 0
fi

pacman -Qqe | sort -u > "$tmp/current"
[[ -s $tmp/current ]] || { echo 'Empty pacman inventory' >&2; exit 1; }
label=Packages
review_inventory=candidates
source scripts/review.sh
