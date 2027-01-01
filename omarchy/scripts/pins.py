#!/usr/bin/env python3
"""Manage reviewed Git revisions for Omarchy extras."""
import argparse
import filecmp
import json
import os
from pathlib import Path
import re
import subprocess as sp
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
CONFIG = Path.home() / '.config/omarchy'
STATE = Path.home() / '.local/state/omarchy/dotfiles'
KINDS = ('themes', 'plugins')
os.chdir(ROOT)
os.environ['GIT_NO_REPLACE_OBJECTS'] = '1'


def require(ok, message):
    if not ok:
        raise ValueError(message)


def git(repo, *args):
    return sp.check_output(['git', '-C', repo, *args], text=True).strip()


def lines(path):
    return [s for s in path.read_text().splitlines() if s and not s.startswith('#')]


def validate(url, sha):
    require(re.fullmatch(r'(https://[^/@]+/|git@[^:]+:|ssh://git@[^/]+/)[^\s?#@]+', url)
            and re.fullmatch('[0-9a-f]{40}', sha), f'Invalid URL or full commit: {url} {sha}')
    sp.run(['omarchy-git-url-check', url], check=True)


def lockfile(kind):
    return Path(f'manifests/{kind}.lock')


def locks(kind):
    pins = {}
    for line in lines(lockfile(kind)):
        url, sha = line.split()
        validate(url, sha)
        require(url not in pins, f'Duplicate pin: {url}')
        pins[url] = sha
    return pins


def inventory(kind):
    found = {}
    for path in (CONFIG / kind).glob('*'):
        if path.name.startswith('.') or not (path / '.git').exists():
            continue
        url = git(path, 'config', '--get', 'remote.origin.url')
        require(url not in found, f'Duplicate checkout: {url}')
        found[url] = path
    return found


def prepare(repo, kind, url, sha):
    git(repo, 'checkout', '--quiet', '--detach', sha)
    require(git(repo, 'rev-parse', 'HEAD') == sha, f'Wrong revision: {url}')
    if kind == 'themes':
        name = url.rstrip('/').split(':')[-1].split('/')[-1].removesuffix('.git')
        name = name.removeprefix('omarchy-').removesuffix('-theme').lower()
        require(re.fullmatch('[a-z0-9_][a-z0-9._+-]*', name), 'Unsafe theme name')
        return name
    sp.run(['omarchy-plugin-validate', repo], check=True)
    name = json.loads((repo / 'manifest.json').read_text())['id']
    require(re.fullmatch('[A-Za-z0-9][A-Za-z0-9._-]*', name), 'Unsafe plugin ID')
    for base in (ROOT, STATE):
        patch = base / 'patches/plugins' / (name + '.patch')
        if patch.exists():
            require(patch.read_text().splitlines()[0] == 'Origin: ' + url, f'Wrong origin: {patch}')
            git(repo, 'apply', '--index', patch)
    git(repo, 'reset', '--quiet', 'HEAD')
    sp.run(['omarchy-plugin-validate', repo], check=True)
    return name


def verify(path, expected):
    require(not path.is_symlink(), f'Symlink checkout: {path}')
    require(git(path, 'diff', '--cached', '--name-only') == '', f'Staged edits: {path}')
    def compare(left, right):
        names = {p.name for p in left.iterdir()} - {'.git'}
        extras = {p.name for p in right.iterdir()} - names - {'.git'}
        # Python generates bytecode on first use.
        if '__pycache__' in extras:
            cache = right / '__pycache__'
            if cache.is_dir() and not cache.is_symlink() and all(
                    f.is_file() and not f.is_symlink() and f.suffix == '.pyc'
                    for f in cache.iterdir()):
                extras.remove('__pycache__')
        require(not extras, f'Unexpected files in {right}: {extras}')
        for name in names:
            a, b = left / name, right / name
            require(a.is_symlink() == b.is_symlink(), f'Unexpected link: {b}')
            if a.is_symlink():
                require(os.readlink(a) == os.readlink(b), f'Changed link: {b}')
            elif a.is_dir():
                require(b.is_dir(), f'Missing directory: {b}')
                compare(a, b)
            else:
                require(b.is_file() and filecmp.cmp(a, b, shallow=False)
                        and not ((a.stat().st_mode ^ b.stat().st_mode) & 0o111),
                        f'Unexpected local edits or missing patches: {b}')
    compare(expected, path)


def print_pins(rows):
    terminal = sys.stdout.isatty()
    color = terminal and not os.getenv('NO_COLOR')

    def paint(value, code):
        return f'\033[{code}m{value}\033[0m' if color else value

    header = ('Kind', 'Name' if terminal else 'Repository', 'Installed', 'Approved')
    table = []
    for kind, url, current, sha in rows:
        if terminal:
            url = url.rstrip('/').split('/')[-1].removesuffix('.git')
            current = current[:12]
            sha = sha[:12] if sha else None
        table.append((kind, url, current, sha or 'NONE'))

    widths = [max(map(len, column)) for column in zip(header, *table)]
    print('  '.join(title.ljust(w) for title, w in zip(header, widths)).rstrip())
    print('  '.join('-' * w for w in widths))
    for kind, name, current, approved in table:
        print(kind.ljust(widths[0]), paint(name.ljust(widths[1]), 33),
              current.ljust(widths[2]), paint(approved, 31 if approved == 'NONE' else 32),
              sep='  ')


def process(mode):
    rows = []
    tasks = []
    missing = []
    for kind in KINDS:
        pins, installed = locks(kind), inventory(kind)
        urls = lines(Path(f'manifests/{kind}.txt'))
        if mode in ('list', 'check'):
            urls = sorted(set(urls) | set(installed))
        for url in urls:
            path = installed.get(url)
            current = git(path, 'rev-parse', 'HEAD') if path else 'absent'
            sha = pins.get(url)
            if mode == 'list':
                rows.append((kind, url, current, sha))
                continue
            print(f'{kind} {url}\n  installed {current}  approved {sha or "NONE"}', flush=True)
            if mode == 'check':
                validate(url, '0'*40)
                latest = git(ROOT, 'ls-remote', '--exit-code', '--', url, 'HEAD').split()[0]
                print('  upstream', latest, 'review needed' if latest != sha else 'approved')
                continue
            if not sha:
                missing.append(url)
                continue
            require(not path or current == sha, f'Commit mismatch: {url}. Review before restore.')
            tasks.append((kind, url, sha, path))
    require(not missing, 'Missing approval for ' + ', '.join(missing) + '. Run dotfiles pins.')
    if mode == 'list':
        print_pins(rows)
    if mode in ('list', 'check', 'manifest'):
        return
    target = Path('manifests/theme.txt').read_text().strip()
    active = CONFIG / 'themes' / target
    require(not os.path.lexists(active) or any(t[3] == active for t in tasks),
            f'Unmanaged active theme: {active}')
    for kind, url, sha, path in tasks:
        if not path and mode == 'preview':
            print('  Would fetch and verify', sha)
            continue
        parent = CONFIG / kind
        with TemporaryDirectory(prefix='.pin-', dir=CONFIG if not path else None) as tmp:
            repo = Path(tmp) / 'checkout'
            git(ROOT, 'clone', '--quiet', '--no-checkout', '--no-hardlinks', '--', path or url, repo)
            if sp.call(['git', '-C', repo, 'cat-file', '-e', sha], stderr=sp.DEVNULL):
                git(repo, 'fetch', '--quiet', 'origin', sha)
            name = prepare(repo, kind, url, sha)
            if kind == 'themes' and path and path.name != name:
                raise ValueError(f'Nonstandard theme directory {path}. Expected {name}.')
            if path:
                require(kind != 'plugins' or path.name == name, f'Wrong plugin directory: {path}')
                verify(path, repo)
                continue
            dest = parent / name
            require(not os.path.lexists(dest), f'Refusing to overwrite {dest}')
            if kind == 'plugins':
                for manifest in parent.glob('*/manifest.json'):
                    require(json.loads(manifest.read_text()).get('id') != name, f'Duplicate plugin: {name}')
            repo.rename(dest)
            if kind == 'plugins':
                sp.run(['omarchy-shell', 'shell', 'rescanPlugins'], check=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('mode', choices=['list', 'check', 'review', 'approve', 'preview', 'restore', 'manifest'])
    parser.add_argument('args', nargs='*')
    opts = parser.parse_args()
    if opts.mode == 'review':
        require(len(opts.args) == 2 and opts.args[0] in KINDS,
                'Usage: dotfiles review themes|plugins URL')
        kind, url = opts.args
        old = locks(kind).get(url)
        validate(url, '0'*40)
        with TemporaryDirectory() as tmp:
            repo = Path(tmp) / 'review'
            git(ROOT, 'clone', '--quiet', '--no-checkout', '--', url, repo)
            sha = git(repo, 'rev-parse', 'HEAD')
            print(f'Candidate {url} {sha}', flush=True)
            args = ['diff', old, sha]
            if not old:
                empty = sp.check_output(['git', '-C', repo, 'mktree'], input='', text=True).strip()
                args = ['diff', empty, sha]
            sp.run(['git', '-C', repo, *args, '--no-ext-diff', '--no-textconv', '--'], check=True)
            print(f'Candidate {url} {sha}')
        return
    if opts.mode != 'approve':
        require(not opts.args, 'Unexpected arguments')
        return process(opts.mode)
    require(len(opts.args) == 3, 'Usage: dotfiles approve themes|plugins URL FULL_COMMIT')
    kind, url, sha = opts.args
    require(kind in KINDS, 'Expected themes or plugins')
    validate(url, sha)
    pins = locks(kind)
    pins[url] = sha
    dest = lockfile(kind)
    with TemporaryDirectory(dir=dest.parent) as tmp:
        new = Path(tmp) / 'lock'
        new.write_text(''.join(f'{u} {pins[u]}\n' for u in sorted(pins)))
        new.replace(dest)
    print('Approved for restore:', url, sha)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, sp.CalledProcessError) as err:
        sys.exit(f'Pins: {err}')
