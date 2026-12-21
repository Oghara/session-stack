# Development

## Ownership

`quickshell/common/SessionSurface.qml` handles input and layout.
All outputs share the presentation frame and wall clock in `SwitchboardFlow.qml`.
A single timer updates both clock views at the next minute boundary. On resume,
the flow reads the time immediately and schedules the next update. Layout,
pointer motion and local effects stay on the individual screen.

### Editing the animation

- Change timing in `Timeline.js`. All times are in seconds. The flow holds
  at 2.8 for input, 4.9 for a pending result and 8.8 for a rejection.
  Recovery ends at 13.2.
- Choose targets and cues in `EncounterEvents.js`. Both outcomes share the
  same events until the result appears at 5.2. The first decoy's author and
  six-bit signature return in the ambush.
- Compute the visible state in `SwitchboardModel.js`. The next casualty
  is `target`. The eye can track any of the exposed workers in `threats`
  by changing `sight`. Each worker's `lossAge` drives the card, plate and
  eye reactions. It stays at -1 until that worker actually falls.
- Change the simulated route, bots and worker tasks in `CrimsonDeck.js`.
  Edit the terminal dialogue and event log in `Narrative.js`. The animation
  receives the selected method and outcome. It never sees the password.
- Draw the scene in the `Crimson*.qml` components. `CrimsonBoard.qml`
  selects the route layout and shares the current selection with the cards,
  core and monitors. `CrimsonInspector.qml` shows the expanded terminal in
  portrait mode. `CrimsonTheme.js` defines the common colors and fonts.

Use the [preview commands](#checks) to inspect a cue at a fixed time.
For effects that need to survive a seek, use the scene time or the age of
the event. A timer started when an item loads will drift across outputs.

### Lock and greeter

`quickshell/session-stack-lock/` owns PAM workers, lid/sleep handling and
`WlSessionLock`. The managed launcher verifies compositor security and runs
Hyprlock if the native client fails. Only authenticated completion releases the
lock and writes its unlock marker. Extra PAM prompts reuse the active worker.
Each BiometricWorker owns one channel's retry timer and failure count.
LockAuthController owns shared eligibility, cancellation and acceptance.
Recovery preserves the reader's failure limit and clears the camera request.
`LockSleepMonitor.qml` runs `scripts/session-stack-sleep-monitor.py` for each live
lock. It listens to logind independently of biometric workers, which stop during
sleep. The resume event clears that instance's authentication pause; the public
`resume` command handles explicit coordinator resets and cancelled sleep.

`quickshell/session-stack-greeter/` owns account/session selection and the greetd
conversation. It launches the selected command only after greetd reports
readiness. QuickShell cancels a rejected session automatically. The PAM worker
can already be gone, so an error from that cleanup leaves the rejection visible.
The connection is retired in either case. Deploy ICEbreaker saves the user,
desktop ID, animation generation, visual seed, repair count and last three
burned generations in a private runtime file, then exits with status 42.
Extra prompts can skip generations. Only actual losses enter the register.
An explicit account change saves just `{"chooseAccount":true}`. The launcher starts a fresh QuickShell process, which consumes that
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
screen. A password attempt, a requested face scan, a queued response, an open login
menu or an extra prompt blocks dormancy. A passive fingerprint scan stops
when the lock goes dormant.
F2–F4 start keyboard inspection while the credential prompt is ready. Arrows
then select items. Additional prompts take precedence over these shortcuts.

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

After four seconds without initial compositor confirmation the native client
requests managed recovery. A displayless but confirmed lock is still valid.
Lost security cancels the authorization. Each presentation leg has a 12-second
deadline, excluding the pending verdict hold. A separate lock watchdog can
consume an authorized grant if animation or capture stalls. Neither timer can
create a grant. Sleep invalidates it and clears the shared input even after
the last surface has disappeared.

## Checks

```sh
./scripts/check-native.sh       # QML, shell syntax and behavior tests
./scripts/test-greeter.sh check # Full package; includes the native check
```

When adding or renaming a shared QML type, update `quickshell/common/qmldir`.
It gives Qt the same type names through both shells' `common` symlinks.
The native check fails on QML lint warnings.

Keep tests focused on credentials, lifecycle and deployment failures. The full
check also covers host-inventory privacy, configuration, native greetd socket
exchanges, helper failures and isolated Bubblewrap deployment/rollback. These
checks cannot establish real PAM, compositor or boot-login behavior.
The sleep tests use a private D-Bus daemon and a fake logind service to check
inhibitor release and renewal. The coordinator tests replace `systemctl` and
`hyprctl` on a restricted PATH. Display tests simulate a compositor that stops
answering during a reload.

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
For reproducible frames, `previewReplay` accepts a JSON descriptor. For example,
the following samples a counterfeit Ghost during credential entry.

```sh
quickshell ipc --path "$PWD/quickshell/session-stack-lock" \
  call lockPrototype previewReplay '{"time":2.8,"outcome":"failure","seed":22,"repairs":0,"ambient":2.75}'
```

Use a seed from 0 to 59. `ambient` is the elapsed idle time in seconds.
`generation` defaults to `repairs + 1`. The optional `burned` array lists up to
three earlier lost generations, newest first. For a recovery sample include
`"recovery":true`, outcome `failure` and time from 8.8 through 13.2. Seeking
pauses the scene. The desktop clock, pointer and window focus stay local.

| Scene | Time | Seed | Repairs | Other settings |
| --- | ---: | ---: | ---: | --- |
| Missing courier B73 | 2.8 | 25 | 0 | ambient 3 |
| Burned proxy echo | 2.8 | 2 | 1 | ambient 3 |
| Cover and ambush | 3.64 | 0 | 0 then 1 | compare the two signatures |
| Rotating sight | 4.49 | 0 | 3 | Elite ICE |
| Crew rescue | 8.27 | 0 | 1 | success |
| Split eye | 8.27 | 0 | 2 | success |
| CRT farewell | 8.65 | 19 | 0 | success |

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
installed state. Lock exports omit the login code and its tests. They keep the
four lock and shared QML test files; the Python and shell suites stay in the
full package. Keep host inventories
and biometric enrollment outside the checkout. Nothing is uploaded automatically.
