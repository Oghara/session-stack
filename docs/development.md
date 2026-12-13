# Development

## Ownership

`quickshell/common/SessionSurface.qml` handles input and layout.
Each output binds to one presentation frame on `SwitchboardFlow.qml`. Layout,
pointer motion and local effects stay on the individual screen.

- `Timeline.js` defines scene milestones in seconds. The usual holds are at
  2.8 for input, 4.9 for a pending result and 8.8 for a rejection. Recovery
  completes at 13.2. Only the flow advances or releases a hold.
- `EncounterEvents.js` plans targets and cues for each attempt.
  `SwitchboardModel.js` derives the crew, ICE and core state at any scene time.
  Both outcomes share the same visible events until 5.2 seconds.
- `CrimsonDeck.js` derives the shared route, bots and terminal state.
  `Narrative.js` supplies the crew dialogue and event log. `CrimsonTheme.js`
  supplies shared colors and fonts. These modules have no access to credentials.
- `PortraitLayout.js` and `CrimsonPortraitRoutes.qml` place the crew below
  the core and stack the three interactive monitors on tall displays.

`quickshell/session-stack-lock/` owns PAM workers, lid/sleep handling and
`WlSessionLock`. The managed launcher verifies compositor security and runs
Hyprlock if the native client fails. Only authenticated completion releases the
lock and writes its unlock marker. Extra PAM prompts reuse the active worker.
`LockSleepMonitor.qml` runs `scripts/session-stack-sleep-monitor.py` for each live
lock. It listens to logind independently of biometric workers, which stop during
sleep. The resume event clears that instance's authentication pause; the public
`resume` command handles explicit coordinator resets and cancelled sleep.

`quickshell/session-stack-greeter/` owns account/session selection and the greetd
conversation. It launches the selected command only after greetd reports
readiness. QuickShell cancels a rejected session automatically. The PAM worker
can already be gone, so an error from that cleanup leaves the rejection visible.
The connection is retired in either case. Deploy ICEbreaker saves the user,
desktop ID, animation generation, visual seed and repair count in a private
runtime file, then exits with status 42. The launcher starts a fresh QuickShell process, which consumes that
file and resolves the desktop ID against its own inventory. The user must
authenticate again. Other failures fall back to ReGreet.
The checked-in account and session inventory contains demo values only.

Each entry point links `common` into its config directory because QuickShell's
scanner does not import outside that directory. Login staging copies it into a
read-only release. Keep the symlinks when extracting or moving the source tree.

## Input and output behavior

`CredentialState.qml` holds the shared draft. Escape, dormancy, recovery and
backend clear requests erase it. Enter on a nonempty wake draft records a
one-shot submit intent on the input surface. Editing, selecting another account,
changing keyboard ownership, sleep and prompt changes cancel the intent. Pointer movement on any output resets the
18-second idle timer without changing keyboard ownership or waking a dormant
screen. Workers, queued responses, open login menus and extra prompts block dormancy.

`DisplayState.qml` prefers an external display and falls back when an output
vanishes. Login assigns layer-shell keyboard ownership explicitly. Lock focus
belongs to the compositor. Actual input and window activation determine which
output runs ambient motion and distortion. Mirroring a menu never claims focus.

## Unlock animation

After authentication and the success sequence, each lock surface supplies
its final frame to a private, input-transparent overlay on the same display.
The lock handoff waits up to 250 ms for those overlays. It skips unready
outputs and releases the compositor lock before the panels start moving.
The captured frames stay in memory and disappear with the overlays.
The farewell curtain sits outside the captured item. Its final vertical line
continues into the shutter seam while the captured artwork becomes visible.
Reduced motion skips the capture and opening. The greeter launches its
selected session directly.

## Checks

```sh
./scripts/check-native.sh       # QML, shell syntax and behavior tests
./scripts/test-greeter.sh check # Full package; includes the native check
```

Keep tests focused on credentials, lifecycle and deployment failures. The full
check also covers host-inventory privacy, configuration, native greetd socket
exchanges, helper failures and isolated Bubblewrap deployment/rollback. These
checks cannot establish real PAM, compositor or boot-login behavior.
Sleep-monitor tests use a private D-Bus daemon and a fake logind service; they
never signal the system bus or suspend the machine.

Each test layer has a specific job:

- Native greetd tests cover login, rejection/recovery, extra prompts, selection
  locking and the exact session command. Avoid duplicating these with a fake backend.
- Qt controller tests cover biometric queueing, cancellation, stale callbacks,
  disabled methods and failed launches. Screen tests cover shared input, focus,
  dormancy, output removal, authentication gating and the CRT shutdown sequence.
- Python tests protect configuration and inventory privacy. Isolated deployment
  tests exercise real PAM routing, release integrity and rollback.

Add regression tests where they reproduce the failure most directly. For changes
to authentication or lock handling, also run the
[manual lock and recovery checks](lockscreen.md#before-enabling-automatic-locking).

For paused inspection, in lock preview only:

```sh
quickshell ipc --path "$PWD/quickshell/session-stack-lock" \
  call lockPrototype previewScene 12.96 failure true
```

Arguments are time, outcome and recovery. `capturePreview PATH` saves the item.
Login preview exposes `sessionStackGreeter menu user` and `capturePreview PATH`.
Capture is refused during real authentication. Use the same QuickShell `--path`
for launch and IPC; a different path alias identifies a different instance.

## Qt compatibility and QuickShell rebuilds

`quickshell-session-stack` links against `Qt_6_PRIVATE_API`, and
`quickshell --private-check-compat` requires the runtime Qt version to match the
build exactly. Any `qt6` upgrade, including a patch release, fails that check
until the package is rebuilt. Until then, the lock launcher selects managed
Hyprlock and the live greeter falls back to ReGreet.

No pacman hook rebuilds this private package. After upgrading `qt6`, rebuild and
reinstall it as described in
[packaging/quickshell-session-stack/README.md](../packaging/quickshell-session-stack/README.md),
then run `./session-stack check` to confirm that QuickShell is selected again.

## Sharing

From a clean, committed Git checkout of the full package:

```sh
./scripts/export-release.sh lock /tmp/session-stack-lock.zip
./scripts/export-release.sh all /tmp/session-stack.zip
```

Exports contain current committed files without Git history, local settings or
installed state. Lock exports omit login code and its tests. Keep host inventories
and biometric enrollment outside the checkout. Nothing is uploaded automatically.
