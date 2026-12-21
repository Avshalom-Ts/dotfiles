#!/usr/bin/env bash
set -euo pipefail

if (( EUID == 0 )); then
  echo "Run this as your normal user, without sudo." >&2
  exit 1
fi

packages=(zsh git fzf stow)
if ! pacman -Q "${packages[@]}" >/dev/null 2>&1; then
  sudo pacman -S --needed "${packages[@]}"
fi

# Clone directly so the Oh My Zsh installer never replaces a Stow link.
clone_if_missing() {
  local repo=$1 dest=$2 entry=$3
  if [[ -f "$dest/$entry" ]]; then
    echo "Already installed: $repo"
  elif [[ -e "$dest" || -L "$dest" ]]; then
    echo "Expected $dest/$entry. Check the existing directory before retrying." >&2
    exit 1
  else
    git clone --depth=1 "https://github.com/$repo.git" "$dest"
  fi
}

omz="$HOME/.oh-my-zsh"
custom="${ZSH_CUSTOM:-$omz/custom}"
clone_if_missing ohmyzsh/ohmyzsh "$omz" oh-my-zsh.sh
clone_if_missing romkatv/powerlevel10k "$HOME/powerlevel10k" powerlevel10k.zsh-theme
mkdir -p "$custom/plugins" "$custom/themes"
theme="$custom/themes/powerlevel10k"
if [[ ! -e "$theme" && ! -L "$theme" ]]; then
  ln -s "$HOME/powerlevel10k" "$theme"
fi

for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
  clone_if_missing "zsh-users/$plugin" "$custom/plugins/$plugin" "$plugin.zsh"
done

login_shell=$(getent passwd "$(id -un)" | cut -d: -f7)
if [[ ! "$login_shell" -ef /usr/bin/zsh ]]; then
  chsh -s /usr/bin/zsh
  echo "Log out and back in to apply the new login shell."
fi

dotfiles=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
if [[ ! "$HOME/.zshrc" -ef "$dotfiles/zsh/.zshrc" ||
      ! "$HOME/.p10k.zsh" -ef "$dotfiles/zsh/.p10k.zsh" ]]; then
  echo "Back up any conflicting files, then link the Zsh configuration with"
  printf '  stow -d %q -t %q zsh\n' "$dotfiles" "$HOME"
fi
echo "Zsh setup complete. Open a new terminal to load your configuration."
