#!/usr/bin/env python3
"""Preview or deploy selected Stow packages and merge appearance settings."""
from __future__ import annotations
import argparse
import configparser
from datetime import datetime
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import tomllib

if __package__:
    from . import firefox_theme, themes
else:
    import firefox_theme
    import themes

ROOT = Path(__file__).resolve().parents[1]


def merge_ini(existing, fragment):
    """Replace only selected INI entries; preserve unrelated lines and comments."""
    config = configparser.ConfigParser(interpolation=None, strict=False)
    config.optionxform = str
    config.read_string(fragment)
    text = existing
    for section in config.sections():
        for key, value in config[section].items():
            lines = text.splitlines(keepends=True)
            header = '[' + section + ']'
            start = next((i for i, line in enumerate(lines) if line.strip() == header), None)
            if start is None:
                text = text.rstrip() + ('\n\n' if text.strip() else '') + header + '\n' + key + '=' + value + '\n'
                continue
            end = next((i for i in range(start + 1, len(lines)) if lines[i].lstrip().startswith('[')), len(lines))
            matches = [i for i in range(start + 1, end) if re.match(r'^\s*' + re.escape(key) + r'\s*=', lines[i])]
            if matches:
                lines[matches[0]] = key + '=' + value + '\n'
                for index in reversed(matches[1:]):
                    del lines[index]
            else:
                if lines and not lines[end - 1].endswith('\n'):
                    lines[end - 1] += '\n'
                lines.insert(end, key + '=' + value + '\n')
            text = ''.join(lines)
    return text


def codex_theme(text):
    tomllib.loads(text)
    lines = text.splitlines(keepends=True)
    start = next((i for i, line in enumerate(lines) if line.strip() == '[tui]'), None)
    if start is None:
        result = text.rstrip() + ('\n\n' if text.strip() else '') + '[tui]\ntheme = "charcoal-orange"\n'
    else:
        end = next((i for i in range(start + 1, len(lines)) if lines[i].lstrip().startswith('[')), len(lines))
        matches = [i for i in range(start + 1, end) if re.match(r'^\s*theme\s*=', lines[i])]
        if matches:
            lines[matches[0]] = 'theme = "charcoal-orange"\n'
        else:
            if lines and not lines[end - 1].endswith('\n'):
                lines[end - 1] += '\n'
            lines.insert(end, 'theme = "charcoal-orange"\n')
        result = ''.join(lines)
    parsed = tomllib.loads(result)
    assert parsed['tui']['theme'] == 'charcoal-orange'
    return result


def exists(path):
    return path.exists() or path.is_symlink()


def components():
    return sorted([path.name for path in (ROOT / 'stow').iterdir() if path.is_dir()] + ['dunst', 'firefox'])


def deploy(home, selected, apply=False, theme=None, colors=None, theme_only=False, *, enable_firefox=False):
    home = home.expanduser().resolve()
    if not home.is_dir():
        raise ValueError('Target home directory does not exist: ' + str(home))
    palette, preferences = themes.selection(home, theme, colors)
    wallpaper = themes.wallpaper(tomllib.loads(preferences)['palette'])
    operations = {}
    modes = {}
    generated = set()
    def relative(path):
        return str(path.relative_to(home))
    def read(path):
        return path.read_text() if path.exists() else ''
    def content(path, text):
        if not exists(path) or read(path) != text:
            operations[path] = ('write', text)
    def ini(target, source):
        path = home / target
        if theme_only and not path.exists():
            return
        fragment = themes.render_file(ROOT / 'settings' / source, palette).replace('@HOME@', str(home))
        content(path, merge_ini(read(path), fragment))
    def once(target, source):
        path = home / target
        if not exists(path):
            content(path, (ROOT / 'examples' / source).read_text())

    content(home / '.config/desktop/theme.toml', preferences)
    sync_firefox = False
    if 'firefox' in selected:
        sync_firefox = firefox_theme.registered(home)
        if enable_firefox and not theme_only:
            manifest = home / firefox_theme.MANIFEST
            if not sync_firefox and exists(manifest):
                raise ValueError(f'Firefox already has a Pywalfox registration at {manifest}')
            host = home / firefox_theme.HOST
            content(host, firefox_theme.HOST_SCRIPT)
            modes[host] = 0o700
            content(manifest, firefox_theme.manifest(home))
            sync_firefox = True
        if sync_firefox:
            content(home / firefox_theme.COLORS,
                    firefox_theme.colors_json(palette, wallpaper or themes.wallpaper(themes.DEFAULT)))
    stow_packages = [name for name in selected if (ROOT / 'stow' / name).is_dir()]
    for name in stow_packages:
        package = ROOT / 'stow' / name
        for source in sorted(package.rglob('*')):
            if not source.is_file() or '__pycache__' in source.parts:
                continue
            target = home / source.relative_to(package)
            themed = source.suffix in {'.conf', '.colors', '.css', '.rasi', '.lua', '.tmTheme', '.py'} or source.name == 'dircolors'
            themed = themed and bool(themes.TOKEN.search(source.read_text()))
            if theme_only and (not themed or not target.exists()):
                continue
            if themed:
                text = themes.render_file(source, palette)
                if source.name == 'hyprlock.conf':
                    background = str(wallpaper) if wallpaper else None
                    if background is None and target.exists():
                        match = re.search(r'^    path = (.+)$', read(target), re.MULTILINE)
                        background = match[1] if match else None
                    if background is None:
                        background = str(themes.wallpaper(themes.DEFAULT))
                    if background:
                        text = re.sub(r'^    path = .+$', lambda _: '    path = ' + background, text, count=1, flags=re.MULTILINE)
                if theme_only or text != source.read_text():
                    generated.add(source.name)
                    content(target, text)
                    modes[target] = source.stat().st_mode & 0o777
                    continue
            if not (target.is_symlink() and target.resolve() == source.resolve()):
                operations[target] = ('link', str(source))
    if 'hypr' in selected and not theme_only:
        once('.config/hypr/hyprland.local.lua', 'hyprland.local.lua')
        once('.config/hypr/hyprpaper.local.conf', 'hyprpaper.local.conf')
    paper = home / '.config/hypr/hyprpaper.conf'
    if 'hypr' in selected and (not theme_only or paper.exists()) and (wallpaper or not paper.exists()):
        background = wallpaper or themes.wallpaper(themes.DEFAULT)
        content(paper, (ROOT / 'settings/hyprpaper.conf.in').read_text()
                .replace('@WALLPAPER@', str(background)).replace('@HOME@', str(home)))
        local = home / '.config/hypr/hyprpaper.local.conf'
        if wallpaper and local.exists():
            def follow_theme(match):
                value = match[2].strip()
                path = home / value[2:] if value.startswith('~/') else Path(value)
                if path.is_absolute() and path.resolve() in wallpaper.parent.glob('*.png'):
                    return match[1] + str(wallpaper) + match[3]
                return match[0]
            content(local, re.sub(r'(?m)^([ \t]*path[ \t]*=[ \t]*)([^\n#]+?)([ \t]*(?:#.*)?)$', follow_theme, read(local)))
    if 'waybar' in selected and not theme_only:
        once('.config/desktop/host.env', 'host.env')
        once('.config/desktop/waybar-host.jsonc', 'waybar-host.jsonc')
    if 'gtk' in selected and not theme_only:
        for version in ('3.0', '4.0'):
            ini(f'.config/gtk-{version}/settings.ini', f'gtk-{version}.ini')
            path = home / f'.config/gtk-{version}/gtk.css'
            text = read(path)
            if not re.search(r'@import[^;]*charcoal-orange\.css[^;]*;', text):
                content(path, text.rstrip() + ('\n' if text.strip() else '') + '@import url("charcoal-orange.css");\n')
    if 'qt' in selected:
        for version in (5, 6):
            ini(f'.config/qt{version}ct/qt{version}ct.conf', f'qt{version}ct.ini')
    if 'kde' in selected:
        ini('.config/kdeglobals', 'kdeglobals.ini')
    if 'dunst' in selected:
        path = home / '.config/dunst/dunstrc'
        if not theme_only or path.exists():
            content(path, themes.render_file(ROOT / 'settings/dunstrc.in', palette).replace('@HOME@', str(home)))
    if 'codex' in selected and not theme_only:
        path = home / '.codex/config.toml'
        content(path, codex_theme(read(path)))
    if 'shell' in selected and not theme_only:
        path = home / '.zshrc'
        text = read(path)
        line = '[ ! -r "$HOME/.config/shell/init.zsh" ] || . "$HOME/.config/shell/init.zsh"'
        if line not in text:
            content(path, text.rstrip() + '\n\n# Shared Zsh settings and prompt.\n' + line + '\n')
    # Never follow a directory symlink into another dotfiles repository.
    for path in operations:
        for parent in path.parents:
            if parent == home:
                break
            if parent.is_symlink():
                raise ValueError('Symlinked parent needs manual review: ' + str(parent))
        if path.is_dir() and not path.is_symlink():
            raise ValueError('Expected a file but found a directory: ' + str(path))
    for path, (kind, _) in operations.items():
        print(f'{kind:5} {relative(path)}' + (' (back up existing)' if exists(path) else ''))
    if not operations:
        if apply and sync_firefox:
            firefox_theme.refresh(home)
        print('Already up to date.')
        return None
    if not apply:
        print('Preview only. Re-run with --apply to make these changes.')
        return None
    if any(kind == 'link' for kind, _ in operations.values()) and shutil.which('stow') is None:
        raise ValueError('GNU Stow is required: sudo pacman -S stow')
    backup = home / '.local/state/dotfiles/backups' / datetime.now().strftime('%Y%m%d-%H%M%S-%f')
    backup.mkdir(parents=True, mode=0o700)
    records = []
    # Take every snapshot before changing any destination.
    for path in operations:
        saved = backup / relative(path)
        record = {'path': relative(path), 'existed': exists(path)}
        if exists(path):
            saved.parent.mkdir(parents=True, exist_ok=True)
            if path.is_symlink():
                saved.symlink_to(os.readlink(path))
            else:
                shutil.copy2(path, saved)
        records.append(record)
    (backup / 'manifest.json').write_text(json.dumps(records, indent=2) + '\n')
    try:
        for path, (kind, text) in operations.items():
            path.parent.mkdir(parents=True, exist_ok=True)
            mode = path.stat().st_mode & 0o777 if path.exists() else modes.get(path, 0o600)
            fd, temporary = tempfile.mkstemp(prefix='.dotfiles-', dir=path.parent)
            try:
                if kind == 'link':
                    os.close(fd)
                    os.unlink(temporary)
                    os.symlink(os.path.relpath(text, path.parent), temporary)
                else:
                    with os.fdopen(fd, 'w') as stream:
                        stream.write(text)
                    os.chmod(temporary, mode)
                os.replace(temporary, path)
            finally:
                if os.path.exists(temporary):
                    os.unlink(temporary)
        if any(kind == 'link' for kind, _ in operations.values()):
            ignores = ['--ignore=' + re.escape(name) + '$' for name in sorted(generated)]
            subprocess.run(['stow', '--dir', str(ROOT / 'stow'), '--target', str(home), '--no-folding', '--stow', *ignores, *stow_packages], check=True)
    except BaseException:
        restore(home, backup, quiet=True)
        raise
    if sync_firefox:
        firefox_theme.refresh(home)
    print('Installed. Backup:', backup)
    print('Theme:', theme or tomllib.loads(preferences)['palette'])
    if not theme_only:
        print('Review', home / '.config/hypr/hyprland.local.lua', 'before reloading Hyprland.')
    print('Reload Hyprland and restart themed applications to pick up color changes.')
    return backup


def restore(home, backup, quiet=False):
    home = home.expanduser().resolve()
    backup = backup.expanduser().resolve()
    records = json.loads((backup / 'manifest.json').read_text())
    for record in reversed(records):
        rel = Path(record['path'])
        if rel.is_absolute() or '..' in rel.parts:
            raise ValueError('Invalid backup path')
        target = home / rel
        for parent in target.parents:
            if parent == home:
                break
            if parent.is_symlink():
                raise ValueError('Symlinked parent needs manual review: ' + str(parent))
        if exists(target):
            if target.is_dir() and not target.is_symlink():
                raise ValueError('Refusing to replace directory: ' + str(target))
            target.unlink()
        if record['existed']:
            saved = backup / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            if saved.is_symlink():
                target.symlink_to(os.readlink(saved))
            else:
                shutil.copy2(saved, target)
    if not quiet:
        if any(Path(record['path']) == firefox_theme.COLORS for record in records) and firefox_theme.registered(home):
            firefox_theme.refresh(home)
        print('Restored original files from', backup)


def main(theme_only=False):
    available = components()
    parser = argparse.ArgumentParser(description='Switch colors in installed components.' if theme_only else __doc__)
    parser.add_argument('--apply', action='store_true', help='Make changes; default is a read-only preview')
    parser.add_argument('--home', type=Path, default=Path.home(), help='Target home directory (default: $HOME); no fixed username or checkout path')
    parser.add_argument('--only', nargs='+', choices=available, help='Deploy only these components')
    parser.add_argument('--restore', type=Path, help='Restore files from a previous backup (requires --apply)')
    parser.add_argument('--theme', choices=themes.PRESETS, help='Palette preset; resets local color overrides')
    parser.add_argument('--accent', help='Accent color as #RRGGBB')
    parser.add_argument('--background', help='Background color as #RRGGBB')
    parser.add_argument('--foreground', help='Text color as #RRGGBB')
    parser.add_argument('--list-themes', action='store_true', help='List available palettes and exit')
    args = parser.parse_args()
    if args.list_themes:
        print('\n'.join(themes.PRESETS))
        return
    if args.restore:
        if not args.apply:
            parser.error('--restore requires --apply; it replaces the files listed in that backup')
        restore(args.home, args.restore)
    else:
        colors = {role: getattr(args, role) for role in ('accent', 'background', 'foreground') if getattr(args, role) is not None}
        enable_firefox = not theme_only and bool(args.only and 'firefox' in args.only)
        deploy(args.home, args.only or available, args.apply, args.theme, colors, theme_only,
               enable_firefox=enable_firefox)
        if enable_firefox and args.apply:
            print('Firefox syncing requires the Pywalfox extension in your Firefox profile.')
            print(firefox_theme.ADDON_URL)
            print('In Pywalfox, select Dark and click Fetch Pywal colors.')


def cli(theme_only=False):
    try:
        main(theme_only)
    except (ValueError, OSError, subprocess.CalledProcessError, tomllib.TOMLDecodeError) as error:
        print('Deployment stopped:', error, file=sys.stderr)
        sys.exit(1)


if __name__ == '__main__':
    cli()
