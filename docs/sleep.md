# Suspend and hibernate

Start with the [lock and recovery checks](lockscreen.md#before-enabling-automatic-locking).
Keep a working TTY login available for the first sleep test. Use a power mode
that already works on your system. Session Stack leaves swap, hibernation and
lid policy alone.

## Lock before requesting sleep

From a checkout, run `./session-stack suspend` or `./session-stack hibernate`.
Both commands **put the computer to sleep**. They need no background service.

For an [installed copy](lockscreen.md#installed-copy-optional), use
`~/.local/bin/session-stack-lock --suspend` or `--hibernate` in your power menu
or keybindings. Keep all hooks on the same copy. QuickShell identifies the
lock by its configuration path.

The launcher checks that Hyprland is locked and QuickShell has paused
biometrics, or that its own Hyprlock has secured the session. It checks again
just before calling `systemctl`. A failed check cancels the request. If a
check or the request fails, the coordinator resumes authentication unless
logind reports that sleep is already in progress. In that case, and after a
successful request, QuickShell waits for logind's wake event. `systemctl`
can return while sleep is still queued.

After waking, check that each screen is locked and try your password and
any enabled biometric methods. If sleep was cancelled and authentication
stayed paused, run `./session-stack resume` or the installed wrapper's
`--resume`. You still need to authenticate.

## Sleep requested by another program

The optional sleep guard listens to logind, so it can also lock for sleep
requests from a lid switch or another program. It asks logind for a delay
while the launcher works. **The guard cannot veto sleep.** If the lock fails
or the delay expires, the machine can sleep unlocked. Use the commands above
wherever you control the request.

On wake the guard runs `resume-session`. This checks the lock, starts one if
needed and resumes authentication. It serializes recovery with sleep requests
and skips repeated wake notifications for a recently recovered QuickShell
lock. If you already manage sleep with an idle daemon, you can call
`--resume-session` from its wake hook instead of enabling the sleep guard.
Use `--resume` when you only want to restart authentication on an existing lock.

## Laptop display recovery

Enable the display guard only if your built-in `eDP-` panel stays dark or
disabled after you open the lid. It reads the lid state from UPower at startup
and on changes. For a blanked panel it turns display power back on. For a
disabled panel, no enabled outputs or repeated failures to read the monitor
list, it can reload Hyprland. **A reload reruns your configuration's
`exec` commands.** Check those before enabling the guard.

With the display guard running, `resume-session` tries to blank the displays
during recovery. It checks the lock again before turning them on. If the lid
is closed, it only wakes the displays when an external monitor is enabled.
If the lid state is unknown, the displays can stay dark. Try reopening the lid.
Without the display guard, `resume-session` leaves display power alone.

## Enable a user service

Use the installed wrapper and units from the same release. The units assume
one Hyprland session per user and a desktop that starts and stops
`graphical-session.target`. Check that your session manager passes
`WAYLAND_DISPLAY` and `HYPRLAND_INSTANCE_SIGNATURE` to the systemd user
manager at login. For the current session you can run
`systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE`
from a Hyprland terminal.

From the installed checkout, choose the guard you need. This example starts
the sleep guard. Set `unit=session-stack-display-guard.service` for the
laptop guard. Check for existing sleep or lid handlers first to avoid running
two copies. Run `~/.local/bin/session-stack-lock --check` and resolve any
errors before continuing.

```sh
unit=session-stack-sleep-guard.service
mkdir -p ~/.config/systemd/user
ln -sT "$PWD/systemd/user/$unit" "$HOME/.config/systemd/user/$unit" &&
    systemctl --user daemon-reload &&
    systemctl --user enable --now "$unit" &&
    systemctl --user status "$unit"
```

If the link already exists, inspect it before proceeding. Read the guard log
with `journalctl --user -b -u "$unit"` and the launcher log with
`journalctl -b -t session-stack-lock`.

To remove that guard while the desktop is unlocked, use the same `unit` value
and checkout. Disabling a unit can also remove its symlink.

```sh
systemctl --user disable --now "$unit"
link="$HOME/.config/systemd/user/$unit"
if [ "$(readlink "$link")" = "$PWD/systemd/user/$unit" ]; then
    unlink "$link"
fi
systemctl --user daemon-reload
```
