import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: monitor
    required property bool shouldRun
    property bool ready: false
    signal stateRead(string state)
    signal failed()

    visible: false

    Process {
        id: process
        command: ["/usr/bin/python3", Quickshell.env("SESSION_STACK_SLEEP_MONITOR")]
        running: monitor.shouldRun
        stdout: SplitParser {
            onRead: state => {
                const value = String(state).trim();
                if (value === "ready") monitor.ready = true;
                else if (monitor.ready) monitor.stateRead(value);
            }
        }
        onExited: {
            monitor.ready = false;
            if (monitor.shouldRun) monitor.failed();
        }
    }

    Timer {
        interval: 3000
        running: monitor.shouldRun && !monitor.ready
        onTriggered: monitor.failed()
    }
}
