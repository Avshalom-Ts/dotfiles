#!/usr/bin/env bash
# Capture the live packages and publish the Omarchy setup.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")/.."
source scripts/files.sh
case "${1:-}" in
  --dry-run) preview=true ;;
  '') preview=false ;;
  *) echo "Usage: $0 [--dry-run]" >&2; exit 2 ;;
esac
branch=$(git symbolic-ref --short HEAD)
git remote get-url --push origin >/dev/null
config="$HOME/.config/omarchy"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

for kind in themes; do
  [[ -d "$config/$kind" ]] || { echo "Missing $config/$kind" >&2; exit 1; }
  for dir in "$config/$kind"/*/; do
    [[ -d "$dir" ]] || continue
    if [[ ! -e "$dir.git" ]]; then
      echo "Skipping local $dir (no Git repository)" >&2
      continue
    fi
    url=$(git -C "$dir" config --get remote.origin.url)
    if [[ ! $url =~ ^(https://[^/@]+/|git@[^:]+:|ssh://git@[^/]+/)[^[:space:]?#@]+$ ]]; then
      echo "Check origin for $dir before saving it" >&2
      exit 1
    fi
    printf '%s\n' "$url"
  done | LC_ALL=C sort -u > "$tmp/$kind.txt"
done
theme=$(cat "$HOME/.local/state/omarchy/current/theme.name")
[[ $theme =~ ^[a-z0-9_][a-z0-9._+-]*$ ]]
printf '%s\n' "$theme" > "$tmp/theme.txt"
for file in "${configs[@]}"; do
  live="$HOME/${file#*/}"
  [[ -f $live && ! -L $file ]] || { echo "Check $live and $file" >&2; exit 1; }
  mkdir -p "$tmp/$(dirname "$file")"
  if [[ $file == */shell.json ]]; then
    jq -e 'select(type=="object") | walk(if type=="object" then del(.lat,.lon) else . end)' \
      "$live" > "$tmp/$file"
  else
    cp "$live" "$tmp/$file"
  fi
done

if $preview; then
  ./scripts/packages.sh status
  ./scripts/plugins.sh status
else
  ./scripts/packages.sh review
  ./scripts/plugins.sh review
fi

targets=("${configs[@]}" manifests/{themes,theme}.txt)
publish=("${targets[@]}" bin/.local/bin/dotfiles manifests/{packages,plugins,aur}.txt patches/plugins README.md scripts/{files,install-zsh,packages,plugins,review,restore,snapshot,status}.sh)
for target in "${targets[@]}"; do
  src="$tmp/$target"
  [[ $target != manifests/* ]] || src="$tmp/${target##*/}"
  if ! cmp -s "$src" "$target"; then
    echo "Capture $target"
    if ! $preview; then install -D -m 600 "$src" "$target"; fi
  fi
done
if $preview; then
  git status --short -- "${publish[@]}"
  echo "Would commit the Omarchy setup and push HEAD to origin/$branch"
  exit 0
fi

git add -- "${publish[@]}"
if ! git diff --cached --quiet -- "${publish[@]}"; then
  git commit --only -m "Snapshot Omarchy dotfiles" -- "${publish[@]}"
else
  echo "No new Omarchy changes"
fi
# Retry an earlier failed push even when there is no new commit.
git push origin "HEAD:refs/heads/$branch"
