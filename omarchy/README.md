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

## Use the dotfiles command

Restore links `~/.local/bin/dotfiles` to the checkout. Open a new Zsh session
for Tab completion. Run these commands from any directory.

| Command | Action |
| --- | --- |
| `dotfiles status` | Check all six links and package selections |
| `dotfiles packages` | Review new apps without publishing |
| `dotfiles packages --all` | Include previously local apps in the review |
| `dotfiles snapshot --dry-run` | Preview capture and Git changes |
| `dotfiles snapshot` | Review, save, commit and push |
| `dotfiles restore --dry-run` | Preview restoration |
| `dotfiles restore` | Apply the current checkout |
| `dotfiles help` | Show usage |

To add the CLI alone, run `stow --no-folding -d ~/dotfiles/omarchy -t "$HOME" bin`.
Keep the checkout in place because the command runs its scripts directly.


**Snapshot overwrites saved settings, commits and pushes.** On a new machine
restore first so you don't publish the factory defaults.

```bash
dotfiles snapshot --dry-run
dotfiles snapshot
```

All examples below assume you are in `~/dotfiles/omarchy`.

## File structure

```text
omarchy/
├── bin/
│   └── .local/bin/dotfiles
├── kitty/
│   └── .config/kitty/kitty.conf
├── manifests/
│   ├── packages.txt
│   ├── aur.txt
│   ├── plugins.txt
│   ├── theme.txt
│   └── themes.txt
├── scripts/
│   ├── files.sh
│   ├── install-zsh.sh
│   ├── plugins.sh
│   ├── review.sh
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
`bin`, `kitty`, `shell` and `zsh` are Stow packages. Keep `scripts/` and `manifests/`
in the checkout.

| Package | Live path | What it controls |
| --- | --- | --- |
| `bin` | `~/.local/bin/dotfiles` | Command launcher |
| `shell` | `~/.config/omarchy/shell.json` | Bar layout, widgets, dock, idle timers and plugin settings |
| `shell` | `~/.config/omarchy/shell.toml` | Shell font size |
| `kitty` | `~/.config/kitty/kitty.conf` | Kitty terminal preferences |
| `zsh` | `~/.zshrc` | Interactive shell, aliases and plugins |
| `zsh` | `~/.p10k.zsh` | Powerlevel10k prompt |

## Check Stow links

Run `./scripts/status.sh` to check the six Omarchy paths in `scripts/files.sh`.

## Choose apps for future installations

Install software normally. Snapshot checks explicitly installed pacman packages
(including packages installed via yay) and opens fzf when there are new names.
Dependencies, Flatpaks and language package managers have separate inventories.

Type to filter and use the arrow keys to move. Tab marks multiple packages.
Each decision applies to the marked rows or the highlighted row if none are marked.

| Key | Decision |
| --- | --- |
| Enter | Always install. Save these names in `manifests/packages.txt` for future restores. |
| Ctrl-L | Local only. Remember these names on this PC and stop asking. |
| Ctrl-D | Decide later. Ask again on the next snapshot. |
| Ctrl-F | Finish and keep all remaining choices unchanged. |
| Esc | Cancel this review and stop snapshot before committing or pushing. |

For example, choose GIMP with Enter, then mark Meld and Sublime Text with
Tab and press Ctrl-L. Only GIMP goes into Git. Decisions save when the list
is exhausted or you press Ctrl-F. Snapshot then continues to commit and push.

- `./scripts/status.sh` and `./scripts/snapshot.sh --dry-run` show pending names without prompting.
- `./scripts/packages.sh review` makes decisions without committing or pushing.
- `./scripts/packages.sh review-all` also offers existing and local-only apps.
  Search for one, press Enter and use Ctrl-F to finish.
- To stop restoring an app, remove its line from `manifests/packages.txt`.
  If asked again during snapshot, choose Local only. Nothing is uninstalled.

Initial setup and the first successful restore on each PC record existing
explicit packages in `~/.local/state/omarchy/dotfiles/packages-local.txt`.
This file never enters Git. Run `./scripts/packages.sh init` to initialize
a checkout manually before adding apps. It preserves an existing list.

Restore offers to install missing selections via `sudo pacman -S --needed`.
For selected packages unavailable in configured repositories, restore uses
interactive `yay -S --aur --needed` only for names also in `manifests/aur.txt`.
Review the build files when prompted. The initial allowlist contains only
`hypr-rdp`. Other unavailable packages are reported for manual review.
Removing software locally does not change the shared list.

## Choose plugins and preserve fixes

Snapshot runs a second fzf review for new Git plugin origins. Use
`dotfiles plugins` for just that review or `dotfiles plugins --all` to
revisit all installed origins, including permanent ones. Enter saves an origin
in `manifests/plugins.txt`. Ctrl-L moves it to
`~/.local/state/omarchy/dotfiles/plugins-local.txt`. Ctrl-D clears either
choice and asks again next time. Ctrl-F finishes. Esc cancels the current
review only. Earlier completed reviews stay saved. No choice uninstalls a
plugin. Remove a missing plugin's line manually to stop restoring it.
The selection controls installation. The shared shell layout may still
reference local widgets. Built-in plugins are managed by that layout.

Restore applies reviewed patches for selected plugins. After updating a
plugin, run `dotfiles patches --dry-run` then `dotfiles patches`. Already
applied patches are skipped. A conflict stops the run without resetting
the checkout. Earlier patches may have applied. A preview can only check
installed plugins. The Remote Desktop symlink fix is shared. Its LAN
address exception stays in this machine's local state.

To save a new patch, stage only portable hunks with `git add -p` inside the
plugin checkout and inspect `git diff --cached`. From this Omarchy directory,
substitute the plugin directory name below. Review before replacing a patch.

```bash
id=example.plugin
repo="$HOME/.config/omarchy/plugins/$id"
mkdir -p patches/plugins
{
  printf 'Origin: %s\n' "$(git -C "$repo" config --get remote.origin.url)"
  git -C "$repo" diff --cached --default-prefix
} > "patches/plugins/$id.patch"
```

Snapshot publishes reviewed files in `patches/plugins/`. Never put credentials
or host-specific changes there. For a local patch use the same format under
`~/.local/state/omarchy/dotfiles/patches/plugins/`. Keep its hunks independent
of the shared patch. Plugin edits are never automatically exported.

## Restore Kitty, Omarchy Shell and Zsh

Review repository URLs first. Plugin installation uses `--yes` and accepts
the trust prompt automatically. Preview the plan without installing packages,
moving files or applying a theme.

```bash
cat manifests/{theme,themes,plugins,packages,aur}.txt
./scripts/restore.sh --dry-run
```

Run `./scripts/restore.sh` to apply the checkout. It does the following.

1. Installs missing Kitty, jq and Stow packages. Runs `install-zsh.sh` for
   Zsh, Git, fzf, Oh My Zsh, Powerlevel10k, autosuggestions and syntax
   highlighting. Package installation and changing the login shell may prompt
   for your password. Log out and back in if your login shell changed.
2. Installs missing themes and plugins by Git origin URL. A different
   repository occupying a theme's target directory stops the restore.
3. Moves conflicting files into the printed backup directory under
   `~/.local/state/omarchy/dotfiles-backup.XXXXXXXX/`, preserving paths
   relative to home. Correct links are left in place.
4. Runs GNU Stow for `bin kitty shell zsh`, verifies the six links listed in
   `scripts/files.sh` and applies the selected Omarchy theme.

The preview skips downloads and Stow itself. Check the results after restore.

```bash
ls -l ~/.local/bin/dotfiles ~/.zshrc ~/.p10k.zsh ~/.config/kitty/kitty.conf ~/.config/omarchy/shell.{json,toml}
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
| `plugins.txt` | Selected Git origins from `~/.config/omarchy/plugins/` |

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
git diff HEAD -- bin kitty shell zsh manifests patches scripts README.md
./scripts/snapshot.sh --dry-run
```

Run `./scripts/snapshot.sh` to save and publish. It commits the five config
files, the CLI, manifests, plugin patches, this README and setup scripts.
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

To unlink all four packages, use `stow -D --no-folding -t "$HOME" bin kitty shell zsh`.
This removes links without restoring originals. Check your backups first.
