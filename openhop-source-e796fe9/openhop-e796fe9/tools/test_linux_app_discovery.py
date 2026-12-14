"""Linux application-menu and Gear Lever discovery (no desktop session needed)."""
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'src'))
import ouc_common as common


@unittest.skipUnless(sys.platform.startswith('linux'), 'Linux discovery')
class DiscoveryTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        self.env = patch.dict(os.environ, {
            'XDG_DATA_HOME': str(self.home / 'data'),
            'XDG_DATA_DIRS': str(self.home / 'system'),
        })
        self.env.start()
        self.addCleanup(self.env.stop)
        self.home_patch = patch.object(Path, 'home', return_value=self.home)
        self.home_patch.start()
        self.addCleanup(self.home_patch.stop)

    def appimage(self):
        app = self.home / 'AppImages' / 'OpenCode 1.2.AppImage'
        app.parent.mkdir(exist_ok=True)
        app.touch()
        app.chmod(0o755)
        return app

    def entry(self, text, name='gearlever-opencode.desktop'):
        path = self.home / 'data/applications' / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text('[Desktop Entry]\nType=Application\nName=OpenCode\n' + text)
        return path

    def test_gearlever_entry_with_spaces(self):
        app = self.appimage()
        entry = self.entry(f'Exec="{app}" --some-option %U\n')
        self.assertEqual(common._linux_opencode_menu_entry(), str(entry))
        self.assertEqual(common.desktop_launch_command(str(entry)), [str(app), '--some-option'])

    def test_hidden_and_stale_entries_ignored(self):
        self.entry('Hidden=true\nExec=/bin/true\n', 'opencode-hidden.desktop')
        self.entry('Exec=/missing/opencode\n', 'opencode-stale.desktop')
        self.assertIsNone(common._linux_opencode_menu_entry())

    def test_flatpak_arguments_preserved(self):
        entry = self.entry('Exec=/usr/bin/flatpak run --command=opencode ai.opencode.desktop %U\n')
        with patch.object(common.shutil, 'which', return_value='/usr/bin/flatpak'):
            self.assertEqual(common.desktop_launch_command(str(entry)),
                             ['/usr/bin/flatpak', 'run', '--command=opencode', 'ai.opencode.desktop'])

    def test_gearlever_appimages_fallback(self):
        app = self.appimage()
        with patch('psutil.process_iter', return_value=[]), patch.object(common.shutil, 'which', return_value=None):
            self.assertEqual(common._find_opencode_desktop_linux(), str(app))

    def test_regular_executable_unchanged(self):
        self.assertEqual(common.desktop_launch_command('/opt/OpenCode/OpenCode'), ['/opt/OpenCode/OpenCode'])


if __name__ == '__main__':
    unittest.main()
