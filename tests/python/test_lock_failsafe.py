"""A lock request must lock the session or report failure, never neither."""
import fcntl
import os
import pwd
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile
import time
import unittest

from launcher_fixture import LauncherFixture, PROJECT


@unittest.skipIf(os.geteuid() == 0, 'The lock launcher requires a desktop user.')
class LockFailsafeTests(LauncherFixture, unittest.TestCase):
    """Every client is a stub. Only the launcher and its locking are real."""

    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        root = Path(directory.name)
        self.install_launcher(root, root / 'bin')
        self.set_policy('patched-primary-allowed')
        self.runtime = root / 'runtime'
        scripts = root / 'scripts'
        config = root / 'quickshell/session-stack-lock'
        for path in (self.runtime, config, root / 'run'):
            path.mkdir(parents=True)
        for name in ('pam.d', 'security'):
            shutil.copytree(PROJECT / 'system' / name, root / 'system' / name)
            shutil.copytree(PROJECT / 'system' / name, root / 'etc' / name, dirs_exist_ok=True)
        (config / 'shell.qml').write_text('// deployed\n')
        for name in ('session-stack-sleep-monitor.py', 'session-stack-lid-monitor.py'):
            (scripts / name).write_text('#!/bin/true\n')
            (scripts / name).chmod(0o755)
        self.entry = self.root / 'session-stack'
        shutil.copy2(PROJECT / 'session-stack', self.entry)
        self.settings('print("password")')

        self.tally = root / 'run/session-stack-faillock' / pwd.getpwuid(os.getuid()).pw_name
        self.tally.parent.mkdir()
        self.tally.touch()
        self.stub('stat', '''
case "${*: -1}" in
    *session-stack-faillock/*) echo "${TALLY_STAT:-$EUID:0:660}" ;;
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

    def test_tally_must_be_present_and_regular(self):
        self.tally.unlink()
        for case in ('missing', 'symlink'):
            if case == 'symlink':
                self.tally.symlink_to(self.entry)
            code, output = self.lock(command=[self.launcher, '--check'])
            self.assertNotEqual(code, 0)
            self.assertIn('password tally', output)

    def test_tally_rejects_bad_owner_mode_or_missing_write_access(self):
        for attributes in ('0:0:660', f'{os.getuid()}:0:666', f'{os.getuid()}:0:660'):
            with self.subTest(attributes=attributes):
                self.env['TALLY_STAT'] = attributes
                if attributes == f'{os.getuid()}:0:660':
                    self.tally.chmod(0o400)
                code, output = self.lock(command=[self.launcher, '--check'])
                self.assertNotEqual(code, 0)
                self.assertIn('password tally', output)

    def test_foreign_launcher_and_hyprlock_do_not_block_primary(self):
        self.hold_launcher_file()
        self.env['HYPRLAND_INSTANCE_SIGNATURE'] = 'other'
        self.stub('pgrep', 'exit 0')
        code, output = self.lock(timeout=3)
        self.assertEqual(code, 0, output)
        self.assertTrue(self.started('quickshell'))

    def test_managed_hyprlock_requires_local_confirmation(self):
        self.stub('hyprlock', 'touch "$XDG_RUNTIME_DIR/ready"; sleep 30')
        client = subprocess.Popen([self.bin / 'hyprlock'], env=self.env, start_new_session=True)
        self.addCleanup(client.wait)
        self.addCleanup(self.stop_group, client.pid)
        deadline = time.monotonic() + 3
        while not (self.runtime / 'ready').exists():
            self.assertLess(time.monotonic(), deadline)
            time.sleep(.02)
        start = Path(f'/proc/{client.pid}/stat').read_text().split()[21]
        (self.runtime / 'session-stack-test-hyprlock.owner').write_text(f'{client.pid} {start}\n')
        self.stub('pgrep', 'exit 0')
        self.hold_launcher_file()
        code, output = self.lock()
        self.assertNotEqual(code, 0, output)
        self.assertIn('without compositor confirmation', output)
        self.stub('hyprctl', self.compositor(locked='true'))
        code, output = self.lock()
        self.assertEqual(code, 0, output)

    def test_queued_request_skips_enrollment_probe(self):
        self.hold_launcher_file()
        self.stub('hyprctl', self.compositor(locked='true'))
        self.settings(f'open("{self.runtime}/probed", "w").close()')
        code, output = self.lock(command=[self.entry, 'lock'])
        self.assertEqual(code, 0, output)
        self.assertFalse((self.runtime / 'probed').exists())

    def test_partial_component_list_selects_recovery(self):
        self.stub('find', r"printf 'shell.qml\0'; exit 1")
        _, output = self.lock()
        self.assert_recovered(output)

    def test_missing_module_listing_selects_recovery(self):
        source = self.root / 'quickshell/session-stack-lock'
        config = self.root / 'alias'
        shutil.copytree(source, config)
        (source / 'common').mkdir()
        (source / 'common/qmldir').write_text('SessionSurface SessionSurface.qml\n')
        self.env['SESSION_STACK_LOCK_CONFIG_DIR'] = str(config)
        _, output = self.lock()
        self.assert_recovered(output)
        self.assertIn('common/qmldir', output)

    def test_separate_qml_copy_still_checked(self):
        config = self.root / 'alias'
        config.mkdir()
        (config / 'shell.qml').write_text('// stale')
        self.env['SESSION_STACK_LOCK_CONFIG_DIR'] = str(config)
        _, output = self.lock()
        self.assert_recovered(output)
        self.assertIn('component is stale', output)

    def test_healthy_request_uses_quickshell_and_restores_the_option(self):
        self.stub('hyprctl', 'echo "$*" >> "$XDG_RUNTIME_DIR/queries"\n' + self.compositor())
        code, output = self.lock()
        self.assertEqual(code, 0, output)
        self.assertTrue(self.started('quickshell'), output)
        self.assertFalse(self.started('hyprlock'), output)
        # Read the original once, then verify the enable and restore writes.
        self.assertEqual((self.runtime / 'queries').read_text().count('getoption'), 3)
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

    def test_check_reports_invalid_restore_option_without_launching(self):
        self.stub('hyprctl', self.compositor(getoption="""echo '{"int":2}'"""))
        code, output = self.lock(command=[self.launcher, '--check'])
        self.assertNotEqual(code, 0)
        self.assertIn('Could not read misc:allow_session_lock_restore', output)
        self.assertFalse(self.started('hyprlock'))
        self.assertFalse(self.started('quickshell'))

    def test_failed_restore_option_selects_hyprlock(self):
        cases = {
            'write fails': self.compositor(evaluate='exit 1'),
            'write is ignored': self.compositor(evaluate=':'),
            'read fails': self.compositor(getoption='exit 1'),
            'read is malformed': self.compositor(getoption='echo "{}"'),
            'invalid boolean': self.compositor(getoption="""echo '{"bool":"false"}'"""),
            'invalid integer': self.compositor(getoption="""echo '{"int":"0"}'"""),
            'verification exits nonzero': self.compositor(getoption="""
if [[ -f $XDG_RUNTIME_DIR/restore ]]; then echo '{"int":1}'; exit 1; fi
echo '{"int":0}'"""),
            'read fails after write': self.compositor(getoption="""
[[ ! -f $XDG_RUNTIME_DIR/restore ]] || exit 1
echo '{"int":0}'"""),
        }
        for name, body in cases.items():
            with self.subTest(name):
                for marker in ('restore', 'hyprlock-started', 'quickshell-started'):
                    (self.runtime / marker).unlink(missing_ok=True)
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
        launcher_file = self.runtime / 'session-stack-test-lock-launcher.lock'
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
        self.set_policy('recovery-only')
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
        holder = open(self.runtime / 'session-stack-test-lock-launcher.lock', 'w')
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

    def wait_behind_held_launcher(self):
        """Queue a request behind a held launcher, on a clock the test owns.

        The monotonic clock stops during suspend and the wall clock does not,
        so a fixed clock file while real time passes stands in for suspend.
        """
        self.hold_launcher_file()
        clock = '${BASH_MONOSECONDS:-$SECONDS}'
        source = self.launcher.read_text()
        self.assertEqual(source.count(clock), 6)
        self.launcher.write_text(source.replace(clock, '$(<"$XDG_RUNTIME_DIR/clock")'))
        self.set_clock(100)
        self.stub('hyprctl', self.compositor(
            locked='$(touch "$XDG_RUNTIME_DIR/polled"; test -f "$XDG_RUNTIME_DIR/locked" '
                   '&& echo true || echo false)'))
        output = open(self.root / 'output', 'w+')
        self.addCleanup(output.close)
        process = subprocess.Popen([str(self.launcher), 'lock'], env=self.env,
                                   stdin=subprocess.DEVNULL, stdout=output,
                                   stderr=subprocess.STDOUT, start_new_session=True)
        self.addCleanup(process.wait)
        self.addCleanup(self.stop_group, process.pid)
        deadline = time.monotonic() + 5
        while not (self.runtime / 'polled').exists():
            self.assertLess(time.monotonic(), deadline, 'The request never polled.')
            time.sleep(0.05)
        return process, output

    def set_clock(self, seconds):
        # Replace, never truncate: the launcher may read the file mid-write.
        pending = self.runtime / 'clock.new'
        pending.write_text(f'{seconds}\n')
        pending.replace(self.runtime / 'clock')

    def finish(self, process, output):
        try:
            code = process.wait(8)
        except subprocess.TimeoutExpired:
            output.seek(0)
            self.fail('The launcher did not finish:\n' + output.read())
        output.seek(0)
        return code, output.read()

    def test_suspend_while_waiting_does_not_spend_the_wait(self):
        # A lid close queues a request behind the launcher that is locking for
        # sleep, then the laptop sleeps past the whole wait.
        process, output = self.wait_behind_held_launcher()
        time.sleep(5)
        self.assertIsNone(process.poll())
        # The compositor answers late after resume, as it did on the laptop.
        self.set_clock(103)
        time.sleep(0.5)
        (self.runtime / 'locked').touch()
        code, result = self.finish(process, output)
        self.assertEqual(code, 0, result)
        self.assertIn('already active', result)
        self.assertFalse(self.started('hyprlock'), result)

    def test_awake_wait_still_recovers_from_an_unlocked_compositor(self):
        process, output = self.wait_behind_held_launcher()
        time.sleep(0.5)
        self.assertIsNone(process.poll())
        self.set_clock(104)
        code, result = self.finish(process, output)
        self.assertEqual(code, 0, result)
        self.assertIn('not locked', result)
        self.assertTrue(self.started('hyprlock'), result)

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
                self.set_policy(policy)
                code, output = self.lock(command=[str(self.launcher), '--check'])
                self.assertEqual(code, 0, output)
                self.assertIn(f'backend: {expected}', output)

    def test_check_rejects_missing_hyprlock_config(self):
        (self.root / 'fallback/hyprlock.conf').unlink()
        for policy in ('patched-primary-allowed', 'recovery-only'):
            with self.subTest(policy=policy):
                self.set_policy(policy)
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
        self.set_policy('recovery-only')
        args_file = self.runtime / 'hyprlock-args'
        rejecting_hyprlock = f'''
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
'''
        self.stub('hyprlock', rejecting_hyprlock)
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

        (self.runtime / 'hyprlock-started').unlink()
        self.stub('hyprlock', rejecting_hyprlock)
        code, output = self.lock()
        self.assertEqual(code, 0, output)
        self.assert_recovered(output)
        self.assertIn('rejected --no-fade-in', output)
        self.assertEqual(args_file.read_text(), '\n')

    def test_fast_nonzero_hyprlock_exit_clears_markers_and_logs_reason(self):
        self.set_policy('recovery-only')
        stale_marker = self.runtime / 'session-stack-test-hyprlock.owner'
        stale_marker.write_text('999999 12345\n')
        self.stub('hyprlock', self.hyprlock('exit 1'))

        code, output = self.lock()
        self.assertEqual(code, 1, output)
        self.assertIn('Hyprlock recovery exited immediately with status 1', output)
        self.assertEqual(list(self.runtime.glob('session-stack-test-hyprlock.owner*')), [])

        # Also cover fast Hyprlock failure after QuickShell crashes without unlock marker.
        self.set_policy('patched-primary-allowed')
        stale_marker.write_text('999999 12345\n')
        self.stub('quickshell', self.quickshell('exit 2'))
        code, output = self.lock()
        self.assertEqual(code, 1, output)
        self.assertIn('Hyprlock recovery exited immediately with status 1', output)
        self.assertEqual(output.count('Hyprlock recovery exited immediately with status 1'), 1)
        self.assertEqual(list(self.runtime.glob('session-stack-test-hyprlock.owner*')), [])

    def test_stopped_launcher_keeps_marker_of_running_hyprlock(self):
        self.stub('quickshell', self.quickshell('exit 2'))
        self.stub('hyprlock', self.hyprlock('''
trap 'kill "$child"; exit 0' TERM
touch "$XDG_RUNTIME_DIR/hyprlock-started"
sleep 60 &
child=$!
wait "$child"'''))
        marker = self.runtime / 'session-stack-test-hyprlock.owner'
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
