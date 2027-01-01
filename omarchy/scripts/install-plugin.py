"""Install a locked plugin through Omarchy without exposing an unverified checkout."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess as sp
import sys
from tempfile import TemporaryDirectory

from audits import source
from pins import CONFIG, git, inventory, locks, require


def install(url, preview):
    sha = locks('plugins').get(url)
    require(sha, 'No approval for this exact URL. Review it with dotfiles audit URL first.')
    require(url not in inventory('plugins'), 'Already installed. Use dotfiles update audits --no-themes.')
    print(f'Approved plugin: {url} at {sha}', flush=True)
    if not preview:
        CONFIG.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix='.plugin-', dir=None if preview else CONFIG) as directory:
        tmp = Path(directory)
        repo, _ = source(tmp, url, sha)
        name = json.loads(git(repo, 'show', sha + ':manifest.json')).get('id')
        require(isinstance(name, str) and re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9._-]*', name)
                and '..' not in name, 'Invalid plugin ID')
        dest = CONFIG / 'plugins' / name
        require(not os.path.lexists(dest), f'Refusing to overwrite {dest}')
        catalog = json.loads(sp.check_output(['omarchy-plugin-catalog']))
        require(all(item['id'] != name for item in catalog), f'Plugin ID already in use: {name}')

        # Run the real installer in a temporary home. Defer desktop discovery.
        home = tmp / 'home'
        home.mkdir()
        tools = tmp / 'bin'
        tools.mkdir()
        (tools / 'omarchy-shell').symlink_to('/usr/bin/true')
        env = dict(os.environ, HOME=str(home), XDG_CONFIG_HOME=str(home / '.config'),
                   GIT_ALLOW_PROTOCOL='file', PATH=f'{tools}:{os.environ["PATH"]}')
        sp.run(['omarchy', 'plugin', 'add', str(repo), '--yes'], check=True,
               env=env, stdout=sp.DEVNULL)
        staged = home / '.config/omarchy/plugins' / name
        require(git(staged, 'rev-parse', 'HEAD') == sha, 'Installed commit does not match approval')
        git(staged, 'checkout', '--quiet', '--detach', sha)
        git(staged, 'remote', 'set-url', 'origin', url)
        require(not git(staged, 'status', '--porcelain', '--ignored'), 'Unexpected staged edits')
        sp.run(['omarchy-plugin-validate', staged], check=True)
        require(locks('plugins').get(url) == sha, 'Approval changed during installation')
        if preview:
            print(f'Verified {name}. Would install into {dest}')
            return
        dest.parent.mkdir(parents=True, exist_ok=True)
        require(not os.path.lexists(dest), f'Refusing to overwrite {dest}')
        staged.rename(dest)
    print(f'Installed {name} at {sha}')
    if sp.call(['omarchy-shell', 'shell', 'rescanPlugins']):
        print('Installed, but desktop discovery failed. Restart Omarchy Shell.', file=sys.stderr)
    print(f'To enable: omarchy plugin enable {name}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(allow_abbrev=False, prog='dotfiles install plugin')
    parser.add_argument('url')
    parser.add_argument('--dry-run', action='store_true')
    args = parser.parse_args()
    try:
        install(args.url, args.dry_run)
    except (ValueError, OSError, sp.CalledProcessError) as exc:
        sys.exit(f'Plugin install: {exc}')
