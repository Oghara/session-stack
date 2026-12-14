# Optional initial login

This is the full package's greetd entry point. Installing only the lockscreen
requires none of these steps. The current target uses Hyprland's Lua API and
ReGreet as the recovery greeter.

Install greetd, ReGreet, Hyprland, QuickShell, Python 3.11 or newer, PAM development
headers and a C compiler. Follow the
[lockscreen prerequisites](lockscreen.md#dependencies-and-setup) for Qt and fonts.
Howrs or fprintd are optional and require enrolled accounts.

The live launcher checks QuickShell's Qt compatibility before starting it. A
failed or timed-out check exits to the configured ReGreet recovery command.

Run `./session-stack login-preview` before installing the greeter. Its demo
accounts and sessions are fictional. It never connects to greetd or launches a
desktop. Live mode refuses the demo inventory.

Copy `greeter.toml` to `greeter.local.toml` for local preferences. Password is on
by default. Each biometric method accepts `auto`, `on` or `off`. Auto offers only
usable methods for the selected account; on also refuses staging when no account
can use that method. With password disabled, every discovered account must have
a usable biometric method. Unknown manual usernames cannot use biometric routes.

Review `system/greetd/` and `system/pam.d/greetd-*` before staging. Both
`system/greetd/hyprland-session-stack.lua` and `hyprland-regreet.lua` default to
`kb_layout = "us"`. Set your keyboard layout in both files so password entry uses
the layout you expect in the login and recovery screens.

Staging discovers host accounts and desktop session files, writes a host-only
inventory outside the checkout, compiles the login PAM module, and installs a
root-owned release. Shared QML becomes a regular directory in that release.
Staging updates the `current` release link, so it affects the next invocation if
Session Stack is already your active greeter. It does not restart greetd.

```sh
sudo ./scripts/manage-greeter.sh stage
sudo ./scripts/manage-greeter.sh status
```

Before activating, confirm you can log in on a TTY and that ReGreet works. The
following explicit command installs the greetd, Hyprland and PAM configuration
and keeps backups. It does not log you out or restart the display manager.

```sh
sudo ./scripts/manage-greeter.sh activate --recovery-ready
```

Then perform an attended login test with TTY access available. Authentication
must succeed before the animation can request the chosen session. If the
password is rejected, press Enter or Space, or click Deploy ICEbreaker. Session Stack
opens a fresh connection, restores the account and desktop selection and
returns to an empty password prompt. The previous attempt cannot be reused.
A service or startup failure still opens ReGreet.

While a biometric scan is pending you can queue a password. Escape retracts
an unsent password. It cannot recall a response already handed to greetd.
**Cancel / Change account** retires the active conversation and starts a
fresh chooser without carrying over the old selection or draft. Follow-up
prompts show whether the response is hidden or visible. Page Up and Page Down
scroll longer messages without moving keyboard focus.

A successful fingerprint match authenticates the selected account and starts
the selected desktop session. It does not require a password as well. A failed
match does not log in. Password-encrypted keyrings may still need their own
password afterward; fingerprint authentication does not supply that password.

To restore the configuration saved before Session Stack was first activated:

```sh
sudo ./scripts/manage-greeter.sh rollback
```

If no previous Hyprland configuration was saved, rollback selects the packaged
ReGreet configuration. It takes effect on the next greetd start.

Stage, activate and rollback serialize through `.manage.lock` in
`/usr/local/lib/session-stack-greeter`. Stage builds the release and shared
helpers before publishing them and switches `current` last. Activation stages
first, then updates the configuration in a separate transaction. A failed
configuration change restores the prior configuration but can leave a
successfully staged release current. A failed restoration reports the
directory containing its saved copies. These safeguards cover command failures
and cannot make several filesystem changes atomic across a power loss.

If the original Hyprland or PAM file was absent, the manager records that
under `/usr/local/share/session-stack-greeter/originals/`. Repeated activation
then preserves the recovery choice. Keep the markers with the backups.

The manager keeps the original PAM policy in
`/etc/session-stack-greeter/greetd.pam.original`. Activation and rollback
move the previous `/etc/pam.d/greetd.pre-session-stack-greeter` backup there.
If the two copies differ, the manager stops and preserves both. It prepares
PAM replacements in that same private directory and removes abandoned
temporary files on the next activation or rollback. The directory must share
a mount with `/etc/pam.d` for atomic replacement.

These scripts use Arch/Hyprland paths. They do not enroll biometrics or install
an idle-lock policy.
