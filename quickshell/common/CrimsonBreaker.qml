pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline
import "CrimsonDeck.js" as Art

Item {
    id: breaker
    required property var frame
    required property bool animate
    property bool cinematic: animate
    signal deploy()
    width: 275; height: 82
    readonly property real t: frame.t
    readonly property bool loading: frame.state===1 && t<Art.launchTime(3)+.85
    readonly property bool salute: frame.encore && frame.payoff === "rescue"
    readonly property bool live: salute || frame.patching || frame.denied || frame.recovering || loading
    readonly property real charge: loading ? Art.span(t,Art.launchTime(3),Art.launchTime(3)+.75)
        : frame.recovering ? 1-Art.span(t,9.3,12.6) : Art.span(t,Timeline.patchStarted,Timeline.sessionReady)
    readonly property color ink: live ? Theme.ink : "#bac7e5"
    readonly property var exit: frame.departure
    readonly property string label: salute ? "GOT YOUR SIX" : exit.active ? "STAY GHOST." : frame.recovering ?
        (t<Timeline.bridgeReady?"BRIDGING":t<Timeline.residentReady?"AUX POWER":"UNPLUGGING") : frame.denied ?
        (button.containsMouse ? "DEPLOY  ↵" : "ARMED") : live ? "LOADING  "+Math.round(charge*100)+"%" : "STANDBY"
    DeckText { y: -35; text: breaker.frame.recovering ? "AUX–04  /  BRIDGE" : "AUX–04  /  LOCAL"; font.pixelSize: 14; font.letterSpacing: 1.4; color: Theme.muted }
    Item {
        anchors.fill: parent
        opacity: breaker.frame.state===1 ? Art.span(breaker.t,Art.launchTime(3),Art.launchTime(3)+.35) : 1
        transform: [
            Scale { origin.y:41; yScale:1-breaker.exit.collapse },
            Translate { x:breaker.cinematic ? -9*breaker.frame.route.patch : 0 }
        ]
        SwitchboardPath {
            path: "M0 10L10 0H275V72L265 82H0Z"
            stroke: breaker.live ? breaker.ink : Theme.terminal.rule
            fill: button.containsMouse ? "#163242" : breaker.live ? Theme.terminal.base : "#121929"
            thickness: breaker.live ? 2 : 1
        }
        SwitchboardPath {
            id: bolt; x: 16; y: 18
            rotation: breaker.salute ? -28 * Math.sin(Math.PI * Timeline.span(breaker.t, Timeline.relayBreached, Timeline.sessionReady)) : 0
            stroke: "transparent"; fill: breaker.ink
            path: "M32 0H60V4H56V8H52V12H48V16H44V20H56V24H52V28H46V32H40V36H34V40H28V44H24V40H28V36H32V32H36V28H8V24H12V20H16V16H20V12H24V8H28V4H32Z"
            SequentialAnimation on opacity {
                running: breaker.visible && breaker.animate && breaker.frame.denied
                loops: Animation.Infinite
                NumberAnimation { from: 1; to: .58; duration: 540 }
                NumberAnimation { to: 1; duration: 540 }
                onStopped: bolt.opacity=1
            }
        }
        DeckText { x: 91; y: 11; text: "ICEBREAKER"; font.family: Theme.pixel; font.pixelSize: 19; color: breaker.ink }
        DeckText { x: 91; y: 40; text: breaker.label; font.letterSpacing: 1.3; color: breaker.ink }
        Row {
            visible: breaker.live; x: 11; y: 71; spacing: 3
            Repeater {
                model: 20
                Rectangle {
                    required property int index
                    width: 9.8; height: 4; color: index<20*breaker.charge ? breaker.ink : Theme.terminal.rule
                }
            }
        }
    }
    Rectangle {
        anchors.centerIn: parent; height: 3; color: Theme.paper
        visible: breaker.exit.collapse>0; width: 275*(1-breaker.exit.erase)
    }
    Rectangle {
        objectName: "breakerAfterglow"
        anchors.centerIn: parent
        visible: breaker.exit.erase >= 1 && breaker.exit.afterglow < 1
        color: Theme.paper; width: 5; height: 5
        opacity: 1 - breaker.exit.afterglow
    }
    MouseArea {
        id: button; anchors.fill: parent
        enabled: breaker.frame.denied; hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: breaker.deploy()
    }
}
