"""Run the public sleep commands with a fake launcher and no system commands on PATH."""

import fcntl
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

PROJECT = Path(__file__).resolve().parents[2]


@unittest.skipIf(os.geteuid() == 0, "The coordinator requires a desktop user")
class SleepIntegrationTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.scripts = self.root / "scripts"
        self.scripts.mkdir()
        for name in ("session-stack", "scripts/session-stack-lock", "scripts/session-sleep.sh",
                     "scripts/session-stack-display-guard.sh"):
            shutil.copy2(PROJECT / name, self.root / name)
        for name in ("bash", "dirname", "readlink", "timeout", "flock", "rm", "stat", "jq", "sleep", "true"):
            (self.bin / name).symlink_to(shutil.which(name))
        self.log = self.root / "events"
        self.env = dict(PATH=str(self.bin), HOME=str(self.root), XDG_RUNTIME_DIR=str(self.root),
                        WAYLAND_DISPLAY="wayland-test", HYPRLAND_INSTANCE_SIGNATURE="demo")
        self.stub(self.scripts / "open-session-lock.sh", '''
echo "$1" >>"$HOME/events"
[[ $SESSION_STACK_RESOLVE_METHODS == 1 && -n $SESSION_STACK_LOCK_CONFIG_DIR ]] || exit 2
[[ ! -e /proc/$$/fd/9 && $1 != "$FAIL" ]]
''')
        self.stub(self.bin / "systemctl", 'echo "$1" >>"$HOME/events"; [[ $1 != "$FAIL" ]]')
        self.stub(self.bin / "hyprctl", '''
case "$*" in
    "dispatch "*) echo "$2" >>"$HOME/events" ;;
    "-j monitors all") echo "${MONITORS:-[]}" ;;
    locked) echo true ;;
esac
''')
        self.stub(self.bin / "quickshell", '''
[[ $1 == ipc && $2 == --path ]] || exit 1
case "${*: -1}" in
    status) echo secure ;;
    authStatus) echo "{\\"sleepPending\\":${PENDING:-false}}" ;;
esac
''')
        self.stub(self.scripts / "session-stack-lid-monitor.py", 'echo "${LID:-open}"')

    @staticmethod
    def stub(path, body):
        path.write_text("#!/bin/bash\n" + body + "\n")
        path.chmod(0o755)

    def invoke(self, action, *, success=True, **env):
        self.log.write_text("")
        command = "scripts/session-stack-lock" if action.startswith("--") else "session-stack"
        result = subprocess.run([self.root / command, action], env=self.env | env,
                                text=True, capture_output=True, timeout=12)
        self.assertEqual(result.returncode == 0, success, result.stdout + result.stderr)
        return self.log.read_text().splitlines()

    def test_submit_only_after_both_checks_and_wait_for_logind_to_resume(self):
        for action in ("suspend", "--hibernate"):
            self.assertEqual(self.invoke(action),
                             ["--prepare-sleep", "--confirm-sleep", action.lstrip("-")])

    def test_installed_wrapper_checks_the_same_lock_twice(self):
        shutil.copy2(PROJECT / "scripts/open-session-lock.sh", self.scripts)
        self.stub(self.bin / "systemd-cat", "exit 0")
        self.stub(self.bin / "quickshell", """
[[ "$*" == "ipc --path $HOME/.config/quickshell/session-stack-lock call lockPrototype prepareForSleep" ]] || exit 1
echo prepareForSleep >>"$HOME/events"
echo paused
""")
        self.assertEqual(self.invoke("--suspend"), ["prepareForSleep", "prepareForSleep", "suspend"])

    def test_each_failure_restores_authentication(self):
        steps = ["--prepare-sleep", "--confirm-sleep", "suspend"]
        for index, step in enumerate(steps):
            with self.subTest(failed=step):
                self.assertEqual(self.invoke("suspend", success=False, FAIL=step),
                                 steps[:index + 1] + ["--resume"])

    def test_failed_request_skips_resume_when_sleep_is_already_in_progress(self):
        self.stub(self.bin / "busctl", '''
[[ $* == "get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager PreparingForSleep" ]] || exit 1
echo "${SLEEPING:-b true}"
''')
        self.assertEqual(self.invoke("suspend", success=False, FAIL="suspend"),
                         ["--prepare-sleep", "--confirm-sleep", "suspend"])
        self.assertEqual(self.invoke("suspend", success=False, FAIL="suspend", SLEEPING="b false"),
                         ["--prepare-sleep", "--confirm-sleep", "suspend", "--resume"])

    def test_failed_launcher_leaves_resume_to_the_coordinator(self):
        shutil.copy2(PROJECT / "scripts/open-session-lock.sh", self.scripts)
        self.stub(self.bin / "systemd-cat", "exit 1")
        self.stub(self.bin / "busctl", 'echo "$SLEEPING"')
        self.stub(self.bin / "quickshell", """
case "${*: -1}" in
    prepareForSleep) echo stopping ;;
    retryBiometrics) echo retry >>"$HOME/events"; echo retrying ;;
    *) exit 1 ;;
esac
""")
        # The launcher has requested a pause but the worker is still stopping.
        for sleeping, expected in (("b true", []), ("b false", ["retry"])):
            with self.subTest(sleeping=sleeping):
                self.assertEqual(self.invoke("suspend", success=False, SLEEPING=sleeping), expected)

    def test_duplicate_or_invalid_sleep_does_nothing(self):
        with (self.root / "session-stack-demo-sleep.lock").open("w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.assertEqual(self.invoke("suspend", success=False), [])
        self.assertEqual(self.invoke("hibernate", success=False, HYPRLAND_INSTANCE_SIGNATURE="../bad"), [])

    def test_resume_without_laptop_support_and_repeat_events(self):
        expected = ["--prepare-sleep", "--resume"]
        self.assertEqual(self.invoke("resume-session"), expected)
        self.assertEqual(self.invoke("resume-session"), [])
        self.assertEqual(self.invoke("resume-session", PENDING="true"), expected)

    def test_display_recovery_requires_guard_and_lock_confirmation(self):
        off = 'hl.dsp.dpms({ action = "disable" })'
        on = 'hl.dsp.dpms({ action = "enable" })'
        with (self.root / "session-stack-demo-display.lock").open("w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.assertEqual(self.invoke("--resume-session", success=False, FAIL="--confirm-sleep"),
                             [off, "--prepare-sleep", "--confirm-sleep", "--resume"])
            self.assertEqual(self.invoke("--resume-session", LID="closed"),
                             [off, "--prepare-sleep", "--resume"])
            for state in ("closed", "open"):
                self.assertEqual(self.invoke("--resume-session", LID=state, PENDING="true",
                                             MONITORS='[{"name":"DP-1","disabled":false}]'),
                                 [off, "--prepare-sleep", "--confirm-sleep", on, "--resume"])

    def test_failed_display_blanking_does_not_skip_lock_recovery(self):
        self.stub(self.bin / "hyprctl", '[[ $2 != *disable* ]]')
        with (self.root / "session-stack-demo-display.lock").open("w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.assertEqual(self.invoke("resume-session"),
                             ["--prepare-sleep", "--confirm-sleep", "--resume"])

    def test_lid_open_wakes_a_blanked_panel_without_reloading(self):
        self.stub(self.bin / "hyprctl", """
if [[ $1 == -j ]]; then
    echo '[{"name":"eDP-1","disabled":false,"dpmsStatus":false}]'
else
    echo "$1" >>"$HOME/events"
fi
""")
        # A finite lid stream ends the guard so systemd can restart it.
        self.assertEqual(self.invoke("--display-guard", success=False), ["dispatch"])
        self.assertEqual(self.invoke("--display-guard", success=False, LID="closed"), [])
