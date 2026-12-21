# Changelog

## Current release

### New interface

- New Crimson ICE look for both the lock screen and the greeter. The scene is
  drawn natively at each display's resolution, spreads out on large displays
  and has its own layout for portrait displays.
- Every unlock plays out as a netrun against Black ICE. Daemon cards have
  animated fox, watcher and bat portraits.
- Three interactive terminals show one simulated connection: **Route** (the
  proxy chain and the proxies burned so far), **Breach** (each daemon and its
  target) and **Swarm** (the bot pool). Open them with a click, or press F2–F4
  to open one and move through it with the arrow keys. You can keep typing
  while one is open.
- Click a daemon card to pin its circuit and read that crew member's note.
- After a rejection, ICEbreaker brings up a temporary connection and rebuilds
  the route. Each repair makes the next encounter harder: a single trace, then
  an ambush, a simultaneous containment and an elite rotating attack. The crew
  can reach eleven endings.
- The scene is cosmetic. It never sees your password and has no effect on
  authentication or on how many attempts you get.
- Four fonts are now bundled. See [third-party notices](THIRD_PARTY.md).

### Lock screen and login

- A successful unlock opens onto each desktop. Reduced motion skips this.
- Moving the pointer counts as activity and keeps the prompt open, without
  waking a dark screen.
- Keystrokes typed while the screen wakes are kept. Pressing Enter during the
  wake submits the password as soon as the prompt opens; editing it or pressing
  Escape cancels that.
- A rejected sign-in now stays in the Session Stack greeter instead of falling
  back to ReGreet. ICEbreaker opens a fresh greetd conversation for the retry.
- When the greeter gives up and hands over to ReGreet, it now logs the reason.
- The greeter has a **Cancel / Change account** action. Escape now takes back a
  password typed ahead during a biometric scan, as long as it has not been sent.
  Page Up and Page Down scroll long PAM messages on both screens.
- With passwords disabled in the greeter, keyboard focus goes to the biometric
  method, and Enter or Space starts it.
- Keyboard focus returns to the password field, or to the selected biometric
  method, after resume.
- Live locks always keep password as a fallback method.
- Added `scripts/session-stack-lock`, a desktop entry point that runs
  `session-stack --desktop` with the installed configuration. Added
  `session-stack print-backend` to show which lock backend would be used.

### Reliability and security

- Added [suspend and hibernate commands](docs/sleep.md) that check the lock
  before requesting sleep. Optional user services handle sleep requests from
  other programs and restore laptop displays when the lid opens.

- The root biometric helper for the greeter rejects account names that look
  like command-line options.
- `manage-quickshell-lock-pam.sh remove` refuses to remove the password service
  while `/etc/pam.d/hyprlock` still uses it, whether through `include` or
  `substack`.
- Greeter deployments can no longer run at the same time. Replacement PAM files
  are prepared outside the PAM directory, and rollback snapshots are verified
  before use. Rollback now reports, for each file, whether it restored your
  backup or fell back to the packaged recovery version.
- `session-stack check` now verifies Hyprlock recovery under both lock backends:
  its configuration file, support for the recovery flags, and that
  `/etc/pam.d/hyprlock` still includes the isolated password service. A pending
  `hyprlock.pacnew` produces a warning. A lock request runs the same checks but
  only warns, and starts Hyprlock without a rejected flag instead of failing.
- A Hyprlock that exits immediately is now reported in the journal, and
  `prepare-sleep` fails as soon as the lock launcher fails instead of waiting
  out its budget. Stale Hyprlock ownership files are removed before a new launch.
- Sleep now ends a failed-password quarantine. The scene already dropped the
  ICEbreaker that clears it, so a correct password was refused after resume.
- Helper processes left by a crashed lock client no longer block later lock
  requests. A request that finds another launcher running succeeds only once the
  session is locked, and otherwise starts Hyprlock after four seconds.
- Unreadable lock settings, failed or hung Hyprland option queries and unusable
  runtime files now start Hyprlock instead of leaving the session unlocked.
  `session-stack check` still reports these problems.
- Check QuickShell's Qt compatibility before choosing the native lock or starting
  the live greeter. Failed or timed-out checks select the existing recovery path.
- Restore each live lock's authentication after logind reports resume, independent
  of external helpers' IPC paths. Added `session-stack resume` for explicit resets
  and cancelled sleep, and clear the sleep pause when preparation fails.
- Updated the private QuickShell package to unmodified upstream 0.3.2 for
  Qt 6.12 and Hyprland's workspace address format. Removed the separate
  session-lock output teardown patch because upstream includes the repair.
  Retained the package capability required by the lock launcher.
- Fixed sleep preparation timing out when its caller captures output. The
  background lock now logs to the journal without holding the caller's pipes
  open until unlock. Compositor and biometric readiness checks still apply.

### Included

- Native QuickShell lockscreen with optional greetd login, account selection and
  desktop session selection.
- Password, Face ID and fingerprint support, with separate settings for lock
  and login. Biometric methods require compatible hardware and enrollment.
- Hyprlock recovery if the lock client fails, and ReGreet recovery if the login
  conversation fails.
- Optional fingerprint permission helper for locks launched through UWSM or a
  systemd user service. See the [permission scope and removal instructions](docs/lockscreen.md#fingerprint-under-uwsm)
  before enabling it.
- Fingerprint detection reports permission errors, failed probes and timeouts
  instead of silently treating them as missing hardware.

## Known limitations

This release targets Arch Linux, Hyprland's Lua configuration API, Qt 6.12 and
QuickShell 0.3.2 with the Session Stack package capability.
Other environments have not been tested.

Installation on a fresh account without existing PAM files or host-specific
PolicyKit rules remains unverified. The release is experimental.
