"""Offline Linux desktop wiring regressions. Run with unittest."""
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'src'))
with patch.object(sys, 'argv', ['test', '--doctor']):
    import openhop_app as app
import ouc_common
import ouc_linux


@unittest.skipUnless(sys.platform.startswith('linux'), 'Linux integration wiring')
class LinuxDesktopTests(unittest.TestCase):
    def test_no_windows_process_flags(self):
        self.assertEqual(ouc_common.CREATE_NO_WINDOW, 0)
        self.assertEqual(app.DETACHED_PROCESS, 0)

    def test_webview2_not_required(self):
        self.assertTrue(app._is_webview2_available())

    def test_mutex_uses_posix_backend(self):
        with patch.object(app, 'is_mutex_held', return_value=True) as held:
            self.assertTrue(app._is_mutex_held('test'))
            held.assert_called_once_with('test')

    def test_path_uses_linux_helper(self):
        with patch.object(ouc_linux, 'update_shell_path', return_value=True) as update:
            self.assertTrue(app._update_user_path(True))
            update.assert_called_once_with(True)

    def test_task_status_uses_systemd(self):
        with patch.object(ouc_linux, 'unit_enabled', return_value=True) as enabled:
            self.assertTrue(app._task_exists(app.TASK_KEEPER))
            enabled.assert_called_once_with('keeper')

    def test_worker_launch_uses_systemd(self):
        with patch.object(app, '_is_mutex_held', side_effect=[False, True]), \
             patch.object(app, '_deploy_scripts_and_shims'), \
             patch.object(ouc_linux, 'systemd_available', return_value=True), \
             patch.object(ouc_linux, 'write_units', return_value=True), \
             patch.object(ouc_linux, 'start_unit', return_value=True) as start:
            app._worker_start_until.clear()
            self.assertEqual(app._launch_worker('keeper', 1), (True, 'systemd user service'))
            start.assert_called_once_with('keeper')


if __name__ == '__main__':
    unittest.main()
