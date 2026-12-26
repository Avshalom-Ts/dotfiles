#!/usr/bin/env bash
# Keep machine history local. Only explicitly selected names travel with Git.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$(realpath "$0")")/.."
list=manifests/packages.txt
state="$HOME/.local/state/omarchy/dotfiles"
baseline="$state/explicit.txt"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
pacman -Qqe | sort -u > "$tmp/current"
[[ -s $tmp/current ]] || exit 1
valid() {
  [[ $1 =~ ^[a-zA-Z0-9_@+][a-zA-Z0-9._@+-]*$ ]] || { echo "Invalid package name: $1" >&2; exit 1; }
}
while IFS= read -r pkg || [[ -n $pkg ]]; do
  [[ -n $pkg ]] || continue
  valid "$pkg"
  echo "$pkg"
done < "$list" | sort -u > "$tmp/tracked"

case ${1:-status} in
  baseline)
    mkdir -p "$state"
    install -m 600 "$tmp/current" "$baseline"
    echo "Saved $(wc -l < "$baseline") explicit packages in $baseline"
    ;;
  status)
    if [[ -f $baseline ]]; then
      echo 'Explicit package changes since baseline (+ added, - removed or marked as dependency)'
      comm -13 "$baseline" "$tmp/current" | sed 's/^/+ /' > "$tmp/delta"
      comm -23 "$baseline" "$tmp/current" | sed 's/^/- /' >> "$tmp/delta"
      if [[ -s $tmp/delta ]]; then cat "$tmp/delta"; else echo '  No changes'; fi
    else
      echo "Run ./scripts/packages.sh baseline to start tracking changes."
    fi
    echo "Selected for restore ($(wc -l < "$tmp/tracked"))"
    while read -r pkg; do
      if pacman -Qq "$pkg" >/dev/null 2>&1; then echo "  installed  $pkg"; else echo "  missing    $pkg"; fi
    done < "$tmp/tracked"
    ;;
  track|untrack)
    action=$1
    shift
    (( $# )) || { echo "Supply at least one package name" >&2; exit 2; }
    for pkg in "$@"; do
      valid "$pkg"
      if [[ $action == track ]]; then
        pacman -Qq "$pkg" >/dev/null || exit 1
        echo "$pkg" >> "$tmp/tracked"
      else
        awk -v name="$pkg" '$0 != name' "$tmp/tracked" > "$tmp/keep"
        mv "$tmp/keep" "$tmp/tracked"
      fi
    done
    sort -u "$tmp/tracked" > "$list"
    cat "$list"
    ;;
  restore)
    [[ $# == 1 || ( $# == 2 && $2 == --dry-run ) ]] || exit 2
    missing=()
    while read -r pkg; do
      pacman -Qq "$pkg" >/dev/null 2>&1 && continue
      if pacman -Si "$pkg" >/dev/null 2>&1; then
        missing+=("$pkg")
      else
        echo "Review manually (outside configured repositories): $pkg" >&2
      fi
    done < "$tmp/tracked"
    if (( ${#missing[@]} )); then
      echo "Install selected packages: ${missing[*]}"
      if [[ ${2:-} != --dry-run ]]; then sudo pacman -S --needed "${missing[@]}"; fi
    fi
    ;;
  init)
    if [[ ! -e $baseline ]]; then "$0" baseline; fi
    ;;
  *) echo "Usage: $0 {status|baseline|track NAME...|untrack NAME...|restore [--dry-run]}" >&2; exit 2 ;;
esac
