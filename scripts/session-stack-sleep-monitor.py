#!/usr/bin/python3
"""Report logind sleep transitions to the lock instance that owns this process."""

import signal
import sys

from gi.repository import Gio, GLib, GLibUnix


def main() -> int:
    try:
        proxy = Gio.DBusProxy.new_for_bus_sync(
            Gio.BusType.SYSTEM,
            Gio.DBusProxyFlags.DO_NOT_AUTO_START,
            None,
            "org.freedesktop.login1",
            "/org/freedesktop/login1",
            "org.freedesktop.login1.Manager",
            None,
        )
    except GLib.Error as error:
        print(f"Could not connect to logind: {error.message}", file=sys.stderr)
        return 1
    if not proxy.get_name_owner():
        print("logind is unavailable", file=sys.stderr)
        return 1

    loop = GLib.MainLoop()
    service_lost = False

    def sleep_changed(_proxy, _sender, name, parameters):
        if name == "PrepareForSleep":
            print("sleep" if parameters.unpack()[0] else "resume", flush=True)

    def owner_changed(_proxy, _property):
        nonlocal service_lost
        # Losing the subscription can miss the wake event. Let the launcher recover.
        service_lost = True
        loop.quit()

    proxy.connect("g-signal", sleep_changed)
    proxy.connect("notify::g-name-owner", owner_changed)
    # Do not interpret the initial PreparingForSleep=false value as a resume:
    # the launcher may already have paused authentication before logind starts sleep.
    print("ready", flush=True)

    def stop():
        loop.quit()
        return GLib.SOURCE_REMOVE

    for stop_signal in (signal.SIGTERM, signal.SIGINT):
        GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, stop_signal, stop)
    loop.run()
    return 1 if service_lost else 0


if __name__ == "__main__":
    raise SystemExit(main())
