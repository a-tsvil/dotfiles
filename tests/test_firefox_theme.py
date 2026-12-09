import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from scripts import firefox_theme, themes

SCRIPTS = Path(__file__).resolve().parents[1] / 'scripts'


class FirefoxThemeTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix='dotfiles-firefox-')
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name) / 'home with spaces'
        self.log = self.home / 'pywalfox.log'
        self.env = dict(os.environ, HOME=str(self.home))
        pywalfox = self.home / '.local/bin/pywalfox'
        pywalfox.parent.mkdir(parents=True)
        pywalfox.write_text(
            '#!/bin/sh\n'
            'test -r "$XDG_CACHE_HOME/wal/colors.json" || exit 1\n'
            'printf "%s\n" "$1" >> "$HOME/pywalfox.log"\n'
        )
        pywalfox.chmod(0o700)

    def run_script(self, script, *args, check=True):
        return subprocess.run([sys.executable, str(SCRIPTS / script), *args],
                              env=self.env, check=check, capture_output=True, text=True)

    def test_opt_in_and_switch_with_overrides(self):
        manifest_path = self.home / firefox_theme.MANIFEST
        colors_path = self.home / firefox_theme.COLORS
        self.run_script('theme.py', '--theme', 'catppuccin-mocha', '--only', 'firefox', '--apply')
        self.run_script('deploy.py', '--only', 'firefox')
        self.assertFalse(manifest_path.exists())
        self.assertFalse(colors_path.exists())
        self.assertFalse(self.log.exists())

        setup = self.run_script('deploy.py', '--only', 'firefox', '--apply')
        self.assertIn(firefox_theme.ADDON_URL, setup.stdout)
        manifest = json.loads(manifest_path.read_text())
        self.assertEqual(manifest['allowed_extensions'], ['pywalfox@frewacom.org'])
        self.assertEqual(Path(manifest['path']), self.home / firefox_theme.HOST)
        subprocess.run([manifest['path'], str(manifest_path), manifest['allowed_extensions'][0]],
                       env=self.env, check=True)
        self.assertEqual(self.log.read_text().splitlines(), ['update', 'start'])

        old_colors = colors_path.read_text()
        result = self.run_script('theme.py', '--theme', 'nord', '--accent', '#123456', '--apply')
        colors = json.loads(colors_path.read_text())['colors']
        self.assertEqual(len(colors), 16)
        self.assertEqual(colors['color0'], themes.palette('nord')['background'])
        self.assertEqual(colors['color10'], '#123456')
        self.assertEqual(colors['color15'], themes.palette('nord')['foreground'])
        self.assertFalse((self.home / '.cache/wal').exists())
        retry = self.run_script('theme.py', '--apply')
        self.assertIn('Already up to date.', retry.stdout)

        backup = next(line.split('Backup: ', 1)[1] for line in result.stdout.splitlines()
                      if line.startswith('Installed. Backup: '))
        self.run_script('deploy.py', '--restore', backup, '--apply')
        self.assertEqual(colors_path.read_text(), old_colors)
        self.assertEqual(self.log.read_text().splitlines(), ['update', 'start', 'update', 'update', 'update'])

    def test_preserves_an_existing_pywalfox_registration(self):
        manifest = self.home / firefox_theme.MANIFEST
        manifest.parent.mkdir(parents=True)
        previous = '{"name": "pywalfox", "path": "/opt/pywalfox/bin/pywalfox"}\n'
        manifest.write_text(previous)

        self.run_script('theme.py', '--only', 'firefox', '--theme', 'dracula', '--apply')
        result = self.run_script('deploy.py', '--only', 'firefox', '--apply', check=False)
        self.assertEqual(result.returncode, 1)
        self.assertIn('already has a Pywalfox registration', result.stderr)
        self.assertEqual(manifest.read_text(), previous)
        self.assertFalse((self.home / firefox_theme.COLORS).exists())
        self.assertFalse(self.log.exists())
