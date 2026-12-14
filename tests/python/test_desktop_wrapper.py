"""Exercise both package entry points without running any desktop services."""

import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class DesktopWrapperTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        home = Path(temp.name)
        self.release = home / "native release"
        self.alias = home / "config/quickshell/session-stack-lock"
        self.command = home / "bin/session-stack-lock"
        self.command.parent.mkdir()
        (self.release / "scripts").mkdir(parents=True)
        for file in ("session-stack", "scripts/session-stack-lock"):
            shutil.copy2(Path(__file__).resolve().parents[2] / file, self.release / file)
        self.command.symlink_to(self.release / "scripts/session-stack-lock")
        # No executable search can reach a real QuickShell or authentication tool.
        for utility in ("bash", "dirname", "readlink"):
            (self.command.parent / utility).symlink_to(shutil.which(utility))
        for tool in (self.command.parent / "quickshell", self.release / "scripts/open-session-lock.sh"):
            tool.write_text(
                '#!/bin/bash\n'
                'echo "$SESSION_STACK_LOCK_CONFIG_DIR|$*|$SESSION_STACK_ENABLED_METHODS|$SESSION_STACK_LOCK_MODE"\n'
            )
            tool.chmod(0o755)
        fake = self.command.parent / "python3"
        fake.write_text('#!/bin/bash\n[[ -z $FAIL_SETTINGS ]] || exit 1\necho password\n')
        fake.chmod(0o755)
        self.env = dict(PATH=str(self.command.parent), HOME=str(home), XDG_CONFIG_HOME=str(home / "config"))

    def invoke(self, *args, direct=False):
        result = subprocess.run(
            [self.release / "session-stack" if direct else self.command, *args],
            env=self.env, check=True, text=True, capture_output=True,
        )
        return result.stdout.strip()

    def test_desktop_alias_and_local_checkout_stay_distinct(self):
        for action in ("lock", "--check", "--prepare-sleep", "--print-backend", "--resume"):
            methods = "" if action in ("--print-backend", "--resume") else "password"
            self.assertEqual(self.invoke(action), f"{self.alias}|{action}|{methods}|")
        for mode in ("preview", "auth-check"):
            self.assertEqual(self.invoke("--" + mode),
                             f"{self.alias}|--no-duplicate --path {self.alias}|password|{mode}")
        checkout = self.release / "quickshell/session-stack-lock"
        self.assertEqual(self.invoke("check", direct=True), f"{checkout}|--check|password|")
        with self.assertRaises(subprocess.CalledProcessError):
            self.invoke("login-preview")

    def test_unreadable_policy_preserves_fallback(self):
        self.env["FAIL_SETTINGS"] = "1"
        self.assertEqual(self.invoke(), f"{self.alias}|lock||")
        self.assertEqual(self.invoke("--prepare-sleep"), f"{self.alias}|--prepare-sleep||")
        with self.assertRaises(subprocess.CalledProcessError):
            self.invoke("--check")

    def test_help_lists_both_backend_commands(self):
        help_text = self.invoke("help", direct=True)
        self.assertIn("|print-backend", help_text)
        self.assertIn("session-stack --desktop", help_text)
        self.assertIn("--print-backend", help_text)
        self.assertEqual(self.invoke("print-backend", direct=True),
                         f"{self.release}/quickshell/session-stack-lock|--print-backend||")
