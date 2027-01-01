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
  ./scripts/themes.sh status
else
  ./scripts/packages.sh review
  ./scripts/plugins.sh review
  ./scripts/themes.sh review
  python3 scripts/pins.py manifest
fi

# The active desktop can use a different theme from the restore default.
portable_theme() {
  local name=$1 dir="$config/themes/$1" url
  [[ $name =~ ^[a-z0-9_][a-z0-9._+-]*$ ]] || return 1
  if [[ -e $dir || -L $dir ]]; then
    [[ -e $dir/.git ]] || return 1
    url=$(git -C "$dir" config --get remote.origin.url) || return 1
    grep -Fxq -- "$url" manifests/themes.txt
  else
    [[ -d /usr/share/omarchy/themes/$name ]]
  fi
}
theme=$(cat "$HOME/.local/state/omarchy/current/theme.name")
if ! portable_theme "$theme"; then
  saved=$(cat manifests/theme.txt)
  if ! portable_theme "$saved"; then
    saved=ethereal
    portable_theme "$saved" || { echo "Choose a built-in or shared theme first." >&2; exit 1; }
  fi
  echo "Leaving $theme local. Restore will use $saved."
  theme=$saved
fi
printf '%s\n' "$theme" > "$tmp/theme.txt"

targets=("${configs[@]}" manifests/theme.txt)
publish=(scripts/install-plugin.py scripts/audits.py scripts/pins.py manifests/{themes,plugins}.lock "${targets[@]}" bin/.local/bin/dotfiles manifests/{packages,plugins,themes,aur}.txt patches/plugins README.md dotfile-cli-usage.md scripts/{files,install-zsh,packages,plugins,review,restore,snapshot,status,themes}.sh)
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
