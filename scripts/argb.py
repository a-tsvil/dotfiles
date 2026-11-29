"""Optional, per-machine OpenRGB synchronization."""
import re
import shlex
import shutil
import subprocess


def preference(home):
    return home / '.config/desktop/argb-sync'


def run(arguments):
    result = subprocess.run(['openrgb', *arguments],
                            capture_output=True, text=True, timeout=60)
    if result.returncode or 'Error:' in result.stdout:
        detail = result.stdout if 'Error:' in result.stdout else result.stderr or result.stdout
        raise ValueError('OpenRGB failed: ' + detail.strip())
    return result.stdout


def sync(colors):
    if not shutil.which('openrgb'):
        raise ValueError('Install OpenRGB and configure device access before enabling ARGB sync.')
    devices = []
    for line in run(['--list-detailed']).splitlines():
        header = re.fullmatch(r'(\d+): (.+)', line)
        if header:
            devices.append({'id': header[1], 'name': header[2], 'modes': []})
        elif devices and line.strip().startswith('Modes:'):
            devices[-1]['modes'] = [mode.strip('[]') for mode in shlex.split(line.split(':', 1)[1])]
    if not devices:
        raise ValueError('OpenRGB detected no devices. Check device access in the ARGB manager.')
    arguments = []
    for device in devices:
        mode = next((mode for preferred in ('direct', 'static') for mode in device['modes']
                     if mode.lower() == preferred), None)
        if mode is None:
            raise ValueError('OpenRGB has no Direct or Static color mode for ' + device['name'])
        arguments += ['--device', device['id'], '--mode', mode, '--color', colors['accent'][1:]]
    run(arguments)

