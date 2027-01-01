# Dotfiles CLI usage

[Omarchy setup and directory layout](README.md)

After restore, run `dotfiles` from any directory. Before restore, use
`./bin/.local/bin/dotfiles` from `~/dotfiles/omarchy` in place of `dotfiles`.
To link only the launcher, run
`stow --no-folding -d ~/dotfiles/omarchy -t "$HOME" bin`.
Examples that mention relative paths assume `~/dotfiles/omarchy`.

## Command reference

Brackets mark optional arguments. Replace `KIND` with `themes` or `plugins`,
`URL` with the exact Git origin and `SHA` with a full 40-character commit hash.

| Command | Purpose |
| --- | --- |
| `dotfiles help` | Print usage. Also accepts `dotfiles`, `dotfiles -h` and `dotfiles --help`. |
| `dotfiles status` | Show Git changes, six Stow links, saved selections and pending reviews. |
| `dotfiles packages [--all]` | [Choose apps](#choose-apps-for-future-installations) for restore. |
| `dotfiles themes [--all]` | [Choose theme origins](#choose-themes-for-restore) for restore. |
| `dotfiles plugins [--all]` | [Choose plugin origins](#choose-plugins-and-preserve-fixes) for restore. |
| `dotfiles install plugin URL [--dry-run]` | Verify and install the exact approved plugin commit through Omarchy. |
| `dotfiles patches [--dry-run]` | Check or apply saved fixes to selected installed plugins. |
| `dotfiles pins` | Compare installed and approved commits locally. |
| `dotfiles check-updates` | Query upstream HEADs without installing or running Codex. |
| `dotfiles review KIND URL` | Print the Git diff and candidate hash for manual review. |
| `dotfiles approve KIND URL SHA` | Record an exact pin manually without running Codex. |
| `dotfiles approve` or `dotfiles audit` | [Pick installed revisions](#review-and-pin-omarchy-extras) for manual approval or Codex review. |
| `dotfiles approve plugins` | Show installed Git plugins only. |
| `dotfiles approve themes` | Show installed Git themes only. |
| `dotfiles audit URL` | Review the remote default branch and optionally approve its commit. |
| `dotfiles audit --updates` | Review upstream changes for approved, installed extras. |
| `dotfiles update audits` | Apply approved revisions to installed extras. |
| `dotfiles restore [--dry-run]` | [Preview or apply the checkout](#restore-kitty-omarchy-shell-and-zsh). |
| `dotfiles snapshot [--dry-run]` | [Preview or save, commit and push](#snapshot-and-push). |

## Common workflows

**Set up a new machine.** Check the saved pins, preview restore, then apply
the checkout. Restore uses the local checkout and leaves Git syncing to you.

```bash
dotfiles pins
dotfiles restore --dry-run
dotfiles restore
dotfiles status
```

**Save an installed plugin for another machine.** Select its origin with
Enter in the first picker. In the second picker, review the installed commit
and confirm only if you trust it. Preview the snapshot before publishing.

```bash
dotfiles plugins --all
dotfiles approve plugins
dotfiles snapshot --dry-run
```

**Review a repository before installing it.** A URL audit records only
your approval. It does not install the checkout or select it for restore.

```bash
url=https://github.com/omacom/omarchy-osaka-jade-theme
dotfiles audit "$url"
```

**Install an approved plugin.** Use the exact origin in `manifests/plugins.lock`.
The preview downloads the pinned revision and runs `omarchy plugin add` in
a temporary home. The full command verifies the checkout before moving
it into place and rescanning plugins. Neither command requests activation,
applies patches or changes your restore selections.

```bash
url=https://github.com/bjarneo/omarchy-workspace-layout.git
dotfiles install plugin "$url" --dry-run
dotfiles install plugin "$url"
```

Use `omarchy plugin enable ID` when ready to run the plugin and
`dotfiles plugins` to select it for restore. For installed plugins use
`dotfiles update audits --no-themes`.

**Update themes only.** Check available commits, approve the changes you
want, then install the approved revisions. Use `--no-themes` for plugins
only. Omit both filters to include both kinds.

```bash
dotfiles check-updates
dotfiles audit --updates --no-plugins
dotfiles update audits --no-plugins
dotfiles pins
```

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
Tab and press Ctrl-L. Only GIMP goes into the shared list. Decisions save when the list
is exhausted or you press Ctrl-F. Snapshot then continues to commit and push.

- `dotfiles status` and `dotfiles snapshot --dry-run` show pending names without prompting.
- `dotfiles packages` makes decisions without committing or pushing.
- `dotfiles packages --all` also offers local-only apps that are absent from the shared list.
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
Review the build files when prompted. Other unavailable packages are reported for manual review.
Removing software locally does not change the shared list.

## Review and pin Omarchy extras

Use `dotfiles` or run `./bin/.local/bin/dotfiles` from the Omarchy directory
before Stow. The picker needs fzf. Automated review requires a signed-in
Codex CLI. It sends tracked Git diffs to Codex and uses your account quota.
Only audit repositories you have permission to share.

Append `--no-plugins` for themes only or `--no-themes` for plugins only to
the picker, batch audit or update. For example, run
`dotfiles audit --updates --no-themes` then `dotfiles update audits --no-themes`.

Run `dotfiles approve` for both kinds, `dotfiles approve plugins` for plugins
only or `dotfiles approve themes` for themes only. Highlight one row or
mark several with **Tab**. Choose how to review the selection.

| Key | Action |
| --- | --- |
| **Ctrl-Y** | Approve commits you reviewed yourself. No Codex request is sent. |
| **Enter** | Ask Codex to review each selected commit before confirmation. |
| **Esc** | Close the picker without saving. |

Both paths show the origin and full installed commit for each new approval.
Type `y` to save that pin or press Enter to skip it. Local edits are excluded.
Manual approval can replace a newer pin with an older installed commit.
Check the previous approval before confirming.


A URL audit uses upstream HEAD and treats a root `manifest.json` as a plugin.
The filters apply to the picker and batch operations only. Each report
has a separate yes/no prompt. Only an explicit yes in a terminal saves a pin.
Earlier approvals survive cancellation of a later review. The first audit
covers the tracked text diff from an empty tree. Later audits compare to the
approved commit. Codex runs without checkout, with read-only sandboxing and
shell and app tools disabled. Treat the report as advice. Review binaries,
submodules, external downloads and patches separately. Large diffs are reviewed in parts of up to
300,000 bytes at the same commit. Each part uses one Codex request and
multi-part reviews use an extra request to combine findings. Above eight
parts the CLI asks before using that quota. A failed request stops the
review before approval. You can still review the raw diff yourself.

Use `dotfiles review themes URL` for a raw diff and
`dotfiles approve themes URL FULL_COMMIT` to pin manually. Substitute
`plugins` as needed. Manual approval writes the supplied hash without checking whether it
exists upstream. Copy the candidate hash from the reviewed diff.

```bash
url=https://github.com/omacom/omarchy-osaka-jade-theme
dotfiles review themes "$url"
# After inspecting the diff, replace FULL_COMMIT with the printed hash.
dotfiles approve themes "$url" FULL_COMMIT
```

Protect the dotfiles checkout including locks and patches.

Updates run Omarchy's theme or plugin updater against a temporary local
Git source pinned to the approved revision. They require a fast-forward,
check local edits against saved patches and retain each replaced checkout
under `~/.config/omarchy/.audit-backup-*/`. Each item is independent.
Plugins reload after replacement. Reapply an active theme to see changes.
The update command skips absent items and never approves new commits.
Approval and restore selection are separate.

Only URLs in the .txt lists are restored. Select plugins with `dotfiles plugins`
and themes with `dotfiles themes`. Approvals are separate and lockfiles
are published by snapshot, including pins for unselected repositories.

Restore rejects changed commits, extra files and edits outside saved
patches. Git metadata and generated Python bytecode caches are excluded.
Review local patches again after upstream changes. Omarchy’s
own update commands bypass these locks. Zsh dependencies, system packages
and unselected local extras are outside this check.

## Choose themes for restore

Installing or approving a theme does not select it for restore. Run
`dotfiles themes` to review new Git themes or `dotfiles themes --all` to
revisit shared and local choices. Snapshot uses the same picker.

- **Enter** adds a URL to `manifests/themes.txt`. Approve its installed
  commit separately with `dotfiles approve themes` before publishing.
- **Ctrl-L** keeps a theme on this machine and remembers the choice in
  `~/.local/state/omarchy/dotfiles/themes-local.txt`.
- **Ctrl-D** removes the selection and asks again next time.
- **Ctrl-F** keeps the remaining choices. **Esc** cancels this review.

Previously saved themes without pins appear again for a decision.
Local-only and deferred choices leave the installed theme untouched.
The active built-in or shared theme becomes the restore default. For a
local theme, snapshot keeps the previous portable default or falls back
to Ethereal. Use standard Omarchy directory names for shared Git themes.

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

Review the repository URLs, approved commits and patches first. Preview the plan without installing packages,
moving files or applying a theme.

```bash
cat manifests/{theme,themes,plugins,packages,aur}.txt
cat manifests/{themes,plugins}.lock
dotfiles restore --dry-run
```

Run `dotfiles restore` to apply the checkout. It does the following.

1. Installs missing Kitty, jq and Stow packages. Runs `install-zsh.sh` for
   Zsh, Git, fzf, Oh My Zsh, Powerlevel10k, autosuggestions and syntax
   highlighting. Package installation and changing the login shell may prompt
   for your password. Log out and back in if your login shell changed.
2. Stages missing Git extras at approved detached commits, applies saved
   patches, validates plugins and refuses occupied destinations.
3. Moves conflicting files into the printed backup directory under
   `~/.local/state/omarchy/dotfiles-backup.XXXXXXXX/`, preserving paths
   relative to home. Correct links are left in place.
4. Runs GNU Stow for `bin kitty shell zsh`, verifies the six links listed in
   `scripts/files.sh` and applies the selected Omarchy theme.

Preview checks installed revisions and skips installing missing repositories
and running Stow. A missing approval stops restore. If the approved commit
is ahead of the installed one, run `dotfiles update audits` first. Check the results after restore.

```bash
ls -l ~/.local/bin/dotfiles ~/.zshrc ~/.p10k.zsh ~/.config/kitty/kitty.conf ~/.config/omarchy/shell.{json,toml}
omarchy theme current
omarchy plugin list
```

## Snapshot and push

The live files in the [package table](README.md#repository-layout) take precedence over saved copies.
Changes to linked files may already be visible in Git. Snapshot also captures
regular files if an application replaced a link. It removes `lat` and `lon`
from shell JSON, which also affects the live file when linked.

| Manifest | Source |
| --- | --- |
| `theme.txt` | Portable restore theme |
| `themes.txt` | Saved theme Git origins |
| `themes.lock`, `plugins.lock` | Explicitly approved URLs and full commit hashes |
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
git diff HEAD -- bin kitty shell zsh manifests patches scripts README.md dotfile-cli-usage.md
dotfiles snapshot --dry-run
```

Run `dotfiles snapshot` to save and publish. It commits the five config
files, the CLI, manifests, plugin patches, both Markdown guides and setup scripts.
Unrelated staged files stay staged. Git pushes the current branch to the
same branch on `origin`, including any earlier unpushed commits. Configure
Git author details and GitHub write access before the first push.

A dry run skips the final pin check. A real snapshot saves selections, then
checks pins before capturing files or publishing.
Check `dotfiles pins` and review the affected entries before retrying.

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
