# Omarchy dotfiles

This directory stores my Omarchy desktop, Kitty and Zsh settings. GNU Stow
links the configuration files into my home directory. Manifests record what
to install on another machine, and lockfiles record which theme and plugin
commits I reviewed.

See the [dotfiles CLI guide](dotfile-cli-usage.md) for every command, picker
shortcut, approval workflow and recovery procedure.

## Repository layout

```text
omarchy/
├── bin/                    # dotfiles command
├── kitty/                  # Terminal settings
├── shell/                  # Omarchy Shell layout and preferences
├── zsh/                    # Interactive shell and Powerlevel10k prompt
├── manifests/              # Package lists, Git origins, pins and active theme
├── patches/plugins/        # Shared plugin fixes
├── scripts/                # Setup, selection, audit and restore logic
├── dotfile-cli-usage.md    # Command reference
└── README.md
```

Only the first four directories are Stow packages. Keep the checkout in
place after linking. Changes to a linked file also change its copy in Git.

| Package | Live path | What it controls |
| --- | --- | --- |
| `bin` | `~/.local/bin/dotfiles` | Command launcher |
| `shell` | `~/.config/omarchy/shell.json` | Bar layout, widgets, dock, idle timers and plugin settings |
| `shell` | `~/.config/omarchy/shell.toml` | Shell font size |
| `kitty` | `~/.config/kitty/kitty.conf` | Kitty terminal preferences |
| `zsh` | `~/.zshrc` | Interactive shell, aliases and plugins |
| `zsh` | `~/.p10k.zsh` | Powerlevel10k prompt |

## First setup

Run as your normal user in an Omarchy desktop session. The clone command
requires GitHub SSH access. Skip it if you already have the repository.

```bash
git clone git@github.com:Avshalom-Ts/dotfiles.git ~/dotfiles
cd ~/dotfiles/omarchy
./scripts/restore.sh --dry-run
```

Review the plan and the files in `manifests/`. If approval is missing,
follow the [review instructions](dotfile-cli-usage.md#review-and-pin-omarchy-extras).
When ready, apply the checkout and verify the links.

```bash
./scripts/restore.sh
~/.local/bin/dotfiles status
```

## Everyday use

After setup, run the CLI from any directory. On a new machine, restore
before taking a snapshot to avoid saving factory defaults.

```bash
dotfiles help
dotfiles status
dotfiles snapshot --dry-run
```

**Running `dotfiles snapshot` saves changes, commits and pushes the current
branch to origin.** Review the files for secrets and check the destination
first. Machine-specific package choices and private patches belong in
`~/.local/state/omarchy/dotfiles/` and stay outside the repository.
