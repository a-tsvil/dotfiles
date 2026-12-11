import contextlib
import importlib.util
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from scripts import argb, deploy, themes

ROOT = Path(__file__).resolve().parents[1]
HELPER = ROOT / 'stow/waybar/.config/waybar/scripts/theme-menu.py'
spec = importlib.util.spec_from_file_location('theme_menu', HELPER)
theme_menu = importlib.util.module_from_spec(spec)
exec(compile(HELPER.read_text(), str(HELPER), 'exec'), theme_menu.__dict__)


class ThemeMenuTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name) / 'home with spaces'
        self.preference = self.home / '.config/desktop/argb-sync'
        self.preference.parent.mkdir(parents=True)
        self.state = Path(self.temp.name) / 'menu'
        self.state.mkdir()
        (self.preference.parent / 'theme.toml').write_text('palette = "nord"\n[colors]\naccent = "#123456"\n')
        env = patch.dict(os.environ, HYPRLAND_INSTANCE_SIGNATURE='')
        env.start()
        self.addCleanup(env.stop)
        which = shutil.which
        available = patch.object(shutil, 'which', side_effect=lambda command: '/usr/bin/openrgb' if command == 'openrgb' else which(command))
        available.start()
        self.addCleanup(available.stop)

    def callback(self, action, selected=None):
        output = io.StringIO()
        with patch.dict(os.environ, ROFI_RETV=str(action)), contextlib.redirect_stdout(output):
            theme_menu.script(self.home, self.state, selected)
        return output.getvalue()

    def test_sync_saves_current_accent_only_when_pressed(self):
        with patch.object(argb, 'sync') as sync:
            theme_menu.perform(self.home, '10')
            output = self.callback(0)
            self.assertEqual(sync.call_count, 1)
            theme_menu.perform(self.home, '10')
        self.assertEqual(sync.call_count, 2)
        self.assertEqual(sync.call_args.args[0], self.home)
        self.assertEqual(sync.call_args.args[1]['accent'], '#123456')
        self.assertFalse(self.preference.exists())
        self.assertNotIn('Automatic ARGB sync', output)

    def test_failed_sync_shows_error_without_creating_preferences(self):
        with patch.object(argb, 'sync', side_effect=ValueError('Device access denied')):
            output = theme_menu.perform(self.home, '10')
        self.assertFalse(self.preference.exists())
        self.assertIn('Device access denied', output)
        self.assertNotIn('Automatic ARGB sync', self.callback(0))

    def test_sync_still_runs_once_when_legacy_automatic_flag_exists(self):
        self.preference.touch()
        with patch.object(argb, 'sync') as sync:
            message = theme_menu.perform(self.home, '10')
        sync.assert_called_once()
        self.assertIn('Current accent sent', message)

    def test_current_theme_is_selected_at_launch_without_resetting_navigation_on_refresh(self):
        with patch.object(theme_menu.subprocess, 'run', return_value=subprocess.CompletedProcess([], 1)) as run:
            theme_menu.menu(self.home)
        command = run.call_args.args[0]
        self.assertEqual(command[command.index('-selected-row') + 1], str(themes.PRESETS.index('nord')))
        self.assertNotIn('\0new-selection', self.callback(12))

    def test_openrgb_actions_are_gray_and_do_not_launch_when_not_installed(self):
        with patch.object(shutil, 'which', return_value=None), \
                patch.object(theme_menu.subprocess, 'Popen') as launch, \
                patch.object(argb, 'sync') as sync:
            for action in (0, 10, 11):
                output = self.callback(action)
                self.assertIn('text-color: @muted', output)
                self.assertIn('cursor: default', output)
                self.assertIn('OpenRGB is not installed', output)
                self.assertFalse((self.state / 'pending').exists())
        launch.assert_not_called()
        sync.assert_not_called()

    def test_openrgb_actions_are_available_when_installed(self):
        output = self.callback(0)
        self.assertIn('text-color: @accent', output)
        self.assertIn('cursor: pointer', output)
        self.assertNotIn('OpenRGB is not installed', output)

    def test_missing_openrgb_buttons_are_gray_when_window_is_created(self):
        with patch.object(shutil, 'which', return_value=None), \
                patch.object(theme_menu.subprocess, 'run', return_value=subprocess.CompletedProcess([], 1)) as run:
            theme_menu.menu(self.home)
        command = run.call_args.args[0]
        style = command[command.index('-theme-str') + 1]
        self.assertIn('text-color: @muted', style)
        self.assertIn('cursor: default', style)

    def test_manager_opens_without_enabling_sync(self):
        with patch.object(theme_menu.shutil, 'which', return_value='/usr/bin/openrgb'), \
                patch.object(theme_menu.subprocess, 'Popen') as launch:
            output = self.callback(11)
        self.assertEqual(launch.call_args.args[0], ['openrgb', '--gui'])
        self.assertEqual(output, '')
        self.assertFalse(self.preference.exists())

    def test_initial_and_invalid_selection_do_not_apply_a_theme(self):
        with patch.object(deploy, 'deploy') as apply:
            self.callback(0)
            output = self.callback(1, '../nord')
        apply.assert_not_called()
        self.assertIn('Invalid theme selection', output)

    def test_theme_selection_uses_existing_switcher(self):
        with patch.object(deploy, 'deploy') as apply:
            theme_menu.perform(self.home, '1', 'dracula')
        self.assertEqual(apply.call_args.args[0], self.home)
        self.assertEqual(apply.call_args.kwargs, {'apply': True, 'theme': 'dracula', 'theme_only': True})

    def test_theme_with_wallpaper_updates_monitors_without_restarting_hyprpaper(self):
        paper = self.home / '.config/hypr/hyprpaper.conf'
        paper.parent.mkdir(parents=True)
        paper.touch()
        (self.home / '.config/desktop/theme.toml').write_text('palette = "dracula"\n')
        with patch.dict(os.environ, HYPRLAND_INSTANCE_SIGNATURE='test'), \
                patch.object(deploy, 'deploy'), \
                patch.object(shutil, 'which', return_value='/usr/bin/tool'), \
                patch.object(subprocess, 'run', side_effect=[
                    subprocess.CompletedProcess([], 0, '', ''),
                    subprocess.CompletedProcess([], 0, '', ''),
                    subprocess.CompletedProcess([], 0, '[{"name": "DP-2"}, {"name": "eDP-1"}]', ''),
                    subprocess.CompletedProcess([], 0, 'ok', ''),
                    subprocess.CompletedProcess([], 0, 'ok', ''),
                ]) as run, \
                patch.object(subprocess, 'Popen') as launch:
            theme_menu.perform(self.home, '1', 'nord')
        commands = [call.args[0] for call in run.call_args_list]
        self.assertIn(['pkill', '-USR2', '-x', '-u', str(os.getuid()), 'waybar'], commands)
        for monitor in ('DP-2', 'eDP-1'):
            self.assertIn(['hyprctl', 'hyprpaper', 'wallpaper',
                           monitor + ',' + str(themes.wallpaper('nord')) + ',cover'], commands)
        launch.assert_not_called()

    def test_live_wallpaper_update_preserves_external_monitor_override(self):
        paper = self.home / '.config/hypr/hyprpaper.conf'
        paper.parent.mkdir(parents=True)
        paper.touch()
        (self.home / '.config/desktop/theme.toml').write_text('palette = "dracula"\n')
        (paper.parent / 'hyprpaper.local.conf').write_text(
            'wallpaper {\n    path = /custom.png\n    monitor = DP-2 # External display\n}\n')
        with patch.dict(os.environ, HYPRLAND_INSTANCE_SIGNATURE='test'), \
                patch.object(deploy, 'deploy'), \
                patch.object(shutil, 'which', return_value='/usr/bin/tool'), \
                patch.object(subprocess, 'run', side_effect=[
                    subprocess.CompletedProcess([], 0, '', ''),
                    subprocess.CompletedProcess([], 0, '', ''),
                    subprocess.CompletedProcess([], 0, '[{"name": "DP-2"}, {"name": "eDP-1"}]', ''),
                    subprocess.CompletedProcess([], 1, '', 'Wallpaper unavailable'),
                ]) as run:
            message = theme_menu.perform(self.home, '1', 'nord')
        self.assertEqual(len(run.call_args_list), 4)
        self.assertTrue(run.call_args.args[0][-1].startswith('eDP-1,'))
        self.assertIn('Wallpaper unavailable', message)

    def test_reselecting_current_theme_reloads_edited_artwork_from_disk(self):
        paper = self.home / '.config/hypr/hyprpaper.conf'
        paper.parent.mkdir(parents=True)
        paper.touch()
        with patch.dict(os.environ, HYPRLAND_INSTANCE_SIGNATURE='test'), \
                patch.object(deploy, 'deploy'), \
                patch.object(shutil, 'which', return_value='/usr/bin/tool'), \
                patch.object(subprocess, 'run', return_value=subprocess.CompletedProcess([], 0, 'ok', '')) as run:
            message = theme_menu.perform(self.home, '1', 'nord')
        commands = [call.args[0] for call in run.call_args_list]
        self.assertIn(['pkill', '-TERM', '-x', '-u', str(os.getuid()), 'hyprpaper'], commands)
        self.assertIn(['pidwait', '-x', '-u', str(os.getuid()), 'hyprpaper'], commands)
        self.assertEqual(commands[-1], ['hyprctl', 'eval', 'hl.exec_cmd("hyprpaper")'])
        self.assertIn('Theme applied', message)

    def test_sync_shows_busy_state_and_prevents_duplicate_jobs_until_worker_finishes(self):
        with patch.object(theme_menu.subprocess, 'Popen') as launch, patch.object(argb, 'sync') as sync:
            output = self.callback(10)
            self.assertIn('Syncing current accent', output)
            self.assertIn('nonselectable\x1ftrue', output)
            self.assertFalse(self.preference.exists())
            self.callback(10)
            self.callback(12)
            launch.assert_called_once()
            sync.assert_not_called()
            theme_menu.worker(self.home, self.state, '10', None)
        output = self.callback(12)
        self.assertIn('Current accent sent to OpenRGB', output)
        self.assertNotIn('nonselectable\x1ftrue', output)
        self.assertFalse(self.preference.exists())

    def test_failed_worker_finishes_loader_with_error(self):
        with patch.object(theme_menu.subprocess, 'Popen'):
            self.callback(10)
        with patch.object(argb, 'sync', side_effect=ValueError('Device access denied')):
            theme_menu.worker(self.home, self.state, '10', None)
        output = self.callback(12)
        self.assertIn('Device access denied', output)
        self.assertNotIn('nonselectable\x1ftrue', output)
        self.assertFalse(self.preference.exists())

    def test_closing_menu_does_not_interrupt_requested_action(self):
        self.state.rmdir()
        with patch.object(argb, 'sync') as sync:
            theme_menu.worker(self.home, self.state, '10', None)
        sync.assert_called_once()
        self.assertFalse(self.preference.exists())

    def test_menu_launches_one_persistent_window_with_dedicated_buttons(self):
        with patch.object(theme_menu.subprocess, 'run', return_value=subprocess.CompletedProcess([], 1)) as run:
            theme_menu.menu(self.home)
        run.assert_called_once()
        command = run.call_args.args[0]
        self.assertIn('-modes', command)
        self.assertIn('--script', command[command.index('-modes') + 1])
        self.assertIn(str(self.home / '.config/waybar/themes/theme-selector.rasi'), command)
        self.assertIn('!MousePrimary', command)
        self.assertIn('Alt+s', command)
        self.assertNotIn('-dmenu', command)
        config = json.loads((ROOT / 'stow/waybar/.config/waybar/config.jsonc').read_text())[0]
        self.assertIn('on-click-release', config['custom/theme'])

    def test_each_theme_previews_its_accent_with_current_override(self):
        output = self.callback(0)
        rows = [row for row in output.splitlines() if not row.startswith('\0')]
        self.assertEqual(len(rows), len(themes.PRESETS))
        for row, preset in zip(rows, themes.PRESETS):
            accent = '#123456' if preset == 'nord' else themes.palette(preset)['accent']
            self.assertTrue(row.startswith(preset + '\0display\x1f'))
            self.assertIn(f'foreground="{accent}"', row)
        self.assertIn('\0markup-rows\x1ftrue', output)
        self.assertNotIn('Manage', '\n'.join(rows))

    @unittest.skipUnless(shutil.which('stow'), 'GNU Stow is required for deployment integration tests')
    def test_status_works_from_deployed_link_in_alternate_home(self):
        with contextlib.redirect_stdout(io.StringIO()):
            deploy.deploy(self.home, ['waybar'], apply=True)
        service = self.home / '.config/systemd/user' / argb.SERVICE
        self.assertTrue(service.is_symlink())
        self.preference.touch()
        helper = self.home / '.config/waybar/scripts/theme-menu.py'
        result = subprocess.run([sys.executable, str(helper), '--status'],
                                env=dict(os.environ, HOME=str(self.home)),
                                check=True, capture_output=True, text=True)
        status = json.loads(result.stdout)
        self.assertIn('nord', status['tooltip'])
        self.assertNotIn('Automatic ARGB sync', status['tooltip'])
        self.assertEqual(helper.resolve(), HELPER)

    def test_theme_changes_never_sync_even_with_legacy_automatic_flag(self):
        self.preference.touch()
        with patch.object(argb, 'sync') as sync, contextlib.redirect_stdout(io.StringIO()):
            deploy.deploy(self.home, [], theme='dracula')
            sync.assert_not_called()
            deploy.deploy(self.home, [], theme='dracula', apply=True)
            deploy.deploy(self.home, [], theme='nord', apply=True, theme_only=True)
            sync.assert_not_called()
        self.assertEqual(theme_menu.current(self.home)[0], 'nord')


class ARGBTests(unittest.TestCase):
    def test_lenovo_direct_and_motherboard_static_modes(self):
        devices = ("0: Lenovo 5 2021\n  Modes: [Direct] Breathing 'Rainbow Wave' 'Spectrum Cycle'\n"
                   "1: Motherboard\n  Modes: [Static] Breathing\n")
        with patch.object(argb.shutil, 'which', return_value='/usr/bin/openrgb'), \
                patch.object(argb.subprocess, 'run', side_effect=[
                    subprocess.CompletedProcess([], 0, devices, ''),
                    subprocess.CompletedProcess([], 0, '', ''),
                ]) as run:
            argb.apply('#123456')
            self.assertEqual(run.call_args_list[0].args[0], ['openrgb', '--noautoconnect', '--list-detailed'])
            self.assertEqual(run.call_args.args[0], [
                'openrgb', '--noautoconnect', '--device', '0', '--mode', 'Direct', '--color', '123456',
                '--device', '1', '--mode', 'Static', '--color', '123456',
            ])

    def test_direct_is_preferred_over_static(self):
        with patch.object(argb.shutil, 'which', return_value='/usr/bin/openrgb'), \
                patch.object(argb, 'run', side_effect=['0: Device\n  Modes: [Static] Direct\n', '']) as run:
            argb.apply(themes.BASE['accent'])
        self.assertIn('Direct', run.call_args.args[0])

    def test_missing_modes_or_devices_do_not_change_colors(self):
        for devices, message in [('', 'no devices'), ('0: Device\n  Modes: Rainbow\n', 'no Direct or Static'),
                                 ('0: Device\n', 'no Direct or Static')]:
            with self.subTest(devices=devices), \
                    patch.object(argb.shutil, 'which', return_value='/usr/bin/openrgb'), \
                    patch.object(argb, 'run', return_value=devices) as run, \
                    self.assertRaisesRegex(ValueError, message):
                argb.apply(themes.BASE['accent'])
            run.assert_called_once_with(['--list-detailed'], 60)

    def test_shutdown_prefers_off_and_blacks_out_other_supported_devices(self):
        devices = ('0: Motherboard\n  Modes: [Direct] Off\n'
                   '1: Memory\n  Modes: Direct\n'
                   '2: Accessory\n  Modes: Rainbow\n')
        with patch.object(argb.shutil, 'which', return_value='/usr/bin/openrgb'), \
                patch.object(argb, 'run', side_effect=[devices, '']) as run, \
                self.assertRaisesRegex(ValueError, 'Accessory'):
            argb.apply('#000000', off=True)
        self.assertEqual(run.call_args.args, ([
            '--device', '0', '--mode', 'Off',
            '--device', '1', '--mode', 'Direct', '--color', '000000',
        ], 15))

    def test_saved_color_survives_shutdown_and_failed_resync(self):
        with tempfile.TemporaryDirectory() as directory:
            home = Path(directory)
            with patch.object(argb, 'systemctl') as systemctl, patch.object(argb, 'apply') as apply:
                argb.lifecycle(home, 'restore')
                argb.lifecycle(home, 'off')
                apply.assert_not_called()
                argb.sync(home, {'accent': '#123456'})
                path = home / argb.SAVED_ACCENT
                self.assertEqual(path.read_text().strip(), '#123456')
                self.assertEqual([call.args for call in systemctl.call_args_list],
                                 [('enable', '--now'), ('is-active',)])
                argb.lifecycle(home, 'off')
                apply.assert_called_with('#000000', off=True)
                self.assertEqual(path.read_text().strip(), '#123456')
                argb.lifecycle(home, 'restore')
                apply.assert_called_with('#123456')
                apply.side_effect = ValueError('Device access denied')
                with self.assertRaisesRegex(ValueError, 'Device access denied'):
                    argb.sync(home, {'accent': '#abcdef'})
                self.assertEqual(path.read_text().strip(), '#123456')

    def test_command_errors_include_zero_exit_code_errors(self):
        for result, message in [(subprocess.CompletedProcess([], 1, '', 'Device access denied'), 'Device access denied'),
                                (subprocess.CompletedProcess([], 0, "Error: Mode not available", ''), 'not available')]:
            with self.subTest(message=message), patch.object(argb.subprocess, 'run', return_value=result), \
                    self.assertRaisesRegex(ValueError, message):
                argb.run(['--list-detailed'])

    def test_missing_openrgb_has_actionable_error(self):
        with patch.object(argb.shutil, 'which', return_value=None), \
                self.assertRaisesRegex(ValueError, 'Install OpenRGB'):
            argb.apply(themes.BASE['accent'])
