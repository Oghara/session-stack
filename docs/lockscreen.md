# Lockscreen setup

Keep this directory in a permanent location. Run commands as your desktop user.

## Dependencies and setup

The current target is Arch with Hyprland's Lua configuration API, Qt 6.12 and
QuickShell 0.3.2 with the Session Stack package capability. Other compositors
and distributions have not been tested. Lockscreen setup does not need greetd.
Initial login is a separate component in the full package.

Install Hyprlock, jq, DejaVu fonts, Python 3.11 or newer, Python GObject
bindings and UPower using your
distribution's packages. The launcher also uses Bash, coreutils, util-linux and
systemd. Sleep preparation uses systemd's `systemd-cat` to send the background
lock client's output to the journal. For development, Qt Declarative supplies
`qmllint` and `qmltestrunner`.
Live locks also use the Python GObject bindings to listen to logind sleep/resume
events on the system bus, including when only password authentication is enabled.

The [QuickShell package recipe](../packaging/quickshell-session-stack/README.md)
includes the upstream monitor teardown fix. Build and inspect it before
installing it. The launcher requires its package capability; without it, the
launcher selects Hyprlock. It also checks the executable's Qt compatibility;
a failed or timed-out check selects Hyprlock and reports the reason.
`./session-stack check` reports the selected backend.

For real authentication, install the dedicated PAM files. The preview does not
need them.

```sh
sudo ./scripts/manage-quickshell-lock-pam.sh apply "$USER"
```

Run this once for each desktop account, including when upgrading from a
version that installed only the tally directory. The installer uses the sudo
caller if you omit the account. It leaves login, sudo and Hyprlock policies
alone and refuses to replace unexpected files.

A per-account tmpfiles rule creates the user's tally at boot under the
root-owned directory in `/run`. Applying it again preserves existing failures.
Three consecutive password failures within 15 minutes block the lock password
service for 10 minutes. TTY login and sudo keep separate tallies. The desktop
account owns its tally, so this protects against attempts at the lock screen.
A process already running as that user can clear the count.

Run `./session-stack check` after setup. It checks the tally's owner, group,
mode and writability. If the check fails, repair the setup before relying on
lockout protection. The launcher will still attempt Hyprlock to secure the
desktop.

Hyprlock takes over if the native lock fails, so it has to check passwords the
same way. Make a backup of `/etc/pam.d/hyprlock`, then replace its `auth` lines
with this one:

```
auth        include     session-stack-lock-password
```

Hyprlock then shares the lock's separate failure tally, so a failed recovery
attempt cannot lock you out of sudo or TTY login. It also means three rejected
passwords on the lock screen delay Hyprlock for the same 10 minutes. Hyprlock
will only check your Unix password, so any other `auth` modules in the old file
(U2F, LDAP and so on) no longer apply to it. `./session-stack check` fails
until this line is present, and warns if a Hyprlock update has left a
`hyprlock.pacnew` file to merge. Restore your backup before running
`manage-quickshell-lock-pam.sh remove`; it refuses to remove the password
service while Hyprlock still uses it. Removal deletes unmodified per-account
tmpfiles rules. Existing failure counts stay in `/run` until reboot.

For Face ID, install and enroll Howrs and make its enrollment readable by your
desktop account. For fingerprints, install fprintd and enroll a finger. These
optional modules are never called by the password-only profile. The installer
does not enroll biometrics or change device permissions for you.

## Preview and authentication

```sh
./session-stack preview
```

`preview` uses no PAM and does not lock. Wake the screen, then use `demo` for the
success animation or another word for rejection. F5/F6 also stage these outcomes.
After rejection, click ICEbreaker or press Enter or Space to recover.
Recovery returns to credential entry and replaces destroyed processes in the
animation. It never authenticates. On a real lock, recovery restarts fingerprint
scanning if the reader is eligible. Select Face ID again to use the camera.

Then check authentication and lock the session:

```sh
./session-stack auth-check
./session-stack check
./session-stack lock
```

`auth-check` uses real authentication in an ordinary window. Close the window to
exit. Escape clears the credential field.
`lock` acquires the compositor lock on every output. It requires successful
authentication to release it. QuickShell failure starts the bundled Hyprlock
recovery screen. The launcher restores Hyprland's prior lock-recovery setting
when it exits.

The default profile is password-only. Select the methods your PC supports:

```sh
SESSION_STACK_AUTH_METHODS=password-face ./session-stack auth-check
SESSION_STACK_AUTH_METHODS=password-face ./session-stack lock
SESSION_STACK_AUTH_METHODS=all ./session-stack preview
```

Face ID starts when you select Face. Use `password-fingerprint` for password and
fingerprint, or `all` for all three. Real authentication requires the requested
hardware and enrollment. Preview permits unavailable hardware for layout inspection.
`SESSION_STACK_LOCK_REDUCED_MOTION=1` skips the transition animations.

Copy `lock.toml` to `lock.local.toml` to save your preferences. Keep password
enabled and set supported biometric methods to `"auto"`. The live lock requires a
password fallback. A missing optional device drops out of an auto profile.
An invalid or unusable forced profile sends the managed lock to Hyprlock.

### Installed copy (optional)

You can run everything from this checkout. If you prefer to keep an installed
copy separate from the one you edit, link it into place:

- `~/.config/quickshell/session-stack-lock` → the copy's
  `quickshell/session-stack-lock` directory
- `~/.local/bin/session-stack-lock` → the copy's `scripts/session-stack-lock`

`session-stack-lock` runs `session-stack --desktop` with the installed
configuration path, so keybindings, idle and sleep hooks all reach the same lock
instance. With no arguments it locks the session. Other operations take a
double dash, as in `--check`, `--prepare-sleep`, `--confirm-sleep`, `--resume`,
`--print-backend`, `--preview` and `--auth-check`. The [sleep guide](sleep.md)
covers `--suspend`, `--hibernate`, `--resume-session`, `--sleep-guard` and
`--display-guard`. `./session-stack` in a checkout keeps using that
checkout, which is what you want for previews and testing. Keep the copy's `common` link intact.

## Fingerprint under UWSM

UWSM and other systemd user-service launchers can run the lock outside a logind
session. In that context fprintd may deny verification, even when the reader
works from a desktop terminal. Detection reports permission denial, failed
probes and timeouts on stderr. If a service starts the lock, those messages
appear in its journal.

Keep password enabled. Set `fingerprint = "auto"` in `lock.local.toml`, then
review this optional rule as your desktop user:

```sh
python3 scripts/manage-fingerprint-policy.py show "$USER"
```

The rule grants only `net.reactivated.fprint.device.verify` to that account's
`user-<uid>.service`. It covers **all processes in the user manager**, not just
Session Stack. It does not require an active local session. Processes started
remotely through the same user manager receive the same permission; a denied
probe directly from SSH is not proof of remote isolation. It does not grant
enrollment, deletion or verification as another account, and a fingerprint match
is still required to authenticate.

If that scope fits your machine, install it explicitly from your desktop user's
terminal. The account name is expanded before sudo runs:

```sh
sudo python3 scripts/manage-fingerprint-policy.py apply "$USER"
```

This writes a root-owned `49-session-stack-fingerprint-<uid>.rules` file under
`/etc/polkit-1/rules.d/`. Polkit reloads it automatically. The helper refuses to
overwrite modified files or symlinks. It generates the rule using your account's
name and UID.

Repeat a normal lock through your usual launcher and test fingerprint unlock.
Successful detection alone does not verify the PAM worker or unlock sequence.
To remove only this permission:

```sh
sudo python3 scripts/manage-fingerprint-policy.py remove "$USER"
```

Existing host rules may still grant access after removal. If your machine
already has an equivalent rule, you do not need another.

## Before enabling automatic locking

1. Verify that you can log in on a TTY and that Hyprlock can unlock independently.
2. Run `auth-check` from your desktop terminal without sudo. Check password and
   each enabled biometric method.
3. Run `check`, then `lock` while present. Check every monitor and unlock.
4. With TTY recovery available, check monitor reconnect, DPMS and suspend/resume.
   Deliberately terminate only this lock's QuickShell process from the TTY and
   confirm that the launcher starts Hyprlock and your password unlocks it.

Once those pass, bind the absolute path to `session-stack lock` in your desktop
configuration. Save your biometric choices in `lock.local.toml` as `"auto"`
rather than forcing them in that command; a forced method that is unavailable
sends the lock to Hyprlock, while an `"auto"` one simply drops out. `prepare-sleep` waits for compositor security and biometric
shutdown, with a logind listener ready to restore authentication on wake;
it does not suspend the PC. This package does not install idle timers,
sleep policy, keybindings or services automatically.

Sleep preparation returns once the lock is ready, even when its caller captures
output. The lock client stays running until unlock. Read its logs with
`journalctl -t session-stack-lock`.

Each live lock listens for logind's resume event and clears its own sleep pause.
This works independently of an external helper's QuickShell IPC path. If the
listener fails, the launcher hands the lock to Hyprlock recovery. Resuming
authentication never unlocks the session or accepts a pre-sleep credential.

Going to sleep clears any half-typed password and cancels an unlock that has
not yet released the lock. After resume you have to
authenticate again. The crew's return message is cosmetic and never delays input.

If lock settings cannot be read, or Hyprland does not answer an option query
within a second, `lock` and `prepare-sleep` use Hyprlock. Run
`session-stack check` to see the reason. If another launcher is running,
a second request waits up to four seconds for Hyprland to confirm the lock.
After that, the launcher attempts recovery unless its own Hyprlock is already
stalled. In that case it reports failure.

Use the same absolute `session-stack` path for all hooks. Only the launcher
that holds the session lock file checks biometric enrollment. Sleep and resume
hooks need the session's `WAYLAND_DISPLAY` and `HYPRLAND_INSTANCE_SIGNATURE`
to verify the compositor and either QuickShell on that display or the
Hyprlock process started by this session's launcher.

For a coordinator such as Hypridle, use `session-stack prepare-sleep` before
sleep and `session-stack resume` afterward. A failed preparation attempts to
clear its pause automatically. If sleep is cancelled after preparation succeeds,
the coordinator must also run `session-stack resume`. This command does not
probe biometric hardware and requires an acknowledgement from that lock instance
or proof of a secure managed Hyprlock.

A coordinator that issues the sleep request itself can run
`session-stack confirm-sleep` immediately before that request. This rechecks the
current lock and biometric pause without starting another client. The desktop
wrapper exposes it as `session-stack-lock --confirm-sleep`. Install a launcher
that supports this command before updating a coordinator that requires it.
If confirmation fails, cancel sleep and run `session-stack resume`.

For an attended test, follow the [suspend and hibernate guide](sleep.md).
After wake, verify that password entry and each enabled biometric method work.
If another installed release already manages sleep, test through its matching
launcher and hooks, or update the integration to this release first. A checkout
and an installed release have different IPC paths even if their files match.
