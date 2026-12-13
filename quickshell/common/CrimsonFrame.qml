pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme

Item {
    id: frame
    anchors.fill: parent
    property bool power: false
    property bool warning: false
    property bool granted: false
    property bool showClock: true
    signal back()
    readonly property color red: granted ? Theme.ink : Theme.host
    readonly property color ink: Theme.ink
    readonly property color beige: Theme.paper
    readonly property color muted: Theme.muted
    readonly property color edge: Theme.edge
    property date now: new Date()
    FontLoader { source: "chakrapetch.woff2" }
    FontLoader { source: "sharetechmono.woff2" }
    FontLoader { source: "silkscreen.woff2" }
    FontLoader { source: "permanentmarker.woff2" }
    Timer {
        interval: Math.max(1000,60000-frame.now.getTime()%60000)
        running: frame.visible; repeat: true
        onTriggered: frame.now = new Date()
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#140e15" }
            GradientStop { position: .42; color: "#1d1018" }
            GradientStop { position: 1; color: Theme.background }
        }
    }
    SwitchboardPath {
        path: "M70 121H" + (frame.width-70) + "M70 " + (frame.height-35) + "H" + (frame.width-70)
        stroke: frame.edge; thickness: 1.5
    }
    Repeater {
        model: 4
        SwitchboardPath {
            required property int index
            x: index % 2 ? frame.width - 47 : 47
            y: index < 2 ? 48 : frame.height - 49
            path: "M-6 0H6M0 -6V6"
            stroke: frame.red; thickness: 1.5
        }
    }
    SwitchboardPath {
        x: 80; y: 57
        path: "M0 0H66V50H52V20L36 50H30L14 20V50H0ZM21 9L33 29L45 9Z"
        fill: frame.red; stroke: "transparent"
    }
    Text {
        renderType: Text.CurveRendering
        x: 158; y: 43; width: 249; height: 59
        font.family: Theme.display; font.pixelSize: 45; font.letterSpacing: 1.9
        verticalAlignment: Text.AlignVCenter
        text: "MILITECH"; color: frame.red
    }
    Text {
        renderType: Text.CurveRendering
        x: 161; y: 96; font.family: Theme.mono; font.pixelSize: 12; font.letterSpacing: 2.45
        text: "BATTLEFIELD CONTROL SYSTEMS"; color: frame.red
    }
    Column {
        visible: !frame.warning && frame.width >= 1250
        y: 60; anchors.horizontalCenter: parent.horizontalCenter
        Text {
            renderType: Text.CurveRendering
            anchors.horizontalCenter: parent.horizontalCenter
            text: "MILITECH OS   /   V.10"; color: frame.red
            font.family: Theme.display; font.pixelSize: 19; font.letterSpacing: 2.1
        }
        Text {
            renderType: Text.CurveRendering
            anchors.horizontalCenter: parent.horizontalCenter
            text: "AUTHORIZED PERSONNEL ONLY"; color: frame.muted
            font.family: Theme.mono; font.pixelSize: 13; font.letterSpacing: 2.7
        }
    }
    Text {
        renderType: Text.CurveRendering
        visible: frame.showClock
        anchors.right: parent.right; anchors.rightMargin: 79; y: 43; height: 62
        verticalAlignment: Text.AlignVCenter
        text: Qt.formatTime(frame.now,"HH:mm"); color: frame.beige
        font.family: Theme.display; font.pixelSize: 42; font.letterSpacing: 1
    }
    Text {
        renderType: Text.CurveRendering
        anchors.right: parent.right; anchors.rightMargin: 79; y: 96
        text: Qt.formatDate(frame.now,"dd MMM yyyy").toUpperCase()+"  ·  LOCAL"; color: frame.muted
        font.family: Theme.mono; font.pixelSize: 14
    }
    Item {
        x: frame.width-417; y: 56; width: 162; height: 43
        visible: frame.power
        SwitchboardPath {
            path: "M0 8L8 0H162V35L154 43H0Z"
            stroke: backArea.containsMouse ? frame.ink : frame.muted
            thickness: 1.5; fill: "#22121b"
        }
        SwitchboardPath { path: "M32 22H12l9-9M12 22l9 9"; stroke: frame.beige; thickness: 2.6 }
        Text {
            renderType: Text.CurveRendering
            x: 47; anchors.verticalCenter: parent.verticalCenter
            text: "BACK  ESC"; color: frame.beige; font.family: Theme.mono; font.pixelSize: 18; font.letterSpacing: 1.8
        }
        MouseArea { id: backArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: frame.back() }
    }
    Item {
        visible: !frame.power && frame.width >= 1250
        x: frame.width-405; y: 64
        Repeater {
            model: 134
            Rectangle {
                required property int index
                x: index; width: 1; height: 25; color: frame.red
                visible: index%7===0 || index%11===1 || index%5<2
            }
        }
        Text { renderType: Text.CurveRendering; y: 30; text: "MT / 04-077-B"; font.family: Theme.mono; font.pixelSize: 14; font.letterSpacing: 1.7; color: frame.muted }
    }
}
