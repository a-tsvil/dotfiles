"""Exercise the Neovim bridge with isolated colorscheme fixtures."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


@unittest.skipUnless(shutil.which('nvim'), 'Neovim is required')
class NeovimThemeTests(unittest.TestCase):
    def test_site_plugin_loads_on_normal_startup(self):
        with tempfile.TemporaryDirectory(prefix='dotfiles-nvim-startup-') as home:
            site = Path(home) / '.local/share/nvim/site'
            (site / 'plugin').mkdir(parents=True)
            (site / 'colors').mkdir()
            (site / 'plugin/desktop-theme.lua').symlink_to(
                ROOT / 'stow/nvim/.local/share/nvim/site/plugin/desktop-theme.lua')
            (site / 'colors/nord.vim').write_text('let g:colors_name = "nord"\n')
            desktop = Path(home) / '.config/desktop'
            desktop.mkdir(parents=True)
            (desktop / 'theme.toml').write_text('palette = "nord"\n')
            environment = dict(os.environ, HOME=home)
            for name, path in {'CONFIG': '.config', 'DATA': '.local/share',
                               'STATE': '.local/state', 'CACHE': '.cache'}.items():
                environment['XDG_' + name + '_HOME'] = str(Path(home) / path)
            result = subprocess.run(
                ['nvim', '--headless', '-u', 'NORC', '-i', 'NONE',
                 '-c', "lua if vim.g.colors_name ~= 'nord' then vim.cmd('cquit 1') end", '-c', 'qa'],
                env=environment, capture_output=True, text=True, timeout=15)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_installed_themes_follow_atomic_preference_changes(self):
        with tempfile.TemporaryDirectory(prefix='dotfiles-nvim-') as home:
            environment = dict(os.environ, HOME=home, DOTFILES_TEST_ROOT=str(ROOT))
            for name in ('CONFIG', 'DATA', 'STATE', 'CACHE'):
                environment['XDG_' + name + '_HOME'] = str(Path(home) / name.lower())
            result = subprocess.run(
                ['nvim', '--headless', '-u', 'NONE', '-i', 'NONE', '-l',
                 str(ROOT / 'tests/nvim/desktop-theme.lua')],
                env=environment, capture_output=True, text=True, timeout=15)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
