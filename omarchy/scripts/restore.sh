#!/usr/bin/env bash
# Restore trusted manifests and all four Omarchy Stow packages.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")/.."
source scripts/files.sh
config="$HOME/.config/omarchy"
case "${1:-}" in
  --dry-run) preview=true ;;
  '') preview=false ;;
  *) echo "Usage: $0 [--dry-run]" >&2; exit 2 ;;
esac
theme=$(cat manifests/theme.txt)
[[ $theme =~ ^[a-z0-9_][a-z0-9._+-]*$ ]]
for file in "${files[@]}"; do
  [[ -f $file && ! -L $file ]] || { echo "Missing regular file: $file" >&2; exit 1; }
  path="$HOME/${file#*/}"
  if [[ -e $path && ! -f $path && ! -L $path ]]; then
    echo "Unexpected target: $path" >&2
    exit 1
  fi
done
echo "Check Kitty, jq, Stow and Zsh setup"
if ! $preview; then
  missing=()
  for pkg in kitty jq stow; do
    command -v "$pkg" >/dev/null || missing+=("$pkg")
  done
  if (( ${#missing[@]} )); then
    sudo pacman -S --needed "${missing[@]}"
  fi
  ./scripts/install-zsh.sh
  mkdir -p "$config"/{themes,plugins}
fi
if command -v jq >/dev/null; then
  jq -e 'type=="object"' shell/.config/omarchy/shell.json >/dev/null
fi
./scripts/packages.sh restore "$@"
installed() {
  local dir
  for dir in "$config/$1"/*/; do
    [[ -e "$dir.git" ]] || continue
    [[ $(git -C "$dir" config --get remote.origin.url) == "$2" ]] && return 0
  done
  return 1
}
for kind in themes plugins; do
  while IFS= read -r url || [[ -n $url ]]; do
    [[ -n $url && $url != '#'* ]] || continue
    installed "$kind" "$url" && continue
    omarchy-git-url-check "$url"
    if [[ $kind == themes ]]; then
      name=$(basename -- "${url##*:}" .git | sed -E 's/^omarchy-//;s/-theme$//' | tr '[:upper:]' '[:lower:]')
      path="$config/themes/$name"
      if [[ -e $path || -L $path ]]; then
        echo "Refusing to overwrite $path" >&2
        exit 1
      fi
      command_args=(omarchy theme install "$url")
    else
      command_args=(omarchy plugin add "$url" --yes)
    fi
    echo "Install $kind from $url"
    if ! $preview; then "${command_args[@]}" </dev/null; fi
  done < "manifests/$kind.txt"
done
./scripts/plugins.sh apply "$@"

backup=
pending=()
recover() {
  local file rel path
  for file in "${pending[@]}"; do
    rel=${file#*/}
    path="$HOME/$rel"
    if [[ -L $path && $path -ef $file ]]; then
      unlink "$path"
    fi
    if [[ -n $backup && ( -e $backup/$rel || -L $backup/$rel ) && ! -e $path && ! -L $path ]]; then
      mv -T -- "$backup/$rel" "$path"
    fi
  done
}
trap recover EXIT
for file in "${files[@]}"; do
  rel=${file#*/}
  path="$HOME/$rel"
  [[ -L $path && $path -ef $file ]] && continue
  pending+=("$file")
  if [[ -e $path || -L $path ]]; then
    echo "Back up $path"
    if ! $preview; then
      if [[ -z $backup ]]; then
        mkdir -p "$HOME/.local/state/omarchy"
        backup=$(mktemp -d "$HOME/.local/state/omarchy/dotfiles-backup.XXXXXXXX")
        echo "Backup directory: $backup"
      fi
      mkdir -p "$(dirname "$backup/$rel")"
      mv -T -- "$path" "$backup/$rel"
    fi
  fi
done
echo "Stow bin, kitty, shell and zsh and apply $theme"
if ! $preview; then
  stow --no-folding -d "$PWD" -t "$HOME" bin kitty shell zsh
  for file in "${files[@]}"; do
    path="$HOME/${file#*/}"
    [[ -L $path && $path -ef $file ]] || { echo "Link failed: $path" >&2; exit 1; }
  done
  trap - EXIT
  omarchy theme set "$theme"
  ./scripts/packages.sh init
fi
