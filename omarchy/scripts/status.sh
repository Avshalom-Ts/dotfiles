#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")/.."
source scripts/files.sh
export DOTFILES_HEADING='' DOTFILES_SUBHEAD='' DOTFILES_RESET=''
if [[ -t 1 && ${TERM:-} != dumb && -z ${NO_COLOR:-} ]]; then
  DOTFILES_HEADING=$'\e[1;36m'
  DOTFILES_SUBHEAD=$'\e[1;33m'
  DOTFILES_RESET=$'\e[0m'
fi
printf '%sGit status%s\n' "$DOTFILES_HEADING" "$DOTFILES_RESET"
if root=$(git rev-parse --show-toplevel 2>/dev/null); then
  git -C "$root" status --short --branch --untracked-files=all
else
  echo "Git repository unavailable"
fi
echo

printf '%s%-10s %-36s %s%s\n' "$DOTFILES_HEADING" PACKAGE FILE STATUS "$DOTFILES_RESET"
for file in "${files[@]}"; do
  rel=${file#*/}
  live="$HOME/$rel"
  if [[ ! -f $file ]]; then state="Source missing"
  elif [[ -L $live && $live -ef $file ]]; then state=Linked
  elif [[ -L $live && ! -e $live ]]; then state="Broken link"
  elif [[ -L $live ]]; then state="Linked elsewhere"
  elif [[ ! -e $live ]]; then state=Missing
  elif [[ $live -ef $file && -L $(dirname "$live") ]]; then state="Linked directory"
  else state="Not linked"
  fi
  printf '%-10s %-36s %s\n' "${file%%/*}" "~/$rel" "$state"
done

echo
./scripts/packages.sh status
./scripts/plugins.sh status
./scripts/themes.sh status
