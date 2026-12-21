pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck

// Proxy chain view inside the ~/route monitor pane.
Item {
    id: chain

    required property var frame
    required property bool animate
    required property int hop
    required property int overHop
    required property bool replaced

    readonly property var routeState: frame.route
    readonly property bool chasing: routeState.traced
    readonly property bool down: routeState.sealed || frame.sessionOpen
    readonly property real spacing: 316 / (frame.hops + 1)
    readonly property color ink: down
        ? Theme.terminal.rule
        : (hop >= 0 ? Theme.terminal.text : Theme.ink)
    readonly property real last: 74 + frame.hops * spacing

    signal hopHovered(int slot)
    signal hopExited(int slot)
    signal hopClicked(int slot)

    Rectangle {
        x: 65
        y: 60
        width: 335
        height: 2
        color: chain.ink
        visible: chain.frame.hops > 0
        opacity: 0.62
    }

    // Usually a packet going from the deck to MT. During a trace it is ICE,
    // coming from MT toward the last live proxy.
    Item {
        visible: chain.frame.hops > 0
        property real phase: 0

        NumberAnimation on phase {
            from: 0
            to: 1
            duration: 1900
            loops: Animation.Infinite
            running: chain.visible && chain.animate && !chain.chasing && chain.frame.hops > 0
        }

        x: chain.chasing
            ? 399 - (399 - chain.last) * chain.routeState.progress
            : 68 + 329 * phase
        y: 61
        opacity: chain.chasing ? 1 : Math.min(1, phase * 12, (1 - phase) * 12)

        SwitchboardPath {
            path: chain.chasing ? "M12 -5L5 0L12 5M3 -5L-4 0L3 5" : "M-7 -5L0 0L-7 5"
            stroke: chain.chasing ? Theme.danger : Theme.terminal.text
            thickness: 2.6
        }
    }

    SwitchboardPath {
        x: 8
        y: 45
        path: "M0 6L6 0H57V26L51 32H0Z"
        fill: Theme.terminal.shade
        stroke: Theme.ink

        DeckText {
            x: 10
            height: 32
            text: "DECK"
            font.pixelSize: 16
        }
    }

    SwitchboardPath {
        x: 400
        y: 45
        path: "M0 6L6 0H56V26L50 32H0Z"
        fill: Theme.terminal.shade
        stroke: Theme.host

        DeckText {
            x: 19
            height: 32
            text: "MT"
            color: Theme.host
        }
    }

    Repeater {
        model: 3
        Item {
            id: proxy
            required property int index

            readonly property var node: chain.routeState.hops[index]
            readonly property bool selected: chain.hop === index
                && (!chain.replaced || chain.overHop === index)
            readonly property color pen: {
                if (node.burned)
                    return Theme.danger;
                if (node.targeted || node.status === "DELAYED")
                    return Theme.warning;
                return node.live ? Theme.ink : Theme.terminal.dim;
            }

            x: node.live ? 74 + chain.spacing * (index + 1) : 153 + 79 * index
            y: 61
            opacity: node.live || chain.down ? 1 : 0
            enabled: node.live || chain.down

            Behavior on x {
                enabled: chain.animate
                NumberAnimation {
                    duration: 260
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on opacity {
                enabled: chain.animate
                NumberAnimation {
                    duration: 120
                }
            }

            SwitchboardPath {
                path: "M-33 -6L-27 -12H33V6L27 12H-33Z"
                stroke: proxy.pen
                fill: {
                    if (proxy.selected)
                        return "#1c3e55";
                    return proxy.node.burned ? "#331721" : Theme.terminal.shade;
                }
                thickness: proxy.selected ? 2.5 : 1.4
            }

            DeckText {
                anchors.centerIn: parent
                text: proxy.node.id
                color: proxy.pen
                font.pixelSize: 16
            }

            DeckText {
                x: -39
                width: 78
                y: -31
                height: 18
                horizontalAlignment: Text.AlignHCenter
                text: proxy.node.name
                color: proxy.selected ? "#ffffff" : Theme.terminal.dim
                font.pixelSize: 14
            }

            DeckText {
                x: -39
                width: 78
                y: 13
                height: 18
                horizontalAlignment: Text.AlignHCenter
                text: {
                    if (proxy.node.live)
                        return proxy.node.ms + " ms";
                    return proxy.node.burned ? "LOST" : "FREE";
                }
                color: proxy.pen
                font.pixelSize: 14
            }

            SwitchboardPath {
                visible: proxy.node.burned
                path: "M-27 11L27 -11"
                stroke: Theme.danger
                thickness: 2
            }

            SwitchboardPath {
                visible: proxy.selected || proxy.node.targeted
                path: "M-37 -6v-10h8M29 -16h8v10M-37 6v10h8M29 16h8v-10"
                stroke: proxy.node.targeted ? Theme.danger : Theme.terminal.text
                thickness: 2
            }

            MouseArea {
                x: -39
                y: -30
                width: 78
                height: 60
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: chain.hopHovered(proxy.index)
                onExited: chain.hopExited(proxy.index)
                onClicked: chain.hopClicked(proxy.index)
            }
        }
    }

    DeckText {
        x: 12
        y: 93
        height: 29
        width: 306
        text: "> " + Deck.headline(chain.frame)
        color: chain.chasing ? Theme.danger : Theme.terminal.text
    }

    DeckText {
        width: 138
        x: 315
        y: 93
        height: 29
        horizontalAlignment: Text.AlignRight
        color: chain.chasing ? Theme.danger : Theme.terminal.dim
        text: {
            if (chain.frame.sessionOpen)
                return "CLEAN";
            if (chain.frame.recovering)
                return "REROUTING";
            if (chain.routeState.sealed)
                return "TRACE CUT";
            if (chain.chasing)
                return "TRACE " + Math.round(chain.frame.trace * 100) + "%";
            return chain.frame.hops ? chain.routeState.ms + " ms TOTAL" : "STAGING";
        }
    }
}
