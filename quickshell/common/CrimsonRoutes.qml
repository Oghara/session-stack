pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline

Item {
    id: routes

    required property var layout
    required property var frame
    required property bool animate
    required property int watched
    required property bool inspecting

    property bool cinematic: animate

    readonly property real rail: layout.rail
    readonly property var deck: layout.deck
    readonly property var network: frame.route
    readonly property color ink: inspecting ? Theme.terminal.text : Theme.ink
    readonly property real t: frame.t
    readonly property real breakerShift: cinematic ? 9 * network.patch : 0
    readonly property real railOpacity: frame.booting ? Timeline.span(t, 0.02, 0.4) : 1

    readonly property string status: {
        if (frame.sessionOpen)
            return "RELEASED";
        if (network.sealed)
            return "LOCAL ONLY";
        if (network.patch > 0 && network.uplink < 1)
            return "AUX BRIDGE";
        if (network.traced)
            return "TRACE  " + frame.hops + "/3";
        if (network.uplink < 1)
            return "LINKING";
        return frame.hops + " HOPS  " + network.ms + " ms";
    }

    // The deck's own rail. It stays lit when the route is cut.
    Item {
        id: localRail
        opacity: routes.railOpacity
        x: 800
        y: routes.rail
        readonly property real reach: 650 + routes.layout.spread

        Repeater {
            model: 2
            Item {
                id: side
                required property int index
                transform: Scale {
                    xScale: side.index === 0 ? -1 : 1
                }
                Rectangle {
                    x: 136
                    y: -1
                    width: localRail.reach - 136
                    height: 2
                    color: routes.ink
                    opacity: 0.72
                }
                SwitchboardPath {
                    x: 142
                    path: "M0 5l5 -10M8 5l5 -10M16 5l5 -10"
                    stroke: routes.ink
                    thickness: 2.4
                }
            }
        }

        SwitchboardPath {
            path: "M-136 -5l8 -8H136V5l-8 8H-136Z"
            fill: Theme.terminal.base
            stroke: routes.ink
            thickness: routes.inspecting ? 2.4 : 1.4
        }

        DeckText {
            anchors.centerIn: parent
            color: routes.ink
            font.pixelSize: 15
            font.letterSpacing: 1.2
            text: "DECK  //  " + routes.status
        }
    }

    // Cables from the deck to the cards. The two cards on the left share one.
    // The last is ICEbreaker's and only connects during a recovery.
    Repeater {
        model: 3
        Item {
            id: cable
            required property int index

            readonly property bool spare: index === 2
            readonly property int direction: index === 0 ? 1 : -1
            readonly property int slot: spare ? 3 : index
            readonly property real lane: [94, 1506, 1474][index] - direction * routes.layout.margin
            readonly property real cardX: routes.layout.cards[slot] + [-4, 280, 275][index]
                - (spare ? routes.breakerShift : 0)
            readonly property real cardY: routes.layout.boardY
                + routes.layout.boardScale * (routes.layout.rows[spare ? 1 : 0] + 40)
            readonly property real split: routes.layout.boardY
                + routes.layout.boardScale * (routes.layout.rows[1] + 40)
            readonly property real railX: [150, 1450, 1391][index] - direction * routes.layout.spread
            readonly property bool hot: spare
                ? routes.network.patch > 0
                : (routes.inspecting || routes.watched === index || (index === 0 && routes.watched === 2))
            readonly property color pen: {
                if (spare)
                    return Theme.ink;
                return routes.network.traced ? Theme.danger : routes.ink;
            }
            readonly property real extent: spare
                ? Math.min(1, routes.network.patch * 1.7)
                : routes.network.uplink
            readonly property string line: "M" + railX + " " + routes.rail + (spare ? "l12 -12" : "")
                + "H" + (lane + direction * 11) + "l" + (-direction * 11) + " -11V" + (cardY + 16)
                + "l" + (direction * 16) + " -16H" + cardX

            Rectangle {
                x: cable.railX - 4
                y: routes.rail - 4
                width: 8
                height: 8
                color: Theme.terminal.base
                border.color: cable.extent > 0 ? cable.pen : Theme.ink
                border.width: 1.6
                opacity: routes.railOpacity
            }

            Item {
                // Clip from the top, so a dropped link shrinks back to the deck.
                clip: true
                x: Math.min(cable.lane, cable.cardX, cable.railX) - 18
                width: Math.max(cable.lane, cable.cardX, cable.railX) - x + 18
                height: (routes.rail - cable.cardY + 32) * cable.extent
                y: routes.rail + 12 - height
                visible: cable.extent > 0

                CrimsonLink {
                    x: -parent.x
                    y: -parent.y
                    route: cable.line
                    ink: cable.pen
                    hot: cable.hot
                    strength: cable.hot ? 1 : 0.68
                    animate: routes.animate
                    period: cable.spare ? 690 : 1580
                    hostile: !cable.spare && routes.network.traced
                    reverse: hostile
                }

                Item {
                    visible: cable.index === 0 && parent.y <= cable.split
                    x: -parent.x
                    y: -parent.y

                    CrimsonLink {
                        route: "M" + cable.lane + " " + cable.split + "H" + (routes.layout.cards[2] - 4)
                        ink: cable.pen
                        hot: cable.hot
                        strength: 0.8
                        animate: routes.animate
                        period: 850
                        reverse: routes.network.traced
                        hostile: routes.network.traced
                    }
                    Rectangle {
                        x: cable.lane - 4
                        y: cable.split - 4
                        width: 8
                        height: 8
                        color: cable.pen
                    }
                }
            }

            Rectangle {
                x: cable.cardX - 3
                y: cable.cardY - 4
                width: 6
                height: 8
                color: cable.pen
                visible: cable.extent === 1
            }
        }
    }

    Item {
        y: routes.layout.boardY
        transform: Scale {
            yScale: routes.layout.boardScale
        }

        Repeater {
            model: 4
            Item {
                id: wire
                required property int index

                readonly property bool spare: index === 3
                readonly property bool focused: routes.frame.threats.includes(index)
                    || routes.frame.assist === index
                readonly property bool hot: spare
                    ? patching
                    : (focused || routes.watched === index || routes.frame.probe === index)
                readonly property int direction: index % 2 ? -1 : 1
                readonly property real joint: routes.layout.ports[index % 2]
                readonly property real bend: joint + direction * (60 + routes.layout.spread * 0.24)
                readonly property real cardY: routes.layout.rows[Math.floor(index / 2)] + 40
                readonly property real coreY: index > 1 ? 399 : 282
                readonly property real cardX: routes.layout.cards[index] + (direction === 1 ? 275 : 0)
                    - (spare ? routes.breakerShift : 0)
                readonly property var task: spare ? null : routes.frame.tasks[index]
                readonly property bool patching: routes.network.patch > 0
                readonly property real bridge: Timeline.span(routes.network.patch, 0.55, 1)
                readonly property bool hostile: !spare
                    && (task.danger || routes.frame.threats.includes(index) || routes.frame.probe === index)

                readonly property color pen: {
                    if (spare)
                        return patching ? Theme.ink : Theme.host;
                    if (routes.frame.probe === index)
                        return Theme.warning;
                    if (hostile)
                        return Theme.danger;
                    if (routes.frame.sessionOpen)
                        return Theme.terminal.dim;
                    return routes.frame.links[index].connected ? Theme.daemonColors[index] : Theme.host;
                }

                readonly property string status: {
                    if (spare) {
                        if (routes.frame.recovering)
                            return patching ? "PATCHING" : "SEALED";
                        if (routes.frame.denied)
                            return "ISOLATED";
                        return routes.frame.patching ? "OFFLINE" : "SEALED";
                    }
                    if (routes.frame.sessionOpen)
                        return "RELEASED";
                    return routes.frame.daemons[index].dead ? "HOST CTRL" : task.label;
                }

                property real emphasis: {
                    if (hot || spare)
                        return 1;
                    if (routes.watched >= 0)
                        return 0.38;
                    return routes.frame.target >= 0 ? 0.62 : 1;
                }

                Behavior on emphasis {
                    enabled: routes.animate
                    NumberAnimation {
                        duration: 180
                    }
                }

                opacity: (routes.frame.booting
                    ? Timeline.span(routes.t, 0.33 + index * 0.15, 0.78 + index * 0.15)
                    : 1) * emphasis

                CrimsonLink {
                    visible: !wire.spare || wire.bridge > 0
                    route: "M" + wire.cardX + " " + wire.cardY + "H" + wire.bend
                        + "L" + (wire.bend + Math.abs(wire.cardY - wire.coreY) * wire.direction) + " "
                        + wire.coreY
                        + "H" + (800 - wire.direction * 37)
                    ink: wire.pen
                    hot: wire.hot
                    reverse: wire.hostile
                    hostile: wire.hostile
                    strength: {
                        if (wire.spare)
                            return wire.bridge;
                        if (wire.task.danger && !routes.frame.daemons[wire.index].running)
                            return 0.24;
                        return 1;
                    }
                    dashed: !wire.spare && routes.frame.daemons[wire.index].dead
                    animate: routes.animate && !routes.frame.sessionOpen
                        && (wire.spare ? wire.patching : routes.frame.daemons[wire.index].running)
                    period: wire.hostile ? 730 : 1460 + wire.index * 147
                    stream: wire.spare ? wire.patching : routes.frame.assist === wire.index
                }

                Item {
                    x: wire.joint
                    y: wire.cardY

                    Rectangle {
                        x: -13
                        y: -13
                        width: 26
                        height: 26
                        color: Theme.background
                        border.color: wire.pen
                        border.width: 1.6
                        Rectangle {
                            anchors.centerIn: parent
                            width: 10
                            height: 10
                            rotation: 45
                            color: wire.pen
                        }
                    }

                    CrimsonProtocol {
                        daemonIndex: wire.index
                        frame: routes.frame
                        animate: routes.cinematic
                    }

                    DeckText {
                        width: 224
                        x: -112 + wire.direction * 9
                        y: -55
                        horizontalAlignment: Text.AlignHCenter
                        text: wire.spare
                            ? (routes.frame.recovering ? "BACKDOOR" : "EJECTION BUS")
                            : wire.task.target
                        font.pixelSize: 15
                        font.letterSpacing: 1
                        color: Theme.paper
                    }

                    DeckText {
                        x: -110
                        width: 220
                        y: 24
                        horizontalAlignment: Text.AlignHCenter
                        text: wire.status
                        color: wire.pen
                        font.pixelSize: 14
                        font.letterSpacing: 1.3
                    }

                    Rectangle {
                        readonly property real pulse: wire.spare || !routes.cinematic
                            ? 0
                            : routes.frame.links[wire.index].flash
                        visible: pulse > 0
                        anchors.centerIn: parent
                        width: 32 + 45 * (1 - pulse)
                        height: width
                        radius: width / 2
                        border.color: wire.pen
                        color: "transparent"
                        opacity: pulse
                        border.width: 2
                    }
                }
            }
        }

        CrimsonLink {
            visible: routes.frame.recovering && routes.network.patch > 0
            // Bend around both socket labels before dropping to the recovery rail.
            route: "M" + (routes.layout.ports[1] - 11) + " " + (routes.layout.rows[1] + 50)
                + "l-9 9h-33l-10 10V526l-11 11H" + (routes.layout.ports[0] + 74)
                + "l-11 -11V" + (routes.layout.rows[1] + 69) + "l-10 -10h-33l-9 -9"
            ink: Theme.ink
            strength: Timeline.span(routes.t, Timeline.bridgeReady, Timeline.bridgeReady + 0.68)
                * routes.network.patch
            animate: routes.animate
        }

        Item {
            id: port
            opacity: routes.frame.booting ? Timeline.span(routes.t, 0.18, 0.55) : 1

            readonly property bool sealed: routes.frame.alarm && routes.t >= Timeline.lastProxyLost
            readonly property bool assault: routes.frame.breaching && routes.frame.iceIntegrity > 0
            readonly property color pen: {
                if (routes.frame.sessionOpen)
                    return Theme.ink;
                if (sealed)
                    return Theme.danger;
                if (assault)
                    return Theme.violet;
                const contested = routes.frame.fighting && !routes.frame.breaching
                    && !routes.frame.recovering;
                return contested || routes.t < Timeline.inputRestored ? Theme.host : Theme.ink;
            }

            CrimsonLink {
                route: "M800 432V" + ((routes.layout.accessY - routes.layout.boardY)
                    / routes.layout.boardScale + 1)
                ink: port.pen
                animate: routes.animate && routes.frame.fighting && !routes.frame.sessionOpen
                    && !routes.network.sealed
                hostile: routes.network.traced
                reverse: !routes.frame.breaching && !routes.frame.recovering
                period: port.assault ? 330 : 980
            }

            Rectangle {
                x: 788
                y: 496
                width: 24
                height: 24
                color: Theme.background
                border.color: port.pen
                border.width: 2

                Rectangle {
                    anchors.centerIn: parent
                    width: 12
                    height: 12
                    color: port.pen
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 39
                    height: 39
                    radius: 20
                    color: "transparent"
                    visible: routes.frame.fighting
                    opacity: routes.frame.iceIntegrity
                    border.color: Theme.danger
                    border.width: 2

                    SwitchboardPath {
                        x: 19
                        y: 19
                        path: "M-19 -14h-6v28h6M19 -14h6v28h-6"
                        stroke: Theme.danger
                        thickness: 3
                    }
                }
            }

            DeckText {
                x: 545
                width: 210
                y: 495
                horizontalAlignment: Text.AlignRight
                text: "CREDENTIAL PORT"
                color: Theme.muted
                font.pixelSize: 16
                font.letterSpacing: 1.1
            }

            DeckText {
                x: 845
                y: 495
                font.pixelSize: 16
                font.letterSpacing: 1.1
                color: port.pen
                text: {
                    if (routes.frame.sessionOpen)
                        return "OPEN";
                    if (routes.frame.breaching)
                        return port.assault ? "BREACHING" : "OPENING";
                    if (port.sealed)
                        return "SEALED";
                    if (routes.frame.recovering)
                        return "RESTORING";
                    if (routes.frame.fighting)
                        return "CONTESTED";
                    return routes.t < Timeline.inputRestored ? "SEALED" : "READY";
                }
            }
        }
    }
}
