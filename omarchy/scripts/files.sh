# Shared by restore.sh and snapshot.sh. Strip the package prefix for the home path.
configs=(
  kitty/.config/kitty/kitty.conf
  shell/.config/omarchy/shell.json
  shell/.config/omarchy/shell.toml
  zsh/.zshrc
  zsh/.p10k.zsh
)
files=("${configs[@]}" bin/.local/bin/dotfiles)
