# Shared selection logic, sourced after inventory and manifest validation.
comm -23 "$tmp/current" "$tmp/always" > "$tmp/candidates"
if [[ $mode == init ]]; then
  if [[ ! -e $local_list ]]; then
    mkdir -p "$state"
    install -m 600 "$tmp/candidates" "$local_list"
    echo "Initialized local selection. Use review-all to select existing entries."
  fi
  exit 0
fi
touch "$tmp/local"
if [[ -f $local_list ]]; then sort -u "$local_list" > "$tmp/local"; fi
comm -23 "$tmp/candidates" "$tmp/local" > "$tmp/pending"
printf '%s%s%s\n' "${DOTFILES_HEADING:-}" "$label" "${DOTFILES_RESET:-}"
if [[ -s $tmp/revisit ]]; then
  sort -u -o "$tmp/pending" "$tmp/pending" "$tmp/revisit"
  sort -u -o "$tmp/all" "$tmp/$review_inventory" "$tmp/revisit"
  review_inventory=all
fi
case $mode in
  status)
    printf '%s%s%s\n' "${DOTFILES_SUBHEAD:-}" "Always install ($(wc -l < "$tmp/always"))" "${DOTFILES_RESET:-}"
    while read -r pkg; do
      if grep -Fxq -- "$pkg" "$tmp/current" || { [[ $label == Packages ]] && pacman -Qq "$pkg" >/dev/null 2>&1; }; then echo "  $pkg"; else echo "  $pkg (missing)"; fi
    done < "$tmp/always"
    printf '%s%s%s\n' "${DOTFILES_SUBHEAD:-}" "Pending review ($(wc -l < "$tmp/pending"))" "${DOTFILES_RESET:-}"
    sed 's/^/  /' "$tmp/pending"
    exit 0 ;;
  review-all) cp "$tmp/$review_inventory" "$tmp/pending" ;;
  review) ;;
  *) echo "Usage: $0 {status|review|review-all|restore [--dry-run]}" >&2; exit 2 ;;
esac
[[ -s $tmp/pending ]] || exit 0
if [[ ! -t 0 || ! -t 1 ]]; then
  echo "$label review requires a terminal. No decisions saved." >&2
  exit 1
fi

# Stage all decisions until the user finishes. Esc cancels the whole review.
while [[ -s $tmp/pending ]]; do
  if ! FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null fzf --multi --layout=reverse \
    --prompt="$label > " --expect=enter,ctrl-l,ctrl-d,ctrl-f \
    --header=$'Tab: mark multiple (otherwise use cursor)   Esc: cancel\nEnter: always install   Ctrl-L: local only   Ctrl-D: decide later\nCtrl-F: finish and leave remaining choices unchanged' \
    < "$tmp/pending" > "$tmp/choice"; then
    echo "$label review cancelled. Nothing saved." >&2
    exit 1
  fi
  key=$(head -n1 "$tmp/choice")
  [[ $key != ctrl-f ]] || break
  tail -n +2 "$tmp/choice" | sort -u > "$tmp/selected"
  [[ -s $tmp/selected ]] || continue
  # Existing shared choices can also be moved to local or deferred.
  sort -u -o "$tmp/selected" "$tmp/selected"
  sort -u -o "$tmp/always" "$tmp/always"
  comm -23 "$tmp/always" "$tmp/selected" > "$tmp/keep"
  mv "$tmp/keep" "$tmp/always"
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
