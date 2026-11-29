#!/usr/bin/env python3
"""Select desktop colors and manage optional OpenRGB synchronization."""
import argparse
import contextlib
import html
import io
import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
import tomllib

# Deployment keeps this helper linked to the checkout, including for custom palettes.
sys.path.insert(0, str(Path(__file__).resolve().parents[5]))
from scripts import argb, deploy, themes


def current(home):
    colors, text = themes.selection(home)
    return tomllib.loads(text)['palette'], colors


def perform(home, action, selected=None):
    message = ''
    try:
        name, colors = current(home)
        if action == '1':
            if selected not in themes.PRESETS:
                raise ValueError('Invalid theme selection')
            errors = io.StringIO()
            components = sorted(p.name for p in (deploy.ROOT / 'stow').iterdir() if p.is_dir()) + ['dunst']
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(errors):
                deploy.deploy(home, components, apply=True, theme=selected, theme_only=True)
            message = 'Theme applied. Reopen applications as needed.'
            if errors.getvalue():
                message += '\n' + errors.getvalue().strip()
            if os.environ.get('HYPRLAND_INSTANCE_SIGNATURE') and shutil.which('hyprctl'):
                reload = subprocess.run(['hyprctl', 'reload'], capture_output=True, text=True)
                if reload.returncode:
                    message += '\nHyprland reload failed; reload it manually.'
        elif action == '10':
            preference = argb.preference(home)
            if preference.exists():
                preference.unlink()
                message = 'Automatic ARGB sync disabled. Lighting keeps its current color.'
            else:
                argb.sync(colors)
                preference.parent.mkdir(parents=True, exist_ok=True)
                preference.touch(mode=0o600)
                message = 'Automatic ARGB sync enabled; current accent sent to OpenRGB.'
        elif action == '11':
            if not shutil.which('openrgb'):
                raise ValueError('Install OpenRGB to open the ARGB manager: sudo pacman -S openrgb')
            subprocess.Popen(['openrgb', '--gui'], stdout=subprocess.DEVNULL,
                             stderr=subprocess.DEVNULL, start_new_session=True)
            return 'Opened OpenRGB.'
        elif action != '0':
            raise ValueError('Invalid theme action')
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        message = str(error)
    return message


def worker(home, state, action, selected):
    message = perform(home, action, selected)
    try:
        temporary = state / 'result.tmp'
        temporary.write_text(message)
        temporary.replace(state / 'result')
    except FileNotFoundError:
        pass  # The requested action still completes if the menu has been closed.


def script(home, state, selected=None):
    """Handle one Rofi callback without blocking its window on hardware access."""
    action = os.environ.get('ROFI_RETV', '0')
    pending = state / 'pending'
    result = state / 'result'
    message = result.read_text() if result.exists() else ''
    busy = pending.exists() and not result.exists()
    if busy:
        message = pending.read_text()
    elif action in ('1', '10'):
        if action == '1' and selected not in themes.PRESETS:
            message = 'Invalid theme selection'
        else:
            message = 'Applying theme…' if action == '1' else 'Updating ARGB sync…'
            result.unlink(missing_ok=True)
            pending.write_text(message)
            try:
                subprocess.Popen([sys.executable, str(Path(__file__).resolve()), '--worker', action,
                                  '--state', str(state), *([selected] if selected else [])],
                                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                 start_new_session=True)
                busy = True
            except OSError as error:
                pending.unlink()
                message = str(error)
    elif action == '11':
        message = perform(home, action)
        if message == 'Opened OpenRGB.':
            return
    elif action not in ('0', '12'):
        message = 'Invalid theme action'

    name, colors = current(home)
    sync_state = 'On' if argb.preference(home).exists() else 'Off'
    status = f'Current: {name}\nAutomatic ARGB sync: {sync_state}'
    if busy:
        message = '◴◷◶◵'[int(time.monotonic()) % 4] + ' ' + message
    print('\0prompt\x1fTheme')
    print('\0no-custom\x1ftrue')
    print('\0use-hot-keys\x1ftrue')
    print('\0keep-selection\x1ftrue')
    print('\0keep-filter\x1ftrue')
    print('\0markup-rows\x1ftrue')
    print('\0active\x1f' + str(themes.PRESETS.index(name)))
    border = '@accent' if busy or sync_state == 'On' else '@separator'
    print('\0theme\x1fbutton-sync { border-color: ' + border + '; }')
    print('\0message\x1f' + html.escape(status + ('\n' + message if message else '')).replace('\n', '&#10;'))
    for preset in themes.PRESETS:
        accent = (colors if preset == name else themes.palette(preset))['accent']
        label = preset + ('  ✓' if preset == name else '')
        row = preset + '\0display\x1f' + f'<span foreground="{accent}">{html.escape(label)}</span>'
        print(row + ('\x1fnonselectable\x1ftrue' if busy else ''))


def menu(home):
    with tempfile.TemporaryDirectory(prefix='dotfiles-theme-menu-') as state:
        callback = shlex.join([sys.executable, str(Path(__file__).resolve()), '--script', '--state', state])
        result = subprocess.run([
            'rofi', '-modes', 'theme:' + callback, '-show', 'theme',
            '-theme', str(home / '.config/waybar/themes/theme-selector.rasi'),
            '-theme-str', 'configuration { timeout { delay: 1; action: "kb-custom-3"; } }',
            '-me-select-entry', '', '-me-accept-entry', '!MousePrimary',
            '-kb-custom-1', 'Alt+a', '-kb-custom-2', 'Alt+m',
        ])
    if result.returncode not in (0, 1):
        result.check_returncode()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--status', action='store_true', help='Print Waybar JSON')
    parser.add_argument('--script', action='store_true', help=argparse.SUPPRESS)
    parser.add_argument('--worker', choices=('1', '10'), help=argparse.SUPPRESS)
    parser.add_argument('--state', type=Path, help=argparse.SUPPRESS)
    parser.add_argument('selected', nargs='?', help=argparse.SUPPRESS)
    args = parser.parse_args()
    home = Path.home()
    try:
        if args.status:
            name, _ = current(home)
            state = 'On' if argb.preference(home).exists() else 'Off'
            print(json.dumps({'text': '󰏘', 'tooltip': f'Theme: {name}\nAutomatic ARGB sync: {state}'}))
        elif args.script or args.worker:
            if args.state is None:
                parser.error('--state is required for menu callbacks')
            if args.worker:
                worker(home, args.state, args.worker, args.selected)
            else:
                script(home, args.state, args.selected)
        else:
            menu(home)
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        print('Theme selector:', error, file=sys.stderr)
        if args.status:
            print(json.dumps({'text': '󰏘', 'tooltip': str(error), 'class': 'error'}))
        elif shutil.which('notify-send'):
            subprocess.run(['notify-send', 'Theme selector', str(error)], check=False)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
