"""Publish desktop colors for the Pywalfox Firefox add-on."""
import json
from pathlib import Path
import subprocess
import sys

MANIFEST = Path('.mozilla/native-messaging-hosts/pywalfox.json')
HOST = Path('.local/libexec/dotfiles-pywalfox')
CACHE = Path('.local/state/dotfiles/firefox')
COLORS = CACHE / 'wal/colors.json'
ADDON_URL = 'https://addons.mozilla.org/en-US/firefox/addon/pywalfox/'

HOST_SCRIPT = f'''#!/bin/sh
set -eu
export XDG_CACHE_HOME="$HOME/{CACHE}"
action=start
if [ "${{1:-}}" = update ]; then
    action=update
fi
if [ -x "$HOME/.local/bin/pywalfox" ]; then
    exec "$HOME/.local/bin/pywalfox" "$action"
fi
exec pywalfox "$action"
'''


def manifest(home):
    return json.dumps({
        'name': 'pywalfox',
        'description': 'Apply the dotfiles desktop palette in Firefox',
        'path': str(home / HOST),
        'type': 'stdio',
        'allowed_extensions': ['pywalfox@frewacom.org'],
    }, indent=2) + '\n'


def registered(home):
    path = home / MANIFEST
    return not path.is_symlink() and path.is_file() and path.read_bytes() == manifest(home).encode()


def colors_json(palette, wallpaper):
    # Pywalfox's default dark template uses 0 for the background, 10 and 13
    # for the accents, and 15 for text. It derives additional shades itself.
    roles = (
        'background', 'error', 'success', 'warning', 'blue', 'purple', 'cyan', 'muted',
        'dim', 'error', 'accent', 'warning', 'blue', 'accent_dim', 'cyan', 'foreground',
    )
    return json.dumps({
        'wallpaper': str(wallpaper),
        'colors': {f'color{index}': palette[role] for index, role in enumerate(roles)},
    }, indent=2) + '\n'


def refresh(home):
    if home != Path.home().resolve():
        return
    try:
        subprocess.run([home / HOST, 'update'], check=True, timeout=3, capture_output=True, text=True)
    except (OSError, subprocess.SubprocessError) as error:
        detail = error.stderr.strip() if isinstance(error, subprocess.CalledProcessError) and error.stderr else str(error)
        print(f'Pywalfox could not refresh Firefox: {detail}', file=sys.stderr)
