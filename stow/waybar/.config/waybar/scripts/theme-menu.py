#!/usr/bin/env python3
"""Select desktop colors and manage optional OpenRGB synchronization."""
import argparse
import contextlib
import html
import io
import json
import os
from pathlib import Path
import re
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


def button_theme(available, busy=False):
    style = ('text-color: @accent; background-color: @selection; cursor: pointer;'
             if available and not busy else
             'text-color: @muted; background-color: @background; cursor: default;')
    border = '@accent' if busy else '@separator'
    return ('button-sync, button-manager { ' + style + ' } '
            'button-sync { border-color: ' + border + '; }')


def perform(home, action, selected=None):
    message = ''
    try:
        name, colors = current(home)
        if action == '1':
            if selected not in themes.PRESETS:
                raise ValueError('Invalid theme selection')
            errors = io.StringIO()
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(errors):
                deploy.deploy(home, deploy.components(), apply=True, theme=selected, theme_only=True)
            message = 'Theme applied. Reopen applications as needed.'
            if errors.getvalue():
                message += '\n' + errors.getvalue().strip()
            if os.environ.get('HYPRLAND_INSTANCE_SIGNATURE') and shutil.which('pkill'):
                result = subprocess.run(['pkill', '-USR2', '-x', '-u', str(os.getuid()), 'waybar'],
                                        capture_output=True, text=True)
                if result.returncode not in (0, 1):
                    message += '\nWaybar reload failed: ' + result.stderr.strip()
            if os.environ.get('HYPRLAND_INSTANCE_SIGNATURE') and shutil.which('hyprctl'):
                reload = subprocess.run(['hyprctl', 'reload'], capture_output=True, text=True)
                if reload.returncode:
                    message += '\nHyprland reload failed; reload it manually.'
                wallpaper = themes.wallpaper(selected)
                if wallpaper and (home / '.config/hypr/hyprpaper.conf').exists():
                    if name == selected:
                        # Recreate the image cache when artwork changed at the same path.
                        stopped = subprocess.run(['pkill', '-TERM', '-x', '-u', str(os.getuid()), 'hyprpaper'],
                                                 capture_output=True, text=True)
                        if stopped.returncode not in (0, 1):
                            stopped.check_returncode()
                        subprocess.run(['pidwait', '-x', '-u', str(os.getuid()), 'hyprpaper'],
                                       capture_output=True, timeout=3)
                        subprocess.run(['hyprctl', 'eval', 'hl.exec_cmd("hyprpaper")'],
                                       capture_output=True, text=True, check=True)
                        return message
                    monitors = subprocess.run(['hyprctl', 'monitors', '-j'], capture_output=True, text=True, check=True)
                    local = home / '.config/hypr/hyprpaper.local.conf'
                    text = local.read_text() if local.exists() else ''
                    blocks = re.findall(r'(?m)^[ \t]*wallpaper\s*\{([^}]+)\}', text)
                    for monitor in json.loads(monitors.stdout):
                        # Explicit external wallpapers keep their per-monitor override.
                        block = next((block for block in reversed(blocks) if re.search(
                            r'(?m)^[ \t]*monitor\s*=\s*' + re.escape(monitor['name']) + r'[ \t]*(?:#.*)?$', block)), None)
                        if block and not re.search(r'path\s*=\s*' + re.escape(str(wallpaper)) + r'[ \t]*(?:#.*)?(?:\n|$)', block):
                            continue
                        result = subprocess.run(['hyprctl', 'hyprpaper', 'wallpaper',
                                                 monitor['name'] + ',' + str(wallpaper) + ',cover'],
                                                capture_output=True, text=True)
                        if result.returncode or 'error' in (result.stdout + result.stderr).lower():
                            message += '\nWallpaper update failed: ' + (result.stderr or result.stdout).strip()
        elif action == '10':
            argb.sync(home, colors)
            message = 'Current accent sent to OpenRGB and saved for next login.'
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
    elif action in ('10', '11') and not shutil.which('openrgb'):
        message = ''  # Disabled buttons leave the menu and lighting unchanged.
    elif action in ('1', '10'):
        if action == '1' and selected not in themes.PRESETS:
            message = 'Invalid theme selection'
        else:
            message = 'Applying theme…' if action == '1' else 'Syncing current accent…'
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
    openrgb = bool(shutil.which('openrgb'))
    status = f'Current: {name}'
    if not openrgb:
        status += '\nOpenRGB is not installed.'
    if busy:
        message = '◴◷◶◵'[int(time.monotonic()) % 4] + ' ' + message
    print('\0prompt\x1fTheme')
    print('\0no-custom\x1ftrue')
    print('\0use-hot-keys\x1ftrue')
    print('\0keep-selection\x1ftrue')
    print('\0keep-filter\x1ftrue')
    print('\0markup-rows\x1ftrue')
    print('\0active\x1f' + str(themes.PRESETS.index(name)))
    print('\0theme\x1f' + button_theme(openrgb, busy))
    print('\0message\x1f' + html.escape(status + ('\n' + message if message else '')).replace('\n', '&#10;'))
    for preset in themes.PRESETS:
        accent = (colors if preset == name else themes.palette(preset))['accent']
        label = preset + ('  ✓' if preset == name else '')
        row = preset + '\0display\x1f' + f'<span foreground="{accent}">{html.escape(label)}</span>'
        print(row + ('\x1fnonselectable\x1ftrue' if busy else ''))


def menu(home):
    name, _ = current(home)
    with tempfile.TemporaryDirectory(prefix='dotfiles-theme-menu-') as state:
        callback = shlex.join([sys.executable, str(Path(__file__).resolve()), '--script', '--state', state])
        result = subprocess.run([
            'rofi', '-modes', 'theme:' + callback, '-show', 'theme',
            '-selected-row', str(themes.PRESETS.index(name)),
            '-theme', str(home / '.config/waybar/themes/theme-selector.rasi'),
            '-theme-str', ('configuration { timeout { delay: 1; action: "kb-custom-3"; } } '
                           + button_theme(bool(shutil.which('openrgb')))),
            '-me-select-entry', '', '-me-accept-entry', '!MousePrimary',
            '-kb-custom-1', 'Alt+s', '-kb-custom-2', 'Alt+m',
        ])
    if result.returncode not in (0, 1):
        result.check_returncode()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--status', action='store_true', help='Print Waybar JSON')
    parser.add_argument('--script', action='store_true', help=argparse.SUPPRESS)
    parser.add_argument('--worker', choices=('1', '10'), help=argparse.SUPPRESS)
    parser.add_argument('--argb-lifecycle', choices=('restore', 'off'), help=argparse.SUPPRESS)
    parser.add_argument('--state', type=Path, help=argparse.SUPPRESS)
    parser.add_argument('selected', nargs='?', help=argparse.SUPPRESS)
    args = parser.parse_args()
    home = Path.home()
    try:
        if args.status:
            name, _ = current(home)
            hint = 'Sync and save the current accent in OpenRGB' if shutil.which('openrgb') else 'OpenRGB is not installed'
            print(json.dumps({'text': '󰏘', 'tooltip': f'Theme: {name}\n{hint}'}))
        elif args.argb_lifecycle:
            argb.lifecycle(home, args.argb_lifecycle)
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
        elif not args.argb_lifecycle and shutil.which('notify-send'):
            subprocess.run(['notify-send', 'Theme selector', str(error)], check=False)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
