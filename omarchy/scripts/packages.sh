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
  while read -r pkg; do
    pacman -Qq "$pkg" >/dev/null 2>&1 && continue
    if pacman -Si "$pkg" >/dev/null 2>&1; then
      missing+=("$pkg")
    else
      echo "Unavailable in pacman repositories, review manually: $pkg" >&2
    fi
  done < "$tmp/always"
  if (( ${#missing[@]} )); then
    echo "Install selected packages: ${missing[*]}"
    if [[ ${2:-} != --dry-run ]]; then sudo pacman -S --needed "${missing[@]}"; fi
  fi
  exit 0
fi

pacman -Qqe | sort -u > "$tmp/current"
[[ -s $tmp/current ]] || { echo 'Empty pacman inventory' >&2; exit 1; }
comm -23 "$tmp/current" "$tmp/always" > "$tmp/candidates"
if [[ $mode == init ]]; then
  if [[ ! -e $local_list ]]; then
    mkdir -p "$state"
    install -m 600 "$tmp/candidates" "$local_list"
    echo "Initialized local package list. Use packages.sh review-all to select existing apps."
  fi
  exit 0
fi
touch "$tmp/local"
if [[ -f $local_list ]]; then sort -u "$local_list" > "$tmp/local"; fi
comm -23 "$tmp/candidates" "$tmp/local" > "$tmp/pending"
case $mode in
  status)
    echo "Always install ($(wc -l < "$tmp/always"))"
    while read -r pkg; do
      if pacman -Qq "$pkg" >/dev/null 2>&1; then echo "  $pkg"; else echo "  $pkg (missing)"; fi
    done < "$tmp/always"
    echo "Pending review ($(wc -l < "$tmp/pending"))"
    sed 's/^/  /' "$tmp/pending"
    exit 0 ;;
  review-all) cp "$tmp/candidates" "$tmp/pending" ;;
  review) ;;
  *) echo "Usage: $0 {status|review|review-all|restore [--dry-run]}" >&2; exit 2 ;;
esac
[[ -s $tmp/pending ]] || exit 0
if [[ ! -t 0 || ! -t 1 ]]; then
  echo 'Package review requires a terminal. No decisions saved.' >&2
  exit 1
fi

# Stage all decisions until the user finishes. Esc cancels the whole review.
while [[ -s $tmp/pending ]]; do
  if ! FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null fzf --multi --layout=reverse \
    --prompt='Packages > ' --expect=enter,ctrl-l,ctrl-d,ctrl-f \
    --header=$'Tab: mark multiple (otherwise use cursor)   Esc: cancel\nEnter: always install   Ctrl-L: local only   Ctrl-D: decide later\nCtrl-F: finish and leave remaining choices unchanged' \
    < "$tmp/pending" > "$tmp/choice"; then
    echo "Package review cancelled. Nothing saved." >&2
    exit 1
  fi
  key=$(head -n1 "$tmp/choice")
  [[ $key != ctrl-f ]] || break
  tail -n +2 "$tmp/choice" | sort -u > "$tmp/selected"
  [[ -s $tmp/selected ]] || continue
  case $key in
    enter) cat "$tmp/selected" >> "$tmp/always" ;;
    ctrl-l) cat "$tmp/selected" >> "$tmp/local" ;;
    ctrl-d) ;;
    *) exit 1 ;;
  esac
  comm -23 "$tmp/pending" "$tmp/selected" > "$tmp/next"
  mv "$tmp/next" "$tmp/pending"
  if [[ $key != ctrl-l ]]; then
    sort -u -o "$tmp/local" "$tmp/local"
    comm -23 "$tmp/local" "$tmp/selected" > "$tmp/keep"
    mv "$tmp/keep" "$tmp/local"
  fi
done
sort -u -o "$tmp/always" "$tmp/always"
sort -u -o "$tmp/local" "$tmp/local"
mkdir -p "$state"
install -m 600 "$tmp/local" "$local_list"
if ! cmp -s "$tmp/always" "$list"; then
  install -m 644 "$tmp/always" "$list"
  echo "Always install:"
  cat "$list"
fi
