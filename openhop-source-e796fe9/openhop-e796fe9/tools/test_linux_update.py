"""Exercise update.sh using fake git, installer and systemctl commands."""
import os
from pathlib import Path
import pty
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / 'update.sh'


class UpdateTests(unittest.TestCase):
    def run_update(self, dirty=False, pull_fails=False):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            log = root / 'calls'
            commands = {
                'uname': 'echo Linux',
                'id': 'echo 1000',
                'pgrep': 'echo "pgrep $*" >> "$CALLS"; exit 1',
                'git': '''echo "git $*" >> "$CALLS"
case "$*" in
  'rev-parse --show-toplevel') echo /fake/repo ;;
  'symbolic-ref --quiet --short HEAD') echo feature ;;
  *'status --porcelain') [ "$DIRTY" = 0 ] || echo ' M file' ;;
  'config --get branch.feature.remote') echo origin ;;
  'config --get branch.feature.merge') echo refs/heads/feature ;;
  'ls-remote --exit-code --heads origin feature') exit 0 ;;
  'pull --ff-only origin refs/heads/feature') exit "$PULL_FAILS" ;;
esac
exit 0''',
                'systemctl': '''echo "systemctl $*" >> "$CALLS"
case "$*" in
  '--user is-active --quiet openhop-guard.service') exit 3 ;;
esac''',
                'bash': 'echo "installer $*" >> "$CALLS"',
            }
            for name, content in commands.items():
                f = root / name
                f.write_text('#!/bin/sh\n' + content + '\n')
                f.chmod(0o755)
            env = dict(os.environ, PATH=f'{root}:/usr/bin:/bin', CALLS=str(log),
                       DIRTY=str(int(dirty)), PULL_FAILS=str(int(pull_fails)),
                       XDG_DATA_HOME=str(root / 'xdg'))
            master, slave = pty.openpty()
            try:
                proc = subprocess.Popen(['/bin/bash', str(SCRIPT)], stdin=slave,
                                        stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env)
                os.close(slave)
                os.write(master, b'y\n')
                stdout, stderr = proc.communicate(timeout=10)
            finally:
                os.close(master)
            return proc.returncode, log.read_text(), stdout.decode() + stderr.decode()

    def test_update_kills_stale_app_and_restarts_only_active_services(self):
        rc, log, out = self.run_update()
        self.assertEqual(rc, 0, out)
        self.assertIn('git pull --ff-only origin refs/heads/feature', log)
        self.assertIn('pgrep -f openhop_app', log)
        self.assertIn('systemctl --user stop openhop-keeper.service', log)
        self.assertIn('systemctl --user start openhop-keeper.service', log)
        self.assertNotIn('start openhop-guard.service', log)
        self.assertIn('installer ', log)

    def test_dirty_checkout_is_not_touched(self):
        rc, log, _ = self.run_update(dirty=True)
        self.assertNotEqual(rc, 0)
        self.assertNotIn('git pull', log)
        self.assertNotIn('installer ', log)

    def test_pull_failure_does_not_stop_services(self):
        rc, log, _ = self.run_update(pull_fails=True)
        self.assertNotEqual(rc, 0)
        self.assertNotIn('systemctl ', log)
        self.assertNotIn('installer ', log)


if __name__ == '__main__':
    unittest.main()
