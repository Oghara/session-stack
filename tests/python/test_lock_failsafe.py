"""A lock request must lock the session or report failure, never neither."""
import fcntl
import os
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile
import time
import unittest


PROJECT = Path(__file__).resolve().parents[2]


@unittest.skipIf(os.geteuid() == 0, 'The lock launcher requires a desktop user.')
class LockFailsafeTests(unittest.TestCase):
    """Every client is a stub. Only the launcher and its locking are real."""

    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.runtime = self.root / 'runtime'
        self.bin = self.root / 'bin'
        scripts = self.root / 'scripts'
        config = self.root / 'quickshell/session-stack-lock'
        for path in (self.runtime, self.bin, scripts, config):
            path.mkdir(parents=True)
        for path in ('etc/pam.d', 'etc/security', 'fallback', 'run', 'system'):
            (self.root / path).mkdir(parents=True)
        shutil.copytree(PROJECT / 'system/pam.d', self.root / 'system/pam.d')
        shutil.copytree(PROJECT / 'system/security', self.root / 'system/security')
        shutil.copytree(PROJECT / 'system/pam.d', self.root / 'etc/pam.d', dirs_exist_ok=True)
        shutil.copytree(PROJECT / 'system/security', self.root / 'etc/security',
                        dirs_exist_ok=True)
        (self.root / 'etc/pam.d/hyprlock').write_text(
            'auth include session-stack-lock-password\n')
        shutil.copy2(PROJECT / 'fallback/hyprlock.conf',
                     self.root / 'fallback/hyprlock.conf')
        (self.root / 'system/session-stack-lock-policy').write_text(
            'primary_lock_policy=patched-primary-allowed\n')
        (config / 'shell.qml').write_text('// deployed\n')
        for name in ('session-stack-sleep-monitor.py', 'session-stack-lid-monitor.py'):
            (scripts / name).write_text('#!/bin/true\n')
            (scripts / name).chmod(0o755)
        self.launcher = scripts / 'open-session-lock.sh'
        # Keep the installed PAM policy of the test host out of the result.
        self.launcher.write_text(
            (PROJECT / 'scripts/open-session-lock.sh').read_text()
            .replace('"/etc/pam.d/', f'"{self.root}/etc/pam.d/')
            .replace('=/etc/security/', f'={self.root}/etc/security/'))
        self.launcher.chmod(0o755)
        self.entry = self.root / 'session-stack'
        shutil.copy2(PROJECT / 'session-stack', self.entry)
        self.settings('print("password")')

        self.stub('stat', '''
case "${*: -1}" in
    *session-stack-faillock) echo root:root:755 ;;
    *) echo root:root:644 ;;
esac''')
        self.stub('pacman', 'exit 0')
        self.stub('pgrep', 'exit 1')
        self.stub('hyprctl', self.compositor())
        self.stub('quickshell', self.quickshell('touch "$SESSION_STACK_UNLOCK_MARKER"'))
        self.stub('hyprlock', self.hyprlock('touch "$XDG_RUNTIME_DIR/hyprlock-started"'))
        self.env = {**os.environ, 'PATH': f'{self.bin}:/usr/bin:/bin',
                    'HOME': str(self.root), 'XDG_RUNTIME_DIR': str(self.runtime),
                    'WAYLAND_DISPLAY': 'test', 'HYPRLAND_INSTANCE_SIGNATURE': 'test',
                    'SESSION_STACK_LOCK_CONFIG_DIR': str(config),
                    'SESSION_STACK_LID_MONITOR': str(scripts / 'session-stack-lid-monitor.py')}
        self.env.pop('SESSION_STACK_ENABLED_METHODS', None)

    def stub(self, name, body):
        path = self.bin / name
        path.write_text('#!/bin/bash\n' + body + '\n')
        path.chmod(0o755)

    def settings(self, body):
        (self.root / 'scripts/lock-settings.py').write_text(body + '\n')

    @staticmethod
    def compositor(locked='false', evaluate='''
[[ $2 == *true* ]] && echo 1 > "$XDG_RUNTIME_DIR/restore" || echo 0 > "$XDG_RUNTIME_DIR/restore"''',
                   getoption='''
read -r value 2>/dev/null < "$XDG_RUNTIME_DIR/restore" || value=0
echo "{\\"int\\": $value}"'''):
        return f'''
case "$*" in
    locked) echo {locked} ;;
    eval*) {evaluate} ;;
    *getoption*) {getoption} ;;
esac'''

    @staticmethod
    def quickshell(lock, status=''):
        return f'''
case "$1" in
    --private-check-compat) exit 0 ;;
    ipc) echo "{status}"; exit 0 ;;
esac
touch "$XDG_RUNTIME_DIR/quickshell-started"
{lock}'''

    @staticmethod
    def hyprlock(body, help_output='--no-fade-in\n--config'):
        return f'''
if [[ " $* " == *" --help "* ]]; then
    printf '%b\\n' '{help_output}'
    exit 0
fi
{body}'''

    def lock(self, timeout=12, command=None):
        # Files, not pipes: an orphaned helper must not delay the result.
        with open(self.root / 'output', 'w+') as output:
            process = subprocess.Popen(command or [str(self.launcher), 'lock'], env=self.env,
                                       stdin=subprocess.DEVNULL, stdout=output,
                                       stderr=subprocess.STDOUT, start_new_session=True)
            self.addCleanup(self.stop_group, process.pid)
            try:
                code = process.wait(timeout)
            except subprocess.TimeoutExpired:
                # A hung launcher must not hold its file into the next case.
                self.stop_group(process.pid)
                process.wait()
                output.seek(0)
                self.fail('The launcher did not finish:\n' + output.read())
            output.seek(0)
            return code, output.read()

    @staticmethod
    def stop_group(group):
        try:
            os.killpg(group, signal.SIGKILL)
        except ProcessLookupError:
            pass

    def started(self, client):
        return (self.runtime / f'{client}-started').exists()

    def assert_recovered(self, output):
        self.assertTrue(self.started('hyprlock'), output)
        self.assertFalse(self.started('quickshell'), output)

    def test_healthy_request_uses_quickshell_and_restores_the_option(self):
        code, output = self.lock()
        self.assertEqual(code, 0, output)
        self.assertTrue(self.started('quickshell'), output)
        self.assertFalse(self.started('hyprlock'), output)
        self.assertEqual((self.runtime / 'restore').read_text(), '0\n')
        self.assertEqual(list(self.runtime.glob('session-stack-lock.*')), [])

    def test_unreadable_settings_still_lock(self):
        self.settings('raise SystemExit("lock.local.toml: invalid")')
        for command in ('lock', 'prepare-sleep'):
            with self.subTest(command=command):
                (self.runtime / 'hyprlock-started').unlink(missing_ok=True)
                self.stub('systemd-cat', 'shift\nexec "$@"')
                _code, output = self.lock(command=[str(self.entry), command])
                self.assert_recovered(output)

    def test_check_still_reports_unreadable_settings(self):
        self.settings('raise SystemExit("lock.local.toml: invalid")')
        code, output = self.lock(command=[str(self.entry), 'check'])
        self.assertNotEqual(code, 0)
        self.assertIn('lock.local.toml: invalid', output)
        self.assertFalse(self.started('hyprlock'))

    def test_invalid_method_list_selects_hyprlock(self):
        for methods in ('', 'retina', 'password,', 'password face'):
            with self.subTest(methods=methods):
                (self.runtime / 'hyprlock-started').unlink(missing_ok=True)
                self.env['SESSION_STACK_ENABLED_METHODS'] = methods
                _code, output = self.lock()
                self.assert_recovered(output)
                self.assertIn('No usable authentication methods', output)

    def test_failed_restore_option_selects_hyprlock(self):
        cases = {
            'write fails': self.compositor(evaluate='exit 1'),
            'write is ignored': self.compositor(evaluate=':'),
            'read fails': self.compositor(getoption='exit 1'),
            'read is malformed': self.compositor(getoption='echo "{}"'),
            # Preflight reads the option once; fail on the next read.
            'read fails after preflight': self.compositor(getoption='''
if test -f "$XDG_RUNTIME_DIR/read-once"; then exit 1; fi
touch "$XDG_RUNTIME_DIR/read-once"; echo '{"int": 0}' '''),
        }
        for name, body in cases.items():
            with self.subTest(name):
                (self.runtime / 'hyprlock-started').unlink(missing_ok=True)
                self.stub('hyprctl', body)
                _code, output = self.lock()
                self.assert_recovered(output)

    def test_hung_compositor_queries_select_hyprlock(self):
        cases = {
            'every query': 'exec sleep 60',
            'option write': self.compositor(evaluate='exec sleep 60'),
            'option read': self.compositor(getoption='exec sleep 60'),
        }
        for name, body in cases.items():
            with self.subTest(name):
                (self.runtime / 'hyprlock-started').unlink(missing_ok=True)
                self.stub('hyprctl', body)
                _code, output = self.lock()
                self.assert_recovered(output)

    def test_missing_marker_directory_selects_hyprlock(self):
        self.stub('mktemp', 'exit 1')
        _code, output = self.lock()
        self.assert_recovered(output)

    def test_unusable_runtime_files_select_hyprlock(self):
        launcher_file = self.runtime / 'session-stack-lock-launcher.lock'
        launcher_file.mkdir()
        _code, output = self.lock()
        self.assert_recovered(output)

        marker = self.root / 'hyprlock-without-runtime'
        self.stub('hyprlock', self.hyprlock(f'touch {marker}'))
        self.env['XDG_RUNTIME_DIR'] = str(self.root / 'missing')
        _code, output = self.lock()
        self.assertTrue(marker.exists(), output)

    def test_missing_command_selects_hyprlock(self):
        # Omit flock without depending on which other tools share its directory.
        tools = self.root / 'tools'
        tools.mkdir()
        for name in ('awk', 'bash', 'cat', 'dirname', 'id', 'readlink', 'touch', 'mv',
                     'unlink', 'sleep', 'timeout', 'env'):
            (tools / name).symlink_to(shutil.which(name))
        self.env['PATH'] = f'{self.bin}:{tools}'
        _code, output = self.lock()
        self.assertIn('Required command is missing: flock', output)
        self.assert_recovered(output)

    def test_helper_of_a_crashed_lock_does_not_block_the_next_request(self):
        self.stub('quickshell', self.quickshell('sleep 60 &\nkill -KILL $$'))
        code, output = self.lock()
        self.assertEqual(code, 1, output)
        self.assertTrue(self.started('hyprlock'), output)
        for client in ('quickshell', 'hyprlock'):
            (self.runtime / f'{client}-started').unlink()

        self.stub('quickshell', self.quickshell('touch "$SESSION_STACK_UNLOCK_MARKER"'))
        code, output = self.lock()
        self.assertEqual(code, 0, output)
        self.assertTrue(self.started('quickshell'), output)

    def test_helper_of_hyprlock_does_not_block_the_next_request(self):
        policy = self.root / 'system/session-stack-lock-policy'
        policy.write_text('primary_lock_policy=recovery-only\n')
        self.stub('hyprlock', self.hyprlock(
            'touch "$XDG_RUNTIME_DIR/hyprlock-started"\nsleep 60 &'))
        self.lock()
        (self.runtime / 'hyprlock-started').unlink()
        started = time.monotonic()
        _code, output = self.lock()
        self.assert_recovered(output)
        self.assertNotIn('Another process holds', output)
        self.assertLess(time.monotonic() - started, 3)

    def hold_launcher_file(self):
        holder = open(self.runtime / 'session-stack-lock-launcher.lock', 'w')
        self.addCleanup(holder.close)
        fcntl.flock(holder, fcntl.LOCK_EX)
        return holder

    def test_held_launcher_is_success_only_while_locked(self):
        self.hold_launcher_file()
        self.stub('hyprctl', self.compositor(locked='true'))
        code, output = self.lock(timeout=3)
        self.assertEqual(code, 0, output)
        self.assertIn('already active', output)
        self.assertFalse(self.started('hyprlock'))
        self.assertFalse(self.started('quickshell'))

        self.stub('hyprctl', self.compositor())
        _code, output = self.lock()
        self.assert_recovered(output)
        self.assertNotIn('already active', output)

    def test_held_launcher_reports_failed_recovery(self):
        self.hold_launcher_file()
        self.stub('hyprlock', 'exit 3')
        code, output = self.lock()
        self.assertEqual(code, 3, output)

    def test_request_waits_for_a_launcher_that_is_still_locking(self):
        self.hold_launcher_file()
        self.stub('hyprctl', self.compositor(locked='$(test -f "$XDG_RUNTIME_DIR/locked" '
                                                    '&& echo true || echo false)'))
        locker = subprocess.Popen(['bash', '-c', f'sleep 1; touch {self.runtime}/locked'])
        self.addCleanup(locker.wait)
        code, output = self.lock()
        self.assertEqual(code, 0, output)
        self.assertFalse(self.started('hyprlock'), output)

    def test_request_during_unlock_locks_again(self):
        holder = self.hold_launcher_file()
        process = subprocess.Popen([str(self.launcher), 'lock'], env=self.env,
                                   stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        time.sleep(0.5)
        holder.close()
        output, _ = process.communicate(timeout=8)
        self.assertEqual(process.returncode, 0, output)
        self.assertTrue(self.started('quickshell'), output)

    def test_lock_that_outlives_its_launcher_is_not_replaced(self):
        self.stub('hyprctl', self.compositor(locked='true'))
        self.stub('quickshell', self.quickshell(':', status='secure'))
        code, output = self.lock()
        self.assertEqual(code, 0, output)
        self.assertIn('already owns', output)
        self.assertFalse(self.started('hyprlock'))
        self.assertFalse(self.started('quickshell'))

    def test_dead_lock_client_is_replaced_while_compositor_stays_locked(self):
        self.stub('hyprctl', self.compositor(locked='true'))
        code, output = self.lock()
        self.assertEqual(code, 0, output)
        self.assertTrue(self.started('quickshell'), output)

    def test_check_validates_hyprlock_recovery_under_both_backends(self):
        for policy, expected in (
            ('patched-primary-allowed', 'quickshell'),
            ('recovery-only', 'managed-hyprlock'),
        ):
            with self.subTest(policy=policy):
                (self.root / 'system/session-stack-lock-policy').write_text(
                    f'primary_lock_policy={policy}\n')
                code, output = self.lock(command=[str(self.launcher), '--check'])
                self.assertEqual(code, 0, output)
                self.assertIn(f'backend: {expected}', output)

    def test_check_rejects_missing_hyprlock_config(self):
        (self.root / 'fallback/hyprlock.conf').unlink()
        for policy in ('patched-primary-allowed', 'recovery-only'):
            with self.subTest(policy=policy):
                (self.root / 'system/session-stack-lock-policy').write_text(
                    f'primary_lock_policy={policy}\n')
                code, output = self.lock(command=[str(self.launcher), '--check'])
                self.assertNotEqual(code, 0, output)
                self.assertIn('Hyprlock recovery configuration is missing or unreadable', output)

    def test_check_rejects_unsupported_or_hung_hyprlock_flags(self):
        cases = {
            'missing no-fade-in': self.hyprlock(':', help_output='--config'),
            'missing config': self.hyprlock(':', help_output='--no-fade-in'),
            'rejects flags': 'echo "Invalid argument" >&2; exit 1',
            'hung help probe': 'exec sleep 60',
        }
        for name, body in cases.items():
            with self.subTest(name):
                self.stub('hyprlock', body)
                code, output = self.lock(timeout=6, command=[str(self.launcher), '--check'])
                self.assertNotEqual(code, 0, output)
                self.assertIn('Hyprlock recovery flag check failed', output)

    def test_check_validates_hyprlock_pam_and_warns_on_pacnew(self):
        pam_file = self.root / 'etc/pam.d/hyprlock'
        pacnew_file = self.root / 'etc/pam.d/hyprlock.pacnew'
        pacnew_file.write_text('auth include system-auth\n')
        code, output = self.lock(command=[str(self.launcher), '--check'])
        self.assertEqual(code, 0, output)
        self.assertIn('Warning: pending Hyprlock PAM pacnew file exists', output)
        pacnew_file.unlink()

        for name, content in (
            ('missing', None),
            ('commented out', '# auth include session-stack-lock-password\n'),
            ('overwritten by upstream', 'auth include system-auth\n'),
            ('prefix mismatch', 'auth include session-stack-lock-password-other\n'),
        ):
            with self.subTest(name):
                if content is None:
                    pam_file.unlink(missing_ok=True)
                else:
                    pam_file.write_text(content)
                code, output = self.lock(command=[str(self.launcher), '--check'])
                self.assertNotEqual(code, 0, output)
                self.assertIn('Hyprlock PAM service', output)

    def test_quickshell_lock_warns_without_abandoning_healthy_primary(self):
        (self.root / 'etc/pam.d/hyprlock').write_text('auth include system-auth\n')
        code, output = self.lock()
        self.assertEqual(code, 0, output)
        self.assertTrue(self.started('quickshell'), output)
        self.assertFalse(self.started('hyprlock'), output)
        self.assertIn('Warning: Hyprlock recovery preflight failed', output)

    def test_recovery_degrades_gracefully_on_flag_or_config_drift(self):
        (self.root / 'system/session-stack-lock-policy').write_text(
            'primary_lock_policy=recovery-only\n')
        args_file = self.runtime / 'hyprlock-args'
        self.stub('hyprlock', f'''
if [[ " $* " == *" --help "* ]]; then
    if [[ " $* " == *" --no-fade-in "* ]]; then
        echo "Invalid argument: --no-fade-in" >&2
        exit 1
    fi
    printf '%s\\n' --config
    exit 0
fi
printf '%s\\n' "$*" > "{args_file}"
touch "$XDG_RUNTIME_DIR/hyprlock-started"
''')
        code, output = self.lock()
        self.assertEqual(code, 0, output)
        self.assert_recovered(output)
        self.assertIn('rejected --no-fade-in', output)
        self.assertEqual(args_file.read_text().strip(),
                         f'--config {self.root}/fallback/hyprlock.conf')

        (self.runtime / 'hyprlock-started').unlink()
        (self.root / 'fallback/hyprlock.conf').unlink()
        self.stub('hyprlock', self.hyprlock(
            f'printf "%s\\n" "$*" > "{args_file}"\ntouch "$XDG_RUNTIME_DIR/hyprlock-started"'))
        code, output = self.lock()
        self.assertEqual(code, 0, output)
        self.assert_recovered(output)
        self.assertIn('without --config', output)
        self.assertEqual(args_file.read_text().strip(), '--no-fade-in')

    def test_fast_nonzero_hyprlock_exit_clears_markers_and_logs_reason(self):
        (self.root / 'system/session-stack-lock-policy').write_text(
            'primary_lock_policy=recovery-only\n')
        stale_marker = self.runtime / 'session-stack-hyprlock.owner'
        stale_marker.write_text('999999 12345\n')
        self.stub('hyprlock', self.hyprlock('exit 1'))

        code, output = self.lock()
        self.assertEqual(code, 1, output)
        self.assertIn('Hyprlock recovery exited immediately with status 1', output)
        self.assertEqual(list(self.runtime.glob('session-stack-hyprlock.owner*')), [])

        # Also cover fast Hyprlock failure after QuickShell crashes without unlock marker.
        (self.root / 'system/session-stack-lock-policy').write_text(
            'primary_lock_policy=patched-primary-allowed\n')
        stale_marker.write_text('999999 12345\n')
        self.stub('quickshell', self.quickshell('exit 2'))
        code, output = self.lock()
        self.assertEqual(code, 1, output)
        self.assertIn('Hyprlock recovery exited immediately with status 1', output)
        self.assertEqual(output.count('Hyprlock recovery exited immediately with status 1'), 1)
        self.assertEqual(list(self.runtime.glob('session-stack-hyprlock.owner*')), [])

    def test_recovery_drops_rejected_flag_without_config(self):
        (self.root / 'system/session-stack-lock-policy').write_text(
            'primary_lock_policy=recovery-only\n')
        (self.root / 'fallback/hyprlock.conf').unlink()
        args_file = self.runtime / 'hyprlock-args'
        self.stub('hyprlock', f'''
if [[ " $* " == *" --help "* ]]; then
    [[ " $* " != *" --no-fade-in "* ]] || exit 1
    exit 0
fi
printf '%s\\n' "$*" > "{args_file}"
touch "$XDG_RUNTIME_DIR/hyprlock-started"
''')
        code, output = self.lock()
        self.assertEqual(code, 0, output)
        self.assert_recovered(output)
        self.assertIn('rejected --no-fade-in', output)
        self.assertEqual(args_file.read_text(), '\n')

    def test_stopped_launcher_keeps_marker_of_running_hyprlock(self):
        self.stub('quickshell', self.quickshell('exit 2'))
        self.stub('hyprlock', self.hyprlock('''
trap 'kill "$child"; exit 0' TERM
touch "$XDG_RUNTIME_DIR/hyprlock-started"
sleep 60 &
child=$!
wait "$child"'''))
        marker = self.runtime / 'session-stack-hyprlock.owner'
        with open(self.root / 'output', 'w+') as output:
            process = subprocess.Popen([str(self.launcher), 'lock'], env=self.env,
                                       stdin=subprocess.DEVNULL, stdout=output,
                                       stderr=subprocess.STDOUT, start_new_session=True)
            self.addCleanup(self.stop_group, process.pid)
            deadline = time.monotonic() + 5
            while not marker.exists() and time.monotonic() < deadline:
                time.sleep(0.05)
            self.assertTrue(marker.exists())
            hyprlock_pid = int(marker.read_text().split()[0])
            process.send_signal(signal.SIGTERM)
            process.wait(5)
            output.seek(0)
            log = output.read()
        self.assertTrue(Path(f'/proc/{hyprlock_pid}').exists(), log)
        self.assertTrue(marker.exists(), log)
        os.kill(hyprlock_pid, signal.SIGTERM)


if __name__ == '__main__':
    unittest.main()
