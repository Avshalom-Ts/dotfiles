# Dotfiles

Run GNU Stow from the root of this repository. Each package mirrors paths under your home directory.

- `shared/` contains only the wallpapers package (`walls`). Kali and Omarchy each have independent copies of Zsh and Kitty.
- `kali/` contains the remaining original packages, including the alternative `kali-zsh`.
- `omarchy/` is for personal Omarchy customizations.
- `kali/scripts/` and `omarchy/scripts/` contain standalone setup scripts. Stow individual packages and skip the scripts directories.

Preview the packages you want, then omit `-n` to apply them.

```sh
cd ~/dotfiles
stow -nv -d omarchy -t ~ zsh kitty
stow -v -d omarchy -t ~ zsh kitty
```

To preview a Kali package, run `stow -nv -d kali -t ~ nvim`.
To unlink Kitty, run `stow -D -d omarchy -t ~ kitty`.
On Kali, use `-d kali` instead. Choose only one Zsh package because `kali/zsh`, `kali/kali-zsh` and `omarchy/zsh` all provide `~/.zshrc`.

If upgrading an existing checkout, unstow linked packages from the old layout before pulling the reorganization. Then stow them from their new directories.

### Files structure

```text
~/dotfiles/
├── kali/
│   ├── scripts/
│   │   ├── install-fonts.sh
│   │   ├── install-neovim.sh
│   │   ├── install-packages.sh
│   │   ├── install-rofi.sh
│   │   ├── install-zsh.sh
│   │   └── rename-files.ps1
│   ├── kitty/
│   ├── zsh/
│   ├── git/
│   ├── hyprland/
│   └── ...
├── omarchy/
│   ├── kitty/
│   ├── zsh/
│   ├── scripts/
│   │   └── install-zsh.sh
│   └── README.md
├── shared/
│   ├── walls/
│   └── README.md
├── .gitignore
└── README.md
```

### To see all currently linked dotfiles, run:

```sh
find ~ -type l -lname '*dotfiles*' 2>/dev/null
```


### Show symlinks and their destinations

```sh
find ~ -type l -lname '*dotfiles*' -printf '%p → %l\n' 2>/dev/null
```

### Show only Omarchy packages

```sh
find ~ -type l -lname '*dotfiles/omarchy/*' -printf '%p → %l\n' 2>/dev/null
```

### Check what Stow would change

```sh
cd ~/dotfiles/omarchy
stow -nvv -t ~ kitty shell zsh
```

### List all available package files
```sh
cd ~/dotfiles/omarchy
find kitty shell zsh -type f
```
