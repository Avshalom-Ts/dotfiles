# Omarchy dotfiles

## Quick start

On a fresh Omarchy installation, clone the repository and run restore as
your normal user inside the desktop session. The SSH URL requires a GitHub
SSH key. If you already have a checkout, use it directly.

```bash
git clone git@github.com:Avshalom-Ts/dotfiles.git ~/dotfiles
cd ~/dotfiles/omarchy
./scripts/restore.sh
```

To save this machine's settings to GitHub, run the following from the checkout.
**Snapshot overwrites saved settings, commits and pushes.** On a new machine
restore first so you don't publish the factory defaults.

```bash
cd ~/dotfiles/omarchy
./scripts/snapshot.sh --dry-run
./scripts/snapshot.sh
```

All examples below assume you are in `~/dotfiles/omarchy`.

## File structure

```text
omarchy/
├── kitty/
│   └── .config/kitty/kitty.conf
├── manifests/
│   ├── packages.txt
│   ├── plugins.txt
│   ├── theme.txt
│   └── themes.txt
├── scripts/
│   ├── files.sh
│   ├── install-zsh.sh
│   ├── packages.sh
│   ├── restore.sh
│   ├── snapshot.sh
│   └── status.sh
├── shell/
│   └── .config/omarchy/
│       ├── shell.json
│       └── shell.toml
├── zsh/
│   ├── .p10k.zsh
│   └── .zshrc
└── README.md
```

GNU Stow links each package's contents into your home directory. Only
`kitty`, `shell` and `zsh` are Stow packages. Keep `scripts/` and `manifests/`
in the checkout.

| Package | Live path | What it controls |
| --- | --- | --- |
| `shell` | `~/.config/omarchy/shell.json` | Bar layout, widgets, dock, idle timers and plugin settings |
| `shell` | `~/.config/omarchy/shell.toml` | Shell font size |
| `kitty` | `~/.config/kitty/kitty.conf` | Kitty terminal preferences |
| `zsh` | `~/.zshrc` | Interactive shell, aliases and plugins |
| `zsh` | `~/.p10k.zsh` | Powerlevel10k prompt |

## Check links and track apps

Run `./scripts/status.sh` to see the five managed Stow paths, package changes
since the local baseline and whether selected apps are installed. This checks
the Omarchy paths in `scripts/files.sh`. It does not scan Kali or shared links.

Pacman records explicitly installed packages, including apps installed via
yay. Restore creates a baseline on first use. To start on an existing machine
or accept the changes you've reviewed, run `./scripts/packages.sh baseline`.
The list stays in `~/.local/state/omarchy/dotfiles/explicit.txt` on this PC.
Run this command **before** installing apps if you have no baseline yet.

For example, install GIMP normally and choose whether to include it on future
machines.

```bash
sudo pacman -S --needed gimp
./scripts/status.sh
./scripts/packages.sh track gimp
./scripts/snapshot.sh --dry-run
./scripts/snapshot.sh
./scripts/packages.sh baseline
```

- `track` accepts one or more installed package names. Snapshot publishes the
  selected names in `manifests/packages.txt`, one per line. The baseline stays
  local to avoid copying hardware drivers and the base OS between machines.
- `./scripts/packages.sh untrack gimp` removes GIMP from future restores.
  It leaves the installed app alone. Snapshot again to publish the change.
- `./scripts/restore.sh` offers to install missing selections from configured
  pacman repositories. Review the transaction before accepting. Missing AUR
  or other unavailable packages are reported for manual review.
- `pacman -Qqe` lists all explicit packages. The baseline comparison shows
  changes in membership, so an install followed by removal may disappear.
  For transaction history, see `/var/log/pacman.log`. Flatpak, pip and npm
  have separate inventories.

## Restore Kitty, Omarchy Shell and Zsh

Review repository URLs first. Plugin installation uses `--yes` and accepts
the trust prompt automatically. Preview the plan without installing packages,
moving files or applying a theme.

```bash
cat manifests/{theme,themes,plugins}.txt
./scripts/restore.sh --dry-run
```

Run `./scripts/restore.sh` to apply the checkout. It does the following.

1. Installs missing Kitty, jq and Stow packages. Runs `install-zsh.sh` for
   Zsh, Git, fzf, Oh My Zsh, Powerlevel10k, autosuggestions and syntax
   highlighting. Package installation and changing the login shell may prompt
   for your password. Log out and back in if your login shell changed.
2. Checks selected pacman packages and installs missing themes and plugins by Git origin URL. A different
   repository occupying a theme's target directory stops the restore.
3. Moves conflicting files into the printed backup directory under
   `~/.local/state/omarchy/dotfiles-backup.XXXXXXXX/`, preserving paths
   relative to home. Correct links are left in place.
4. Runs GNU Stow for `kitty shell zsh`, verifies the five links listed in
   `scripts/files.sh` and applies the selected Omarchy theme.

The preview skips downloads and Stow itself. Check the results after restore.

```bash
ls -l ~/.zshrc ~/.p10k.zsh ~/.config/kitty/kitty.conf ~/.config/omarchy/shell.{json,toml}
omarchy theme current
omarchy plugin list
```

## Snapshot and push

The live files in the package table above take precedence over saved copies.
Changes to linked files may already be visible in Git. Snapshot also captures
regular files if an application replaced a link. It removes `lat` and `lon`
from shell JSON, which also affects the live file when linked.

| Manifest | Source |
| --- | --- |
| `theme.txt` | Active identifier from `~/.local/state/omarchy/current/theme.name` |
| `themes.txt` | Git origins in `~/.config/omarchy/themes/` |
| `plugins.txt` | Git origins in `~/.config/omarchy/plugins/` |

The lists contain one URL per line. Empty lists are valid. Local directories
without Git are skipped. Keep custom source edits separately because the
lists record neither local changes nor revision pins. Plugin activation
depends on shell preferences. Restore leaves extra repositories installed.

Before publishing, review live files for secrets, especially in `~/.zshrc`.
The dry run lists paths and Git status. It does not scan for credentials.
Check the destination, Git identity and existing commits as well.

```bash
git remote -v
git status --short
git diff HEAD -- kitty shell zsh manifests scripts README.md
./scripts/snapshot.sh --dry-run
```

Run `./scripts/snapshot.sh` to save and publish. It commits the five config
files, four manifests, this README and the six scripts listed above.
Unrelated staged files stay staged. Git pushes the current branch to the
same branch on `origin`, including any earlier unpushed commits. Configure
Git author details and GitHub write access before the first push.

No changes means no new commit. If a push fails, the commit stays local.
Check `git status`, resolve authentication or branch divergence, then rerun
snapshot to retry the push. The script never force-pushes.

## Recover previous files

If linking fails, restore attempts to put the moved originals back. Package
installs and theme changes are separate. A failure applying the final theme
leaves verified links in place.

```bash
ls -ld ~/.local/state/omarchy/dotfiles-backup.*
```

To recover one original, substitute the actual backup directory and the
desired package file below. This example checks that the live path still
points to the expected checkout before replacing the link.

```bash
backup="$HOME/.local/state/omarchy/dotfiles-backup.XXXXXXXX"
file=shell/.config/omarchy/shell.json
rel=${file#*/}
live="$HOME/$rel"
if [[ ( -f "$backup/$rel" || -L "$backup/$rel" ) && -L $live && $live -ef $file ]]; then
  cp -aT --remove-destination "$backup/$rel" "$live"
fi
```

To unlink all three packages, use `stow -D --no-folding -t "$HOME" kitty shell zsh`.
This removes links without restoring originals. Check your backups first.
