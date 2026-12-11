"""Optional, per-machine OpenRGB synchronization."""
from contextlib import contextmanager
import fcntl
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import tempfile


SERVICE = 'dotfiles-argb.service'
SAVED_ACCENT = '.local/state/dotfiles/argb-accent'


def run(arguments, timeout=60):
    result = subprocess.run(['openrgb', '--noautoconnect', *arguments],
                            capture_output=True, text=True, timeout=timeout)
    if result.returncode or 'Error:' in result.stdout or 'Error:' in result.stderr:
        detail = result.stderr if 'Error:' in result.stderr else result.stdout
        detail = (detail if 'Error:' in detail else result.stderr or result.stdout).strip()
        raise ValueError('OpenRGB failed: ' + (detail or f'exit status {result.returncode}'))
    return result.stdout


def apply(accent, *, off=False):
    if not shutil.which('openrgb'):
        raise ValueError('Install OpenRGB and configure device access before syncing lighting.')
    timeout = 15 if off else 60
    devices = []
    for line in run(['--list-detailed'], timeout).splitlines():
        header = re.fullmatch(r'(\d+): (.+)', line)
        if header:
            devices.append({'id': header[1], 'name': header[2], 'modes': []})
        elif devices and line.strip().startswith('Modes:'):
            devices[-1]['modes'] = [mode.strip('[]') for mode in shlex.split(line.split(':', 1)[1])]
    if not devices:
        raise ValueError('OpenRGB detected no devices. Check device access in the ARGB manager.')
    arguments = []
    skipped = []
    preferred_modes = ('off', 'direct', 'static') if off else ('direct', 'static')
    for device in devices:
        mode = next((mode for preferred in preferred_modes for mode in device['modes']
                     if mode.lower() == preferred), None)
        if mode is None:
            skipped.append(device['name'])
            continue
        arguments += ['--device', device['id'], '--mode', mode]
        if mode.lower() != 'off':
            arguments += ['--color', accent[1:]]
    if arguments and (off or not skipped):
        run(arguments, timeout)
    if skipped:
        modes = 'Off, Direct or Static' if off else 'Direct or Static'
        raise ValueError(f'OpenRGB has no {modes} mode for ' + ', '.join(skipped))


@contextmanager
def locked_state(home):
    path = home / SAVED_ACCENT
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.with_name('argb.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        yield path


def systemctl(*arguments):
    result = subprocess.run(['systemctl', '--user', *arguments, SERVICE],
                            capture_output=True, text=True, timeout=75)
    if result.returncode:
        detail = result.stderr.strip() or result.stdout.strip()
        raise ValueError('ARGB service: ' + (detail or f'systemctl exited with {result.returncode}'))


def sync(home, colors):
    # Start before taking the state lock because the service's restore also takes it.
    systemctl('enable', '--now')
    with locked_state(home) as path:
        # If shutdown started while we waited, leave the lighting to ExecStop.
        systemctl('is-active')
        apply(colors['accent'])
        with tempfile.TemporaryDirectory(dir=path.parent) as directory:
            temporary = Path(directory) / path.name
            temporary.write_text(colors['accent'] + '\n')
            temporary.replace(path)


def lifecycle(home, action):
    with locked_state(home) as path:
        try:
            accent = path.read_text().strip()
        except FileNotFoundError:
            return
        if action == 'off':
            apply('#000000', off=True)
        elif re.fullmatch(r'#[0-9a-fA-F]{6}', accent):
            apply(accent)
        else:
            raise ValueError(f'Invalid saved ARGB accent in {path}')

