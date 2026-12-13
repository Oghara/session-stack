# Session Stack

A Cyberpunk/Militech screen for locking a Hyprland desktop or signing in through
an optional greetd greeter. Both use the same native QuickShell interface. PAM
handles lock authentication; greetd handles login and session launch.

![Lockscreen startup, failed attempt, ICEbreaker recovery and successful attempt](docs/images/lockscreen-demo.gif)

[Landscape](docs/images/native-lock.png) · [Portrait](docs/images/portrait-trace.png)

## Compatibility

This is an experimental release for Arch Linux with Hyprland's Lua configuration
API, Qt 6.12 and QuickShell 0.3.2. The launcher also requires the
[Session Stack package capability](packaging/quickshell-session-stack/README.md).
Other environments have not been tested.

Start with the preview. Before using it as your regular lockscreen, follow the
[setup and recovery checks](docs/lockscreen.md#before-enabling-automatic-locking).
Keep a working TTY login and Hyprlock available during those checks.

## Try it

Clone this repository or use GitHub's **Code > Download ZIP** and extract it to a
permanent directory. Preserve the `common` symlinks inside the QuickShell entry
points when extracting. Install the
[dependencies](docs/lockscreen.md#dependencies-and-setup), then run as your
desktop user from that directory:

```sh
./session-stack preview
./session-stack login-preview  # Full package only
```

These windows use no real authentication. Wake the screen and enter `demo` for
success, or another word for rejection. ICEbreaker recovery returns to credential
entry. The lock preview also supports F5/F6 for success/failure and paused scene
inspection through IPC.

Click any terminal header to expand it. The deck simulates the entire encounter
locally. Its three views share one connection.

- **Route** shows the proxy chain. Select a hop to see its callsign, latency
  and neighbors. When the last hop burns, the deck stays on local power.
- **Breach** follows each daemon and its target. Hover over a row, daemon or
  core plate to highlight the circuit. Click to pin it and click again to release.
- **Swarm** shows the bot pool. Select a dot to track that bot by ID.

You can keep typing while inspecting the deck. Escape clears both the
selection and the credential field. After a rejection, deploy ICEbreaker to
watch the temporary connection come up and the regular route rebuild.
Expand Route to see the last burned proxies. Each completed repair leaves a
mark on the crew and changes how Black ICE attacks, from a single trace to
an ambush, simultaneous containment and finally an elite rotating attack.
The crew can earn six new endings alongside the five original ones.
These effects have no influence on authentication or the retry policy.

For a usable lockscreen, follow [lockscreen setup](docs/lockscreen.md), then run:

```sh
./session-stack auth-check
./session-stack check
./session-stack lock
```

`auth-check` uses real PAM in an ordinary window. `lock` secures the compositor.
Password is the default. To enable Face ID alongside it:

```sh
SESSION_STACK_AUTH_METHODS=password-face ./session-stack auth-check
SESSION_STACK_AUTH_METHODS=password-face ./session-stack lock
```

Copy `lock.toml` to `lock.local.toml` to save your choice. Set `face = "auto"` and
leave `fingerprint = "off"`. Auto detection checks the backend, device and account
enrollment before offering a method. Login has its own `greeter.local.toml` and
resolves capabilities for each account when staged.

For fingerprint readers, enable `fingerprint = "auto"` in `lock.local.toml`.
If fingerprint disappears when launched through UWSM or a user service, read
[fingerprint setup under UWSM](docs/lockscreen.md#fingerprint-under-uwsm).
The optional permission is never installed by the normal PAM setup.

## Choose what to install

The lock package runs on its own. Setting up the lockscreen does not change your
login manager.

The full package adds a user picker, manual username entry, session selection,
and greetd session launch. Its installation and ReGreet rollback instructions
are in `docs/login.md`. Login activation is explicit and separate from lock setup.

Typing wakes the screen and enters your first character. Press Enter during
wake to submit once the prompt opens. Editing the draft or pressing Escape
cancels the queued submission. All monitors share the
same input, which clears when idle. Both modes support portrait layouts, reduced
motion and the switchboard animation.
Additional authentication prompts stay in the existing PAM conversation.
Escape clears input. ICEbreaker recovery returns to authentication and replaces
destroyed processes in the animation.

## Development

See [development notes](docs/development.md) for ownership, checks and exports.
See the [changelog](CHANGELOG.md) for release changes and known limitations.
No framework or browser runtime is needed.

The automated checks cover authentication state, input, greetd protocol exchanges
and isolated installation/rollback. They do not replace testing with real PAM,
the compositor and your hardware.

## License

Project code is [MIT licensed](LICENSE). This is an unofficial fan project.
See [third-party notices](THIRD_PARTY.md) for references and dependency licenses.
