# Changelog

## Current release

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
