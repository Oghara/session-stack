pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: frame
    width: 1600; height: 900
    property bool power: false
    property bool warning: false
    property bool granted: false
    property bool showClock: true
    signal back()
    readonly property color red: granted ? '#73d9ff' : '#ff5360'
    readonly property color ink: '#73d9ff'
    readonly property color beige: '#ffe9df'
    readonly property color muted: '#c7a6b0'
    readonly property color edge: '#52303c'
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
            GradientStop { position: 1; color: "#110d14" }
        }
    }
    SwitchboardPath {
        path: "M70 121H1530M70 865H1530M41 48h12m-6 -6v12M1547 48h12m-6 -6v12M41 851h12m-6 -6v12M1547 851h12m-6 -6v12"
        stroke: frame.edge; thickness: 1.5
    }
    SwitchboardPath {
        x: 80; y: 57
        path: "M0 0H66V50H52V20L36 50H30L14 20V50H0ZM21 9L33 29L45 9Z"
        fill: frame.red; stroke: "transparent"
    }
    Text {
        x: 158; y: 43; width: 249; height: 59
        font.family: "Chakra Petch"; font.pixelSize: 45; font.letterSpacing: 1.9
        verticalAlignment: Text.AlignVCenter
        text: "MILITECH"; color: frame.red
    }
    Text {
        x: 161; y: 96; font.family: "Share Tech Mono"; font.pixelSize: 12; font.letterSpacing: 2.45
        text: "BATTLEFIELD CONTROL SYSTEMS"; color: frame.red
    }
    Column {
        visible: !frame.warning
        y: 60; anchors.horizontalCenter: parent.horizontalCenter
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "MILITECH OS   /   V.10"; color: frame.red
            font.family: "Chakra Petch"; font.pixelSize: 19; font.letterSpacing: 2.1
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "AUTHORIZED PERSONNEL ONLY"; color: frame.muted
            font.family: "Share Tech Mono"; font.pixelSize: 13; font.letterSpacing: 2.7
        }
    }
    Text {
        visible: frame.showClock
        anchors.right: parent.right; anchors.rightMargin: 79; y: 43; height: 62
        verticalAlignment: Text.AlignVCenter
        text: Qt.formatTime(frame.now,"HH:mm"); color: frame.beige
        font.family: "Chakra Petch"; font.pixelSize: 42; font.letterSpacing: 1
    }
    Text {
        anchors.right: parent.right; anchors.rightMargin: 79; y: 96
        text: Qt.formatDate(frame.now,"dd MMM yyyy").toUpperCase()+"  ·  LOCAL"; color: frame.muted
        font.family: "Share Tech Mono"; font.pixelSize: 14
    }
    Item {
        x: 1183; y: 56; width: 162; height: 43
        visible: frame.power
        SwitchboardPath {
            path: "M0 8L8 0H162V35L154 43H0Z"
            stroke: backArea.containsMouse ? frame.ink : frame.muted
            thickness: 1.5; fill: "#22121b"
        }
        SwitchboardPath { path: "M32 22H12l9-9M12 22l9 9"; stroke: frame.beige; thickness: 2.6 }
        Text {
            x: 47; anchors.verticalCenter: parent.verticalCenter
            text: "BACK  ESC"; color: frame.beige; font.family: "Share Tech Mono"; font.pixelSize: 18; font.letterSpacing: 1.8
        }
        MouseArea { id: backArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: frame.back() }
    }
    Item {
        visible: !frame.power
        x: 1195; y: 64
        Repeater {
            model: 134
            Rectangle {
                required property int index
                x: index; width: 1; height: 25; color: frame.red
                visible: index%7===0 || index%11===1 || index%5<2
            }
        }
        Text { y: 30; text: "MT / 04-077-B"; font.family: "Share Tech Mono"; font.pixelSize: 14; font.letterSpacing: 1.7; color: frame.muted }
    }
}
