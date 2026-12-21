pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline

Item {
    id: frame
    objectName: "sessionChrome"
    anchors.fill: parent
    required property var scene
    property real takeoverOpacity: 0
    property bool spoofed: false
    readonly property bool warning: scene.tracing || scene.alarm
    readonly property bool compact: width < 1560
    // Use the physical sockets. A replacement can inherit another worker's post.
    readonly property real policy: scene.nodes.policy.claim
    // Keep the landing area clear until the travelling clock is in its socket.
    readonly property real registration: Timeline.span(scene.t, Timeline.clockDocked, Timeline.clockDocked+.19)
    readonly property color brand: warning ? Theme.danger : Theme.host
    readonly property color beige: Theme.paper
    readonly property color muted: Theme.muted
    readonly property color edge: Theme.edge
    property date now: new Date()
    function localMinute(date) {
        return Math.floor(date.getTime() / 60000) - date.getTimezoneOffset();
    }
    function syncClock(reschedule = false) {
        const current = new Date();
        const changed = localMinute(current) !== localMinute(now);
        if (changed) now = current;
        if (visible && (reschedule || changed || !clockTimer.running)) {
            // Buffer 50 ms past :00 so timer jitter never wakes just before the minute flips.
            clockTimer.interval = 60000 - current.getTime() % 60000 + 50;
            clockTimer.restart();
        }
    }
    onVisibleChanged: visible ? syncClock(true) : clockTimer.stop()
    Component.onCompleted: if (visible) syncClock(true)
    FontLoader { source: "chakrapetch.woff2" }
    FontLoader { source: "sessionstackmono.woff2" }
    FontLoader { source: "silkscreen.woff2" }
    FontLoader { source: "permanentmarker.woff2" }
    // Align to the next minute so a dormant screen wakes once per minute;
    // SessionSurface calls syncClock(true) on resume to clear monotonic drift.
    Timer {
        id: clockTimer
        objectName: "clockTimer"
        repeat: false
        onTriggered: frame.syncClock(true)
    }
    SwitchboardPath {
        path: "M70 121H" + (frame.width-70) + "M70 " + (frame.height-35) + "H" + (frame.width-70)
        stroke: frame.edge; thickness: 1.5
    }
    SwitchboardPath {
        path: "M70 119H286M"+(frame.width-300)+" 119h230"
        stroke: frame.brand; thickness: 4
    }
    SwitchboardPath {
        visible: !frame.compact
        x: 333; y: 116; stroke: frame.brand; thickness: 5
        path: "M0 8l6 -8M13 8l6 -8M26 8l6 -8M39 8l6 -8M52 8l6 -8M65 8l6 -8M78 8l6 -8M91 8l6 -8M104 8l6 -8M117 8l6 -8"
    }
    Repeater {
        model: 4
        SwitchboardPath {
            required property int index
            x: index % 2 ? frame.width - 47 : 47
            y: index < 2 ? 48 : frame.height - 49
            path: "M-6 0H6M0 -6V6"
            stroke: frame.brand; thickness: 1.5
        }
    }
    // A printed asset plate stays corporate even when the deck owns every layer.
    Item {
        x: 79; y: 46
        objectName: "headerInsignia"
        Rectangle { visible: !frame.spoofed; width: 82; height: 66; color: frame.brand }
        SwitchboardPath {
            visible: !frame.spoofed
            x: 8; y: 8
            path: "M0 0H66V50H52V20L36 50H30L14 20V50H0ZM21 9L33 29L45 9Z"
            fill: Theme.background; stroke: "transparent"
        }
        DeckText {
            x: 93; y: -7; height: 59
            font.family: Theme.display; font.pixelSize: 45; font.letterSpacing: 1.9
            text: "MILITECH"; color: frame.brand
        }
        DeckText {
            x: 96; y: 48; font.pixelSize: 14; font.letterSpacing: 2.6
            text: "BATTLEFIELD SYSTEMS"; color: frame.brand
        }
    }

    Item {
        visible: !frame.warning && opacity > 0
        opacity: 1-frame.takeoverOpacity
        x: frame.width/2 + (frame.compact ? 57 : 0); y: 78
        scale: frame.compact ? .87 : 1
        DeckText {
            visible: !frame.compact || frame.policy < .5
            y: -29; anchors.horizontalCenter: parent.horizontalCenter
            text: "ACCESS CONTROL  /  MT–03"; color: frame.brand
            font.family: Theme.display; font.pixelSize: 19; font.letterSpacing: 2.1
        }
        Rectangle {
            x: -140; y: 0; width: 280; height: 27
            color: "transparent"
            DeckText {
                anchors.centerIn: parent
                text: "AUTHORIZED PERSONNEL ONLY"; color: Theme.paper
                font.pixelSize: 15; font.letterSpacing: 2
            }
        }
        // Ghost crosses out the policy and signs the crew in, in that order.
        Item {
            objectName: "policyAmendment"
            visible: frame.policy > 0
            x: -142; y: -40
            readonly property real extent: frame.compact ? 301 : 530
            clip: frame.policy < 1
            width: frame.policy*extent; height: 90
            SwitchboardPath {
                path: "M2 57Q147 46 296 50L230 54L270 55Q138 53 5 61Z"
                fill: Theme.branches[1]; stroke: "transparent"
            }
            DeckText {
                visible: !frame.compact || frame.policy >= .5
                x: frame.compact ? (284-width)/2 : 308; y: frame.compact ? 4 : 19
                rotation: frame.compact ? -3 : -7
                font.family: Theme.marker; font.pixelSize: frame.compact ? 26 : 31
                color: Theme.branches[1]
                text: frame.scene.encore ? "we were here." : frame.scene.repairs || frame.scene.recovering
                        ? "us again." : "+3 guests"
                SwitchboardPath {
                    visible: !frame.compact
                    y: parent.height - 2
                    path: "M4 0L146 1L96 6L151 5"
                    stroke: Theme.branches[1]; thickness: 2.5
                }
            }
        }
    }
    Text {
        objectName: "headerClock"
        renderType: Text.CurveRendering
        visible: frame.scene.t >= Timeline.clockDocked
        anchors.right: parent.right; anchors.rightMargin: 79; y: 43; height: 62
        verticalAlignment: Text.AlignVCenter
        text: Qt.formatTime(frame.now,"HH:mm"); color: frame.beige
        font.family: Theme.display; font.pixelSize: 42; font.letterSpacing: 1
    }
    Text {
        renderType: Text.CurveRendering
        anchors.right: parent.right; anchors.rightMargin: 79; y: 96
        opacity: frame.registration
        text: Qt.formatDate(frame.now,"dd MMM yyyy").toUpperCase()+"  ·  LOCAL"; color: frame.muted
        font.family: Theme.mono; font.pixelSize: 14
    }
    // The barcode and both cast insignia belong to the manufacturer.
    Item {
        id: serial
        objectName: "relaySerial"
        visible: !frame.compact
        opacity: frame.registration
        x: frame.width-383; y: 55
        readonly property string bars: {
            let path = "";
            for (let x=0; x<134; ++x)
                if (x%7===0 || x%11===1 || x%5<2) path += "M"+(x+.5)+" 0v30";
            return path;
        }
        SwitchboardPath { stroke: frame.brand; path: serial.bars }
        DeckText {
            objectName: "inventoryNumber"
            y: 35; font.pixelSize: 16; font.letterSpacing: 1.6
            text: "04–077 / B"; color: frame.brand
        }
    }
}
