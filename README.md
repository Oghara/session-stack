# Session Stack

A Cyberpunk-styled lock screen for Hyprland, with an optional matching login
screen for greetd. Every unlock plays out as a short netrun: a crew of daemons
breaks through Black ICE while you type your password. A wrong password burns
the crew's connection; ICEbreaker repairs the damage and lets you try again.

The animation is decoration. Authentication is handled by PAM for the lock
screen and by greetd for login, and nothing in the scene can unlock the session.

![Lock screen startup, a failed attempt, ICEbreaker recovery and a successful unlock](docs/images/lockscreen-demo.gif)

[Landscape still](docs/images/native-lock.png) · [Portrait still](docs/images/portrait-trace.png)

> [!WARNING]
> This is an experimental release. It has only been tested on Arch Linux with
> Hyprland's Lua configuration API, Qt 6.12 and QuickShell 0.3.2 built from the
> [included package recipe](packaging/quickshell-session-stack/README.md).
> Before you rely on it, keep a working TTY login and Hyprlock available and run
> the [setup and recovery checks](docs/lockscreen.md#before-enabling-automatic-locking).

## Try the preview

The preview is a normal window. It does not lock anything and does not check a
real password, so it is safe to try first.

1. Clone this repository into a permanent directory, or download the ZIP from
   **Code > Download ZIP** and extract it. Keep the `common` symlinks inside the
   QuickShell folders intact.
2. Install the [dependencies](docs/lockscreen.md#dependencies-and-setup).
3. From that directory, as your desktop user, run:

   ```sh
   ./session-stack preview        # lock screen
   ./session-stack login-preview  # login screen (not in the lock-only export)
   ```

Press any key to wake the screen. Type `demo` and press Enter to see an unlock,
or type anything else to see a rejection. After a rejection, click
**ICEbreaker** or press Enter or Space to repair the crew and try again.

| Key | Action |
| --- | --- |
| F2 / F3 / F4 | Open or close the Route, Breach or Swarm terminal |
| Arrow keys | Move through a terminal opened with F2–F4 |
| Escape | Close any open terminal or menu and clear the password field |
| F5 / F6 | Play the unlock or the rejection without typing (lock preview only) |

You can keep typing while a terminal is open.

## Explore the deck

The three terminals show the same simulated connection from different angles.
Click a header to open one.

- **Route** shows the proxy chain your connection runs through. Select a hop to
  see its callsign, latency and neighbours. Burned proxies are listed here; in
  portrait mode the register keeps the last nine.
- **Breach** shows each daemon and the target it is working on. Hover over a
  row, a daemon card or the central core to highlight its circuit. Click a daemon card to
  pin its circuit and read that crew member's note, and click again to release it.
- **Swarm** shows the bot pool. Select a dot to follow that bot by its ID.

Each repair changes the next encounter. Black ICE escalates from a single trace
to an ambush, then a simultaneous containment, then an elite rotating attack,
and the crew can reach eleven different endings. None of this affects
authentication or how many attempts you get.

## Use it as your lock screen

Follow [lockscreen setup](docs/lockscreen.md) to install the PAM files and point
Hyprlock at the same password service, then run:

```sh
./session-stack auth-check  # real password check in a normal window
./session-stack check       # verify the lock and its Hyprlock fallback
./session-stack lock        # lock the session
```

If the lock screen fails to start or crashes, Hyprlock takes over instead of
leaving the session unlocked.

Password is the default. To add Face ID (via Howrs) or a fingerprint reader
(via fprintd), test it first:

```sh
SESSION_STACK_AUTH_METHODS=password-face ./session-stack auth-check
```

To keep a setting, copy `lock.toml` to `lock.local.toml` and set `face` or
`fingerprint` to `"auto"`. Session Stack checks for the device and your
enrollment and only offers a method when both are present. Password always
stays enabled as a fallback. If the fingerprint reader disappears when the lock
is started through UWSM or a systemd user service, see
[fingerprint under UWSM](docs/lockscreen.md#fingerprint-under-uwsm).

### How input works

Typing on a dark screen wakes it without losing what you type. If you press
Enter before the prompt has opened, your password is submitted as soon as it
does; editing it or pressing Escape cancels that. All monitors share one
password field, and it clears after a period of inactivity. Extra prompts from
PAM appear in the same conversation. Portrait
displays get their own layout. Set `SESSION_STACK_LOCK_REDUCED_MOTION=1` to
skip the transition animations.

## Suspend and hibernate

`./session-stack suspend` and `./session-stack hibernate` check the lock before
requesting sleep. See [sleep setup](docs/sleep.md) for the first test, locking
on lid close and recovering a laptop screen that stays dark after wake.
Both background services are optional.

## Login screen (optional)

The same interface can replace your greetd greeter, adding an account picker,
manual username entry and desktop session selection. Setting up the lock screen
does not touch your login manager. Installing the login screen is a separate,
explicit step, and ReGreet remains as a fallback if it fails. It is
included in this repository but left out of the lock-only release export. See
[login setup](docs/login.md) for installation and rollback.

## Development

[Development notes](docs/development.md) cover how the code is organised, the
test suite and release exports. The [changelog](CHANGELOG.md) lists changes and
known limitations. There is no web framework or browser runtime involved.

The automated tests cover authentication state, input handling, the greetd
protocol and installation and rollback in isolation. They do not replace testing
with real PAM, your compositor and your hardware.

## License

Project code is [MIT licensed](LICENSE). This is an unofficial fan project.
See [third-party notices](THIRD_PARTY.md) for references and dependency licenses.
