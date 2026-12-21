"""Exercise the real logind subscription on a private bus, without system sleep."""
import os
from pathlib import Path
import selectors
import shutil
import subprocess
import tempfile
import threading
import unittest
from queue import Empty, Queue

from gi.repository import Gio, GLib


MONITOR = Path(__file__).resolve().parents[2] / 'scripts/session-stack-sleep-monitor.py'
NAME = 'org.freedesktop.login1'
PATH = '/org/freedesktop/login1'
INTERFACE = 'org.freedesktop.login1.Manager'


class SleepMonitorTests(unittest.TestCase):
    def setUp(self):
        self.bus = subprocess.Popen(
            ['dbus-daemon', '--session', '--nofork', '--print-address=1'],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        self.addCleanup(self.stop_process, self.bus)
        address = self.read_line(self.bus)
        self.address = address
        self.connection = Gio.DBusConnection.new_for_address_sync(
            address, Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT
            | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION, None, None)
        self.addCleanup(self.connection.close_sync, None)
        info = Gio.DBusNodeInfo.new_for_xml('''
            <node><interface name="org.freedesktop.login1.Manager">
              <method name="Inhibit">
                <arg type="s" direction="in"/><arg type="s" direction="in"/>
                <arg type="s" direction="in"/><arg type="s" direction="in"/>
                <arg type="h" direction="out"/>
              </method>
              <signal name="PrepareForSleep"><arg type="b"/></signal>
              <property name="PreparingForSleep" type="b" access="read"/>
            </interface></node>''')
        self.inhibitors = Queue()
        self.registration = self.connection.register_object(
            PATH, info.interfaces[0], self.inhibit,
            lambda *_args: GLib.Variant('b', False), None)
        self.addCleanup(self.connection.unregister_object, self.registration)
        self.bus_call('RequestName', GLib.Variant('(su)', (NAME, 0)))
        self.loop = GLib.MainLoop()
        self.thread = threading.Thread(target=self.loop.run, daemon=True)
        self.thread.start()
        self.addCleanup(self.stop_loop)
        self.monitor = subprocess.Popen(
            ['/usr/bin/python3', str(MONITOR)],
            env={**os.environ, 'DBUS_SYSTEM_BUS_ADDRESS': address},
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        self.addCleanup(self.stop_process, self.monitor)
        self.assertEqual(self.read_line(self.monitor), 'ready')

    @staticmethod
    def stop_process(process):
        if process.poll() is None:
            process.terminate()
        try:
            process.communicate(timeout=3)
        except subprocess.TimeoutExpired:
            process.kill()
            process.communicate(timeout=3)

    def stop_loop(self):
        self.loop.quit()
        self.thread.join(timeout=3)

    def bus_call(self, method, arguments):
        return self.connection.call_sync(
            'org.freedesktop.DBus', '/org/freedesktop/DBus',
            'org.freedesktop.DBus', method, arguments, None,
            Gio.DBusCallFlags.NONE, 2000, None)

    def read_line(self, process):
        with selectors.DefaultSelector() as selector:
            selector.register(process.stdout, selectors.EVENT_READ)
            self.assertTrue(selector.select(3), 'Timed out waiting for monitor output')
        line = process.stdout.readline().strip()
        self.assertTrue(line, 'Process exited before reporting readiness/transition')
        return line

    def inhibit(self, _bus, _sender, _path, _interface, _method, args, invocation):
        # The read end reaches EOF only when the guard releases its inhibitor.
        reader, writer = os.pipe()
        fds = Gio.UnixFDList.new()
        index = fds.append(writer)
        os.close(writer)
        self.inhibitors.put((reader, args.unpack()))
        invocation.return_value_with_unix_fd_list(GLib.Variant('(h)', (index,)), fds)

    def test_guard_releases_and_renews_delay_even_after_a_failed_lock(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            guard = root / 'session-stack-sleep-guard.py'
            shutil.copy2(MONITOR.with_name(guard.name), guard)
            for name in ('open-session-lock.sh', 'session-sleep.sh'):
                script = root / name
                script.write_text('#!/bin/bash\necho "$*"\n[[ $1 == resume-session ]]\n')
                script.chmod(0o755)
            marker = root / 'resume.success'
            marker.touch()
            child = subprocess.Popen([guard, marker], text=True,
                                     env={'DBUS_SYSTEM_BUS_ADDRESS': self.address, 'PATH': '/usr/bin'},
                                     stdout=subprocess.PIPE, stderr=subprocess.PIPE)
            self.addCleanup(self.stop_process, child)
            self.assertEqual(self.read_line(child), 'Sleep guard ready')
            reader, args = self.inhibitors.get(timeout=3)
            self.addCleanup(os.close, reader)
            self.assertEqual((args[0], args[-1]), ('sleep', 'delay'))
            with selectors.DefaultSelector() as selector:
                selector.register(reader, selectors.EVENT_READ)
                self.assertFalse(selector.select(0.05))
                self.connection.emit_signal(None, PATH, INTERFACE, 'PrepareForSleep',
                                            GLib.Variant('(b)', (True,)))
                self.assertEqual(self.read_line(child), '--prepare-sleep --defer-resume')
                self.assertTrue(selector.select(3))
                self.assertFalse(marker.exists())
            self.connection.emit_signal(None, PATH, INTERFACE, 'PrepareForSleep',
                                        GLib.Variant('(b)', (False,)))
            renewed, _ = self.inhibitors.get(timeout=3)
            self.addCleanup(os.close, renewed)
            self.assertEqual(self.read_line(child), 'resume-session')
            self.bus_call('ReleaseName', GLib.Variant('(s)', (NAME,)))
            self.assertEqual(child.wait(timeout=3), 1)
            self.assertIn('Lock preparation failed', child.stderr.read())

    def test_reports_sleep_and_resume_without_an_initial_false_resume(self):
        # The cached initial property is false; it must not cancel a launcher pause.
        with selectors.DefaultSelector() as selector:
            selector.register(self.monitor.stdout, selectors.EVENT_READ)
            self.assertFalse(selector.select(0.1))
        for sleeping, expected in ((True, 'sleep'), (False, 'resume')):
            self.connection.emit_signal(
                None, PATH, INTERFACE, 'PrepareForSleep', GLib.Variant('(b)', (sleeping,)))
            self.connection.flush_sync(None)
            self.assertEqual(self.read_line(self.monitor), expected)

    def test_losing_logind_exits_instead_of_silently_missing_resume(self):
        self.bus_call('ReleaseName', GLib.Variant('(s)', (NAME,)))
        self.assertEqual(self.monitor.wait(timeout=3), 1)

    def start_quickshell_monitor(self):
        directory = tempfile.TemporaryDirectory(prefix='session-stack-sleep-test.')
        self.addCleanup(directory.cleanup)
        root = Path(directory.name)
        shutil.copy2(MONITOR.parents[1] / 'quickshell/session-stack-lock/LockSleepMonitor.qml', root)
        (root / 'shell.qml').write_text('''
import QtQuick
import Quickshell
Scope {
    LockSleepMonitor {
        shouldRun: true
        onReadyChanged: { if (ready) console.log("SLEEP_MONITOR_READY"); }
        onStateRead: state => {
            console.log("SLEEP_MONITOR_EVENT:" + state);
            if (state === "resume") Qt.quit();
        }
        onFailed: Qt.exit(3)
    }
    Timer { interval: 5000; running: true; onTriggered: Qt.exit(4) }
}
''')
        process = subprocess.Popen(
            ['quickshell', '--path', str(root)],
            env={**os.environ, 'DBUS_SYSTEM_BUS_ADDRESS': self.address,
                 'QT_QPA_PLATFORM': 'offscreen', 'SESSION_STACK_SLEEP_MONITOR': str(MONITOR)},
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        self.addCleanup(self.stop_process, process)
        messages = Queue()

        def collect():
            for line in process.stdout:
                messages.put(line)

        reader = threading.Thread(target=collect, daemon=True)
        reader.start()
        self.addCleanup(reader.join, 3)
        # Terminate before joining the output reader during cleanup.
        self.addCleanup(process.terminate)
        output = []
        while True:
            try:
                line = messages.get(timeout=3)
            except Empty:
                self.fail('Quickshell monitor did not become ready:\n' + ''.join(output))
            output.append(line)
            if 'SLEEP_MONITOR_READY' in line:
                break
        return process, messages

    def test_native_quickshell_monitor_delivers_resume(self):
        process, messages = self.start_quickshell_monitor()
        for sleeping in (True, False):
            self.connection.emit_signal(
                None, PATH, INTERFACE, 'PrepareForSleep', GLib.Variant('(b)', (sleeping,)))
            self.connection.flush_sync(None)
        self.assertEqual(process.wait(timeout=3), 0)
        events = []
        while len(events) < 2:
            line = messages.get(timeout=3)
            if 'SLEEP_MONITOR_EVENT:' in line:
                events.append(line)
        self.assertIn('SLEEP_MONITOR_EVENT:sleep', events[0])
        self.assertIn('SLEEP_MONITOR_EVENT:resume', events[1])

    def test_native_quickshell_monitor_reports_lost_subscription(self):
        process, _messages = self.start_quickshell_monitor()
        self.bus_call('ReleaseName', GLib.Variant('(s)', (NAME,)))
        self.assertEqual(process.wait(timeout=3), 3)


if __name__ == '__main__':
    unittest.main()
