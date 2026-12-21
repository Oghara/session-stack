pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck
import "Timeline.js" as Timeline

Item {
    id: spine

    required property var frame
    required property var layout
    required property bool animate
    required property int watched
    required property bool inspecting

    property bool cinematic: animate

    readonly property real rail: layout.rail - y
    readonly property var route: frame.route
    readonly property color ink: frame.tracing ? Theme.danger : Theme.ink
    readonly property real port: layout.accessY - y

    y: layout.boardY
    opacity: Timeline.span(frame.t, 0.33, 0.85)

    // Two cables on each side of the core, with the credential path in the middle.
    Repeater {
        model: 4
        Item {
            id: socket
            required property int index

            readonly property int side: index % 2 ? 1 : -1
            readonly property bool spare: index === Deck.BREAKER
            readonly property real lane: 800 + side * (index < 2 ? 248 : 446)
            readonly property real row: spine.layout.rows[Math.floor(index / 2)] + 33
            readonly property real topY: index < 2 ? 279 : 391
            readonly property bool lost: !spare && spine.frame.links[index].lost
            readonly property bool hit: !spare
                && (spine.frame.threats.includes(index) || spine.frame.probe === index)
            readonly property bool chosen: spine.watched === index || hit
            readonly property color pen: {
                if (spare)
                    return spine.route.patch ? Theme.ink : Theme.host;
                if (lost || hit)
                    return Theme.danger;
                return Theme.daemonColors[index];
            }

            opacity: spine.watched < 0 || chosen || spare ? 1 : 0.38

            CrimsonLink {
                route: "M" + (800 + socket.side * 116) + " " + socket.topY
                    + "H" + (socket.lane - socket.side * 20) + "l" + (socket.side * 20) + " 20V"
                    + (socket.index < 2 ? socket.row - 54 : socket.row)
                    + (socket.index < 2 ? "" : "h" + (-socket.side * 46))
                ink: socket.pen
                hot: socket.chosen || (socket.spare && spine.route.patch > 0)
                strength: {
                    if (socket.spare)
                        return 0.25 + 0.75 * spine.route.patch;
                    return socket.lost ? 0.25 : 1;
                }
                dashed: socket.lost || (socket.spare && !spine.route.patch)
                animate: spine.animate && !spine.frame.sessionOpen && !socket.lost
                    && (!socket.spare || spine.route.patch > 0)
                reverse: !socket.hit
                hostile: socket.hit
                stream: socket.spare ? spine.route.patch > 0 : spine.frame.assist === socket.index
            }

            Item {
                x: socket.lane
                y: socket.topY + 55

                Rectangle {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    rotation: 45
                    color: Theme.background
                    border.color: socket.pen
                    border.width: 2
                    Rectangle {
                        anchors.centerIn: parent
                        width: 6
                        height: 6
                        color: socket.pen
                    }
                }

                DeckText {
                    x: {
                        const onLeft = socket.index < 2 ? socket.side < 0 : socket.side > 0;
                        return onLeft ? -150 : 20;
                    }
                    y: -11
                    width: 130
                    height: 22
                    horizontalAlignment: Text.AlignHCenter
                    color: socket.pen
                    font.pixelSize: 16
                    text: socket.spare ? "AUX–04" : spine.frame.tasks[socket.index].target
                }

                CrimsonProtocol {
                    daemonIndex: socket.index
                    frame: spine.frame
                    animate: spine.cinematic
                }
            }
        }
    }

    CrimsonLink {
        route: "M800 456V" + spine.port
        ink: spine.ink
        hot: spine.frame.breaching || spine.frame.recovering
        animate: spine.animate && !spine.frame.sessionOpen && !spine.frame.denied
        reverse: spine.frame.tracing
        hostile: spine.frame.tracing
    }

    Repeater {
        model: 2
        CrimsonLink {
            required property int index
            readonly property int side: index ? 1 : -1
            route: "M" + (800 + side * 395) + " " + (spine.layout.rows[1] + 33)
                + "h" + side * 80 + "V" + (spine.rail - 14) + "l" + (-side * 14) + " 14H800"
            ink: spine.ink
            hot: spine.inspecting
            strength: Math.max(spine.route.uplink, index ? spine.route.patch : 0)
            visible: strength > 0
            animate: spine.animate
            reverse: !spine.frame.tracing
            hostile: spine.frame.tracing
        }
    }

    Item {
        x: 800
        y: spine.rail

        SwitchboardPath {
            path: "M-185 -16H185V16H-185Z"
            stroke: spine.ink
            fill: Theme.terminal.base
        }

        DeckText {
            anchors.centerIn: parent
            color: spine.ink
            font.pixelSize: 20
            text: {
                if (spine.frame.sessionOpen)
                    return "DECK   //   RELEASED";
                if (spine.route.patch)
                    return "DECK   //   AUX BRIDGE";
                if (spine.route.sealed)
                    return "DECK   //   LOCAL ONLY";
                return "DECK   //   " + spine.frame.hops + " HOPS   " + spine.route.ms + " ms";
            }
        }
    }
}
