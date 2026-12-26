#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")/.."
source scripts/files.sh
printf '%-10s %-36s %s\n' PACKAGE FILE STATUS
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
