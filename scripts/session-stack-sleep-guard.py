#!/usr/bin/python3
"""Use logind's delay inhibitor to give the launcher time to lock."""

import os
from pathlib import Path
import signal
import subprocess
import sys

from gi.repository import Gio, GLib, GLibUnix

SCRIPTS = Path(__file__).resolve().parent


class SleepGuard:
    def __init__(self, marker: Path):
        self.marker = marker
        self.loop = GLib.MainLoop()
        self.status = 0
        self.fd = None
        self.proxy = Gio.DBusProxy.new_for_bus_sync(
            Gio.BusType.SYSTEM, Gio.DBusProxyFlags.DO_NOT_AUTO_START, None,
            "org.freedesktop.login1", "/org/freedesktop/login1",
            "org.freedesktop.login1.Manager", None)
        self.proxy.connect("g-signal", self.signal_received)
        self.proxy.connect("notify::g-name-owner", self.lost_logind)

    def inhibit(self):
        result, fds = self.proxy.call_with_unix_fd_list_sync(
            "Inhibit", GLib.Variant("(ssss)", (
                "sleep", "Session Stack", "Lock before sleep", "delay")),
            Gio.DBusCallFlags.NONE, 3000, None, None)
        self.fd = fds.get(result.unpack()[0])

    def release(self):
        if self.fd is not None:
            os.close(self.fd)
            self.fd = None

    def lost_logind(self, *_):
        # Let systemd reconnect and acquire a fresh inhibitor.
        self.status = 1
        self.loop.quit()

    def signal_received(self, _proxy, _sender, name, parameters):
        if name != "PrepareForSleep":
            return
        if parameters.unpack()[0]:
            if self.fd is None:
                return
            try:
                self.marker.unlink(missing_ok=True)
            except OSError as error:
                print(f"Cannot clear resume marker: {error}", file=sys.stderr)
            try:
                subprocess.run(
                    [SCRIPTS / "open-session-lock.sh", "--prepare-sleep", "--defer-resume"],
                    check=True, timeout=12)
            except (OSError, subprocess.SubprocessError) as error:
                print(f"Lock preparation failed. logind can still sleep. {error}", file=sys.stderr)
            finally:
                self.release()
        elif self.fd is None:
            # Release and reacquire on the same thread, even if wake arrived
            # while preparation was still running.
            try:
                self.inhibit()
            except (GLib.Error, OSError) as error:
                print(f"Cannot renew sleep inhibitor: {error}", file=sys.stderr)
                self.lost_logind()
            try:
                Gio.Subprocess.new(
                    ["timeout", "--foreground", "--kill-after=1", "90",
                     str(SCRIPTS / "session-sleep.sh"), "resume-session"],
                    Gio.SubprocessFlags.NONE).wait_check_async(None, self.resumed)
            except GLib.Error as error:
                print(f"Cannot start resume helper: {error}", file=sys.stderr)

    @staticmethod
    def resumed(process, result):
        try:
            process.wait_check_finish(result)
        except GLib.Error as error:
            print(f"Session recovery failed: {error}", file=sys.stderr)

    def stop(self):
        self.loop.quit()
        return GLib.SOURCE_REMOVE

    def run(self):
        for sig in (signal.SIGTERM, signal.SIGINT):
            GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, sig, self.stop)
        self.inhibit()
        print("Sleep guard ready", flush=True)
        try:
            self.loop.run()
        finally:
            self.release()
        return self.status


if __name__ == "__main__":
    raise SystemExit(SleepGuard(Path(sys.argv[1])).run())
