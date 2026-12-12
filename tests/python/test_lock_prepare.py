"""Exercise the real launcher with fake compositor and lock processes."""
import os
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile
import time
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
        self.launcher.write_text(
            LAUNCHER.read_text()
            .replace('"/etc/pam.d/', f'"{self.root}/etc/pam.d/')
            .replace('=/etc/security/', f'={self.root}/etc/security/'))
        self.launcher.chmod(0o755)
        for path in ('etc/pam.d', 'fallback', 'system'):
            (self.root / path).mkdir(parents=True)
        (self.root / 'etc/pam.d/hyprlock').write_text(
            'auth include session-stack-lock-password\n')
        shutil.copy2(LAUNCHER.parents[1] / 'fallback/hyprlock.conf',
                     self.root / 'fallback/hyprlock.conf')
        (self.root / 'system/session-stack-lock-policy').write_text(
            'primary_lock_policy=recovery-only\n')
        self.bin = self.root / 'bin'
        self.bin.mkdir()
        self.stub('pgrep', 'exit 1')
        self.stub('hyprlock', self.hyprlock(
            'echo $$ > "$XDG_RUNTIME_DIR/lock-pid"\nexec sleep 60'))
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

    @staticmethod
    def hyprlock(body, help_output='--no-fade-in\n--config'):
        return f'''
if [[ " $* " == *" --help "* ]]; then
    printf '%b\\n' '{help_output}'
    exit 0
fi
{body}'''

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

    def test_failed_preparation_clears_the_sleep_pause(self):
        self.stub('pgrep', 'exit 0')
        self.stub('hyprctl', 'echo true')
        self.stub('quickshell', '''
case "${*: -1}" in
    status) echo secure ;;
    prepareForSleep) touch "$XDG_RUNTIME_DIR/paused"; echo stopping ;;
    retryBiometrics) rm -f "$XDG_RUNTIME_DIR/paused"; echo retrying ;;
esac
''')
        code, stdout, stderr = self.prepare(timeout=12)
        self.assertEqual(code, 1, stdout + stderr)
        self.assertFalse((self.root / 'paused').exists())

    def test_public_resume_uses_checkout_path_without_hardware_detection(self):
        entry = self.root / 'session-stack'
        shutil.copy2(LAUNCHER.parents[1] / 'session-stack', entry)
        # Deliberately omit lock-settings.py: resume must not probe biometrics.
        self.stub('quickshell', '''
[[ $1 == ipc && $3 == --path ]] || exit 2
printf '%s' "$4" > "$XDG_RUNTIME_DIR/resume-path"
[[ ${*: -1} == retryBiometrics ]] && echo retrying
''')
        result = subprocess.run([str(entry), 'resume'], env=self.env,
                                capture_output=True, text=True, timeout=6)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual((self.root / 'resume-path').read_text(),
                         str(self.root / 'quickshell/session-stack-lock'))

    def test_resume_does_not_accept_an_unresponsive_client(self):
        self.stub('quickshell', 'exit 1')
        result = subprocess.run([str(self.launcher), '--resume'], env=self.env,
                                capture_output=True, text=True, timeout=6)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn('Could not resume authentication', result.stderr)

    def test_backend_requires_capability_and_compatible_executable(self):
        policy = self.root / 'system/session-stack-lock-policy'
        policy.write_text('primary_lock_policy=patched-primary-allowed\n')
        for capability, compatibility, expected in (
            (0, 0, 'quickshell'), (0, 1, 'managed-hyprlock'),
            (1, 0, 'managed-hyprlock'), (0, 127, 'managed-hyprlock'),
        ):
            with self.subTest(capability=capability, compatibility=compatibility):
                self.stub('pacman', f'exit {capability}')
                self.stub('quickshell', f'[[ $1 == --private-check-compat ]] || exit 2\nexit {compatibility}')
                result = subprocess.run([str(self.launcher), '--print-backend'],
                                        env=self.env, capture_output=True, text=True, timeout=3)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(result.stdout.strip(), expected)
                if capability == 0 and compatibility != 0:
                    self.assertIn('Qt compatibility check failed', result.stderr)

    def test_hung_compatibility_probe_falls_back_before_launch(self):
        (self.root / 'system/session-stack-lock-policy').write_text(
            'primary_lock_policy=patched-primary-allowed\n')
        self.stub('pacman', 'exit 0')
        self.stub('quickshell', '''
if [[ $1 == --private-check-compat ]]; then exec sleep 60; fi
touch "$XDG_RUNTIME_DIR/unsafe-launch"
''')
        self.stub('hyprlock', self.hyprlock('touch "$XDG_RUNTIME_DIR/recovery-launched"'))
        result = subprocess.run([str(self.launcher), 'lock'], env=self.env,
                                capture_output=True, text=True, timeout=4)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertTrue((self.root / 'recovery-launched').exists())
        self.assertFalse((self.root / 'unsafe-launch').exists())

    def test_prepare_sleep_fails_fast_on_immediate_hyprlock_exit(self):
        journal = self.root / 'journal.log'
        self.stub('hyprctl', 'echo false')
        self.stub('quickshell', 'exit 1')
        self.stub('hyprlock', self.hyprlock('exit 1'))
        self.stub('systemd-cat', f'''
[[ $1 == --identifier=session-stack-lock ]] || exit 2
shift
exec "$@" >>"{journal}" 2>&1
''')
        (self.root / 'session-stack-hyprlock.owner').write_text('999999 12345\n')

        started = time.monotonic()
        code, stdout, stderr = self.prepare(timeout=10)
        elapsed = time.monotonic() - started

        self.assertEqual(code, 1, stdout + stderr)
        self.assertLess(elapsed, 4.0, 'Expected fast failure instead of full sleep budget')
        self.assertIn('Lock launcher exited with status 1 before securing the session', stderr)
        self.assertIn('journalctl -t session-stack-lock', stderr)
        self.assertIn('Hyprlock recovery exited immediately with status 1', journal.read_text())
        self.assertEqual(list(self.root.glob('session-stack-hyprlock.owner*')), [])


if __name__ == '__main__':
    unittest.main()
