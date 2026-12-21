"""Shared setup for tests that run the real launcher against stub clients."""
from pathlib import Path
import shutil

PROJECT = Path(__file__).resolve().parents[2]
LAUNCHER = PROJECT / 'scripts/open-session-lock.sh'


class LauncherFixture:
    def install_launcher(self, root, bin_dir):
        """Copy the launcher under root with its PAM paths redirected there."""
        self.root, self.bin = root, bin_dir
        scripts = root / 'scripts'
        for path in (scripts, bin_dir, root / 'etc/pam.d', root / 'fallback', root / 'system'):
            path.mkdir(parents=True, exist_ok=True)
        # Keep the installed PAM policy of the test host out of the result.
        self.launcher = scripts / LAUNCHER.name
        self.launcher.write_text(
            LAUNCHER.read_text()
            .replace('"/etc/pam.d/', f'"{root}/etc/pam.d/')
            .replace('/run/session-stack-faillock', f'{root}/run/session-stack-faillock')
            .replace('=/etc/security/', f'={root}/etc/security/'))
        self.launcher.chmod(0o755)
        (root / 'etc/pam.d/hyprlock').write_text('auth include session-stack-lock-password\n')
        shutil.copy2(PROJECT / 'fallback/hyprlock.conf', root / 'fallback/hyprlock.conf')

    def set_policy(self, policy):
        (self.root / 'system/session-stack-lock-policy').write_text(
            f'primary_lock_policy={policy}\n')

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
