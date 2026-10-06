"""Exercise the real launcher with fake compositor and lock processes."""
import os
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile
import unittest


LAUNCHER = Path(__file__).resolve().parents[2] / 'scripts/open-session-lock.sh'


@unittest.skipIf(os.geteuid() == 0, 'The lock launcher requires a desktop user.')
class LockPreparationTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        scripts = self.root / 'scripts'
        scripts.mkdir()
        self.launcher = scripts / LAUNCHER.name
        shutil.copy2(LAUNCHER, self.launcher)
        system = self.root / 'system'
        system.mkdir()
        (system / 'session-stack-lock-policy').write_text('primary_lock_policy=recovery-only\n')
        self.bin = self.root / 'bin'
        self.bin.mkdir()
        self.stub('pgrep', 'exit 1')
        self.stub('hyprlock', 'echo $$ > "$XDG_RUNTIME_DIR/lock-pid"\nexec sleep 60')
        self.stub('systemd-cat', '''
[[ $1 == --identifier=session-stack-lock ]] || exit 2
shift
exec "$@"
''')
        self.stub('hyprctl', 'test -f "$XDG_RUNTIME_DIR/lock-pid" && echo true || echo false')
        self.stub('quickshell', '''
if test -f "$XDG_RUNTIME_DIR/lock-pid"; then
    case "${*: -1}" in
        status) echo secure ;;
        prepareForSleep) echo paused ;;
    esac
fi
''')
        self.env = {**os.environ, 'PATH': f'{self.bin}:/usr/bin:/bin',
                    'XDG_RUNTIME_DIR': str(self.root), 'HOME': str(self.root)}

    def stub(self, name, body):
        path = self.bin / name
        path.write_text('#!/bin/bash\n' + body + '\n')
        path.chmod(0o755)

    def prepare(self, timeout):
        process = subprocess.Popen([str(self.launcher), '--prepare-sleep'],
                                   env=self.env, stdout=subprocess.PIPE,
                                   stderr=subprocess.PIPE, text=True,
                                   start_new_session=True)
        try:
            # Captured output must reach EOF before the lock client exits.
            stdout, stderr = process.communicate(timeout=timeout)
            lock_pid_file = self.root / 'lock-pid'
            if lock_pid_file.exists():
                os.kill(int(lock_pid_file.read_text()), 0)
            return process.returncode, stdout, stderr
        finally:
            try:
                os.killpg(process.pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
            process.communicate(timeout=3)

    def test_preparation_returns_while_lock_keeps_running(self):
        code, stdout, stderr = self.prepare(timeout=3)
        self.assertEqual(code, 0, stderr)
        self.assertIn('paused biometrics', stdout)
        self.assertTrue((self.root / 'lock-pid').exists())

    def test_unsecured_compositor_never_reports_ready(self):
        self.stub('hyprctl', 'echo false')
        self.stub('quickshell', 'exit 1')
        code, stdout, stderr = self.prepare(timeout=12)
        self.assertEqual(code, 1, stdout + stderr)
        self.assertIn('No lock client reported both', stderr)

    def test_quickshell_must_acknowledge_biometric_shutdown(self):
        # An existing lock has no managed-Hyprlock marker, so QuickShell must
        # acknowledge its own workers. Compositor security alone is not enough.
        self.stub('pgrep', 'exit 0')
        self.stub('hyprctl', 'echo true')
        self.stub('quickshell', '''
case "${*: -1}" in
    status) echo secure ;;
    prepareForSleep) echo stopping ;;
esac
''')
        code, stdout, stderr = self.prepare(timeout=12)
        self.assertEqual(code, 1, stdout + stderr)
        self.assertIn('No lock client reported both', stderr)


if __name__ == '__main__':
    unittest.main()
