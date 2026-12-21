pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme

Item {
    id: board

    required property var frame
    required property var layout
    required property bool animate

    property bool cinematic: animate
    property bool pending: false
    property int pinned: -1

    readonly property bool portrait: !!layout.portrait
    readonly property bool pointerActive: pointer.hovered
    readonly property real mouseX: pointer.hovered ? pointer.point.position.x - layout.margin : 0
    readonly property real mouseY: pointer.hovered
        ? (pointer.point.position.y - layout.boardY) / layout.boardScale
        : 0

    readonly property int hoveredCard: {
        for (let i = 0; i < cards.count; i++) {
            const item = cards.itemAt(i) as CrimsonDaemon;
            if (item && item.hovered)
                return i;
        }
        return -1;
    }

    readonly property int watched: {
        if (monitors.keyboard)
            return pinned;
        if (monitors.hovered >= 0)
            return monitors.hovered;
        if (core.hoveredDaemon >= 0)
            return core.hoveredDaemon;
        return hoveredCard >= 0 ? hoveredCard : pinned;
    }

    signal deploy()
    signal inspected()

    onVisibleChanged: {
        if (!visible)
            reset();
    }

    function inspectKey(key) {
        return monitors.inspectKey(key);
    }

    function stopInspection() {
        if (monitors.keyboard)
            reset();
    }

    function pin(index) {
        monitors.pinnedHop = -1;
        if (monitors.pinnedBot < 0 && pinned === index)
            pinned = -1;
        else
            pinned = index;

        if (monitors.pinnedBot >= 0 && Math.floor(monitors.pinnedBot / 32) !== index)
            monitors.pinnedBot = -1;
        inspected();
    }

    function reset() {
        monitors.reset();
        pinned = -1;
    }

    HoverHandler {
        id: pointer
        blocking: false
    }

    Item {
        x: board.layout.margin

        Loader {
            sourceComponent: board.portrait ? vertical : horizontal
        }

        Component {
            id: vertical
            CrimsonPortraitRoutes {
                cinematic: board.cinematic
                layout: board.layout
                frame: board.frame
                animate: board.animate
                watched: board.watched
                inspecting: monitors.hop >= 0
            }
        }

        Component {
            id: horizontal
            CrimsonRoutes {
                cinematic: board.cinematic
                layout: board.layout
                frame: board.frame
                animate: board.animate
                watched: board.watched
                inspecting: monitors.hop >= 0
            }
        }

        Item {
            id: field
            y: board.layout.boardY
            transform: Scale {
                yScale: board.layout.boardScale
            }

            Repeater {
                model: board.portrait ? 0 : 6
                SwitchboardPath {
                    required property int index
                    x: index % 2 ? 1524 + board.layout.margin : 76 - board.layout.margin
                    y: 166 + 175 * Math.floor(index / 2)
                    path: "M-6 0H6M0 -6V6"
                    stroke: Theme.muted
                    thickness: 1.5
                }
            }

            Repeater {
                id: cards
                model: 3
                CrimsonDaemon {
                    id: card
                    required property int index
                    objectName: "daemon" + index
                    daemonIndex: index
                    frame: board.frame
                    watched: board.watched
                    animate: board.animate
                    cinematic: board.cinematic
                    scale: board.portrait ? 1.27 : 1
                    x: board.layout.cards[index] - (index === 1 ? 2 : 4)
                    y: board.layout.rows[Math.floor(index / 2)] - 21
                    pointerActive: board.pointerActive
                    pointerX: board.mouseX - x - width / 2
                    pointerY: board.mouseY - y - height / 2
                    onPicked: daemonIndex => board.pin(daemonIndex)
                }
            }

            CrimsonBreaker {
                objectName: "breaker"
                frame: board.frame
                animate: board.animate
                cinematic: board.cinematic
                scale: board.portrait ? 1.27 : 1
                x: board.layout.cards[3]
                y: board.layout.rows[1]
                onDeploy: board.deploy()
            }

            CrimsonCore {
                id: core
                objectName: "sessionCore"
                x: 800
                y: 332
                frame: board.frame
                watched: board.watched
                animate: board.animate
                cinematic: board.cinematic
                pointerActive: board.pointerActive
                pointerX: board.mouseX - x
                pointerY: board.mouseY - y
                onPicked: daemonIndex => board.pin(daemonIndex)
            }

            Loader {
                active: board.frame.encore && !!board.frame.payoff
                x: 800
                y: 291
                sourceComponent: CrimsonExtraction {
                    objectName: "extraction"
                    frame: board.frame
                    animate: board.cinematic
                }
            }

            CrimsonSkull {
                objectName: "victorySkull"
                frame: board.frame
                animate: board.cinematic
            }
        }

        Loader {
            active: board.cinematic && (board.frame.cover >= 0
                || ["courier", "echo", "counterfeit"].includes(board.frame.incident))
            sourceComponent: CrimsonIntercept {
                objectName: "intercept"
                frame: board.frame
                layout: board.layout
            }
        }

        CrimsonMonitors {
            id: monitors
            objectName: "monitors"
            stackHeight: board.portrait ? board.layout.deck.height : 0
            x: board.layout.deck.x
            y: board.layout.deck.y
            transform: Scale {
                xScale: board.layout.deck.sx
                yScale: board.layout.deck.sy
            }
            frame: board.frame
            watched: board.watched
            animate: board.animate
            cinematic: board.cinematic
            onPicked: daemonIndex => board.pin(daemonIndex)
            onKeyboardPicked: daemonIndex => board.pinned = daemonIndex
            onRoutePicked: board.pinned = -1
            onInspected: board.inspected()
        }
    }

    CrimsonMarginalia {
        frame: board.frame
        layout: board.layout
        pinned: board.pinned
        animate: board.animate
    }

    Item {
        id: alarm
        visible: board.frame.alarm || board.frame.tracing
        x: board.width / 2 + (board.portrait ? 52 : 0)
        y: 76
        scale: board.portrait ? 0.83 : 1

        readonly property color ink: Theme.danger

        // Busy bar while PAM decides. It must not hint at the result.
        Rectangle {
            visible: board.pending
            y: 25
            x: -158
            width: 316
            height: 3
            color: Theme.edge

            Rectangle {
                id: hold
                x: 133
                width: 50
                height: 3
                color: Theme.warning

                SequentialAnimation on x {
                    running: board.animate && board.pending
                    loops: Animation.Infinite
                    NumberAnimation {
                        from: 0
                        to: 266
                        duration: 960
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        to: 0
                        duration: 960
                        easing.type: Easing.InOutSine
                    }
                    onStopped: hold.x = 133
                }
            }
        }

        SwitchboardPath {
            path: "M-183 -11L-173 -21H183V11L173 21H-183Z"
            stroke: alarm.ink
            fill: board.frame.alarm ? alarm.ink : "#241b17"
            thickness: 1.6
        }

        SwitchboardPath {
            x: -151
            path: board.frame.alarm
                ? "M0 -15L16 13H-16ZM0 -6V4M0 7V10"
                : "M-10 0a10 10 0 1 1 20 0a10 10 0 1 1 -20 0M0 -16V-6M0 6V16M-16 0H-6M6 0H16"
            stroke: board.frame.alarm ? Theme.background : alarm.ink
            thickness: 2.4
        }

        DeckText {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: 18
            color: board.frame.alarm ? Theme.background : alarm.ink
            font.family: Theme.display
            font.pixelSize: 23
            font.letterSpacing: 2.8
            text: {
                if (board.frame.alarm)
                    return "SECURITY ALARM";
                if (board.pending)
                    return "TRACE STALLED";
                return ["TRACE DETECTED", "AMBUSH", "CONTAINMENT", "ELITE ICE"][board.frame.tier - 1];
            }
        }

        Repeater {
            model: 2
            Item {
                id: side
                required property int index
                visible: board.frame.alarm && !board.portrait
                opacity: 0.78
                transform: Scale {
                    xScale: side.index ? -1 : 1
                }

                SequentialAnimation on opacity {
                    running: side.visible && board.animate
                    loops: Animation.Infinite
                    NumberAnimation {
                        from: 0.94
                        to: 0.38
                        duration: 790 - 90 * board.frame.tier
                    }
                    NumberAnimation {
                        to: 0.94
                        duration: 790 - 90 * board.frame.tier
                    }
                }

                Repeater {
                    model: 5 + board.frame.tier * 2
                    SwitchboardPath {
                        required property int index
                        x: -220 - index * 12
                        y: -10
                        path: "M0 0l-10 21"
                        stroke: alarm.ink
                        thickness: 5
                    }
                }

                SwitchboardPath {
                    x: 47 - board.width / 2
                    y: board.height / 2 - 246
                    path: "M0 0v55l8 8v218l-8 8v55"
                    stroke: alarm.ink
                    thickness: 2.6
                }
            }
        }
    }
}
