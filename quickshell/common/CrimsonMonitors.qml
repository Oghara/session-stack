pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline
import "CrimsonDeck.js" as Deck

Item {
    id: deck

    required property var frame
    required property int watched
    required property bool animate

    property bool cinematic: animate
    property real stackHeight: 0

    // Selection and hover state shared across the three panes and portrait inspector.
    property bool keyboard: false
    property string pinnedId: ""
    property int expanded: -1
    property int hovered: -1
    property int overBot: -1
    property int pinnedBot: -1
    property int pane: -1
    property int pinnedHop: -1
    property int overHop: -1

    readonly property bool stacked: stackHeight > 0
    readonly property real step: (stackHeight - 69) / 3
    readonly property var routeState: frame.route
    readonly property var links: frame.links
    readonly property bool chasing: routeState.traced
    readonly property bool replaced: pinnedHop >= 0 && pinnedId !== ""
        && routeState.hops[pinnedHop].id !== pinnedId

    readonly property int bot: !keyboard && overBot >= 0 ? overBot : pinnedBot
    readonly property int active: watched >= 0 ? watched : frame.outer
    readonly property int hop: {
        if (keyboard)
            return pinnedHop;
        if (overHop >= 0)
            return overHop;
        return hovered >= 0 ? -1 : pinnedHop;
    }
    readonly property var selected: hop >= 0 ? routeState.hops[hop] : null

    readonly property color ink: Theme.ink
    readonly property color danger: Theme.danger
    readonly property color dim: Theme.terminal.dim
    readonly property color rule: Theme.terminal.rule
    readonly property color base: Theme.terminal.base
    readonly property color shade: Theme.terminal.shade

    readonly property string info: {
        if (watched < 0 && replaced && (keyboard || overHop < 0))
            return pinnedId + " BURNED   →   " + routeState.hops[pinnedHop].id + " REPLACEMENT";
        if (watched < 0 && selected) {
            const latency = selected.live ? "   " + selected.ms + " ms" : "";
            return selected.id + "  " + selected.name + "  /  " + selected.status + latency;
        }
        if (bot >= 0 && Math.floor(bot / 32) === active) {
            const slot = bot % 32;
            const status = Deck.botState(links[active].bots, active, slot);
            return Deck.botName(active, slot) + "  /  " + status.toUpperCase() + "  /  "
                + Deck.daemonNames[active];
        }
        if (watched >= 0)
            return Deck.watchText(frame, active, links[active]);
        if (expanded >= 0)
            return "CLICK HEADER TO COLLAPSE";
        if (frame.sessionOpen)
            return "SESSION OPEN";
        if (frame.atPrompt || stacked)
            return "F2–F4  /  INSPECT";
        return "ICE " + frame.tier + "  /  " + frame.tactic.toUpperCase();
    }

    signal picked(int daemonIndex)
    signal keyboardPicked(int daemonIndex)
    signal routePicked()
    signal inspected()

    width: stacked ? 902 : 1440
    height: stacked ? stackHeight : 158

    function inspectKey(key) {
        const terminal = [Qt.Key_F2, Qt.Key_F3, Qt.Key_F4].indexOf(key);
        if (terminal >= 0) {
            const close = keyboard && expanded === terminal;
            reset();
            keyboardPicked(-1);
            if (close)
                return true;
            keyboard = true;
            expanded = terminal;
        } else if (!keyboard || ![Qt.Key_Up, Qt.Key_Down, Qt.Key_Left, Qt.Key_Right].includes(key)) {
            return false;
        }

        const horizontal = key === Qt.Key_Left || key === Qt.Key_Right;
        const sign = key === Qt.Key_Left || key === Qt.Key_Up ? -1 : 1;
        const delta = terminal >= 0 ? 0 : sign;

        if (expanded === 0) {
            pinnedHop = (Math.max(0, pinnedHop) + delta + 3) % 3;
            pinnedId = routeState.hops[pinnedHop].id;
        } else if (expanded === 1) {
            keyboardPicked(terminal >= 0 ? 0 : (watched + delta + 3) % 3);
        } else {
            pinnedBot = (Math.max(0, pinnedBot) + delta * (horizontal ? 1 : 16) + 96) % 96;
            keyboardPicked(Math.floor(pinnedBot / 32));
        }
        return true;
    }

    function inspectProxy(index) {
        keyboard = false;
        pinnedBot = -1;
        pinnedHop = pinnedHop === index && !replaced ? -1 : index;
        pinnedId = pinnedHop < 0 ? "" : routeState.hops[index].id;
        routePicked();
        inspected();
    }

    function inspect(index, cell) {
        keyboard = false;
        pinnedBot = cell >= 0 && pinnedBot !== cell ? cell : -1;
        picked(index);
    }

    function setRowHover(monitor, daemonIndex, cell) {
        pane = monitor;
        hovered = daemonIndex;
        overBot = cell;
    }

    function clearRowHover(monitor, daemonIndex) {
        if (hovered === daemonIndex && pane === monitor) {
            hovered = -1;
            overBot = -1;
            pane = -1;
        }
    }

    function reset() {
        keyboard = false;
        pinnedId = "";
        pinnedHop = -1;
        overHop = -1;
        expanded = -1;
        hovered = -1;
        overBot = -1;
        pinnedBot = -1;
        pane = -1;
    }

    function header(index) {
        if (index === 0) {
            if (frame.sessionOpen)
                return "RELEASED";
            return routeState.sealed ? "ISOLATED" : frame.hops + " / 3 HOPS";
        }
        if (index === 1) {
            if (frame.probe >= 0)
                return "HOST SCAN";
            if (frame.fighting)
                return "ICE " + Math.round(frame.iceIntegrity * 100) + "%";
            return frame.booting ? "LINKING" : "ICE DORMANT";
        }
        return Deck.botCount(frame);
    }

    Repeater {
        model: 3
        Rectangle {
            id: monitorPane
            required property int index
            objectName: "monitor" + index

            readonly property int normalWidth: Deck.paneWidth[index] - 9
            readonly property bool big: deck.expanded === index
            readonly property real start: Deck.paneStart(index)
            readonly property real open: deck.frame.booting
                ? Timeline.span(deck.frame.t, start, start + 0.51)
                : 1
            readonly property color accent: {
                if (index !== 1 || !deck.frame.fighting)
                    return deck.dim;
                return deck.frame.iceIntegrity > 0 ? deck.danger : deck.ink;
            }
            readonly property var flashEvents: [
                ["lost", "restore", "hop"],
                ["trace", "jam", "rejected", "open"],
                ["flood", "reload"]
            ][index]
            readonly property string cue: deck.frame.event.type
            readonly property bool pulse: deck.cinematic && flashEvents.includes(cue)
            readonly property real flash: pulse
                ? 1 - Timeline.span(deck.frame.t - deck.frame.event.time, 0, 0.42)
                : 0
            readonly property real fit: deck.stacked
                ? Math.min(deck.width / normalWidth, (big ? 225 : deck.step - 10) / 125)
                : 1

            z: big ? 3 : 1
            x: deck.stacked || big ? 0 : Deck.paneX[index]
            y: deck.stacked && !big ? index * deck.step : 0
            width: big && !deck.stacked
                ? 1440
                : 54 + ((deck.stacked ? deck.width / fit : normalWidth) - 54) * Timeline.span(open, 0, 0.78)
            height: 27 + 98 * Timeline.span(open, 0.19, 0.92)
            visible: deck.expanded < 0 || big
            enabled: deck.expanded < 0 || big
            clip: true
            color: deck.base
            border.width: 1.5
            border.color: big || title.containsMouse ? deck.ink : deck.rule

            transform: Scale {
                xScale: monitorPane.fit
                yScale: monitorPane.fit
            }

            Behavior on y {
                enabled: deck.animate && deck.expanded >= 0
                NumberAnimation {
                    duration: 260
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on x {
                enabled: deck.animate && !deck.stacked
                NumberAnimation {
                    duration: 260
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on width {
                enabled: deck.animate && !deck.frame.booting
                NumberAnimation {
                    duration: 260
                    easing.type: Easing.OutCubic
                }
            }

            Rectangle {
                x: 1
                y: 1
                height: 26
                width: parent.width - 2
                color: title.containsMouse ? "#1d384b" : deck.shade

                SwitchboardPath {
                    path: "M0 0H41V7H48V19H41V26H0Z"
                    fill: monitorPane.big || title.containsMouse
                        ? Theme.terminal.text
                        : Theme.daemonColors[monitorPane.index]
                    stroke: "transparent"
                }

                DeckText {
                    x: 10
                    height: 26
                    text: "0" + (monitorPane.index + 1)
                    color: deck.base
                }

                DeckText {
                    x: 64
                    height: 26
                    text: ["~/route", "~/breach", "~/swarm"][monitorPane.index]
                    color: Theme.daemonColors[monitorPane.index]
                    font.pixelSize: 18
                    font.letterSpacing: 0.6
                }

                DeckText {
                    anchors.right: parent.right
                    anchors.rightMargin: 46
                    height: 26
                    text: deck.header(monitorPane.index)
                    color: monitorPane.accent
                }

                DeckText {
                    visible: monitorPane.index === 0 && monitorPane.big && !deck.stacked
                    x: 470
                    width: 680
                    height: 26
                    color: deck.danger
                    text: {
                        if (!visible || !deck.frame.history.length)
                            return "";
                        const recent = deck.frame.history.slice(0, 3);
                        return "BURNED  /  " + recent.map(h => h.id + " " + h.name).join("  ·  ");
                    }
                }

                Rectangle {
                    visible: monitorPane.index === 1 && deck.frame.fighting
                    x: parent.width - 240
                    y: 10
                    height: 6
                    width: 105
                    color: deck.rule
                    Rectangle {
                        height: 6
                        width: 105 * deck.frame.iceIntegrity
                        color: monitorPane.accent
                    }
                }

                SwitchboardPath {
                    x: parent.width - 26
                    y: 6
                    stroke: deck.ink
                    thickness: 1.7
                    path: monitorPane.big ? "M0 0L14 14M14 0L0 14" : "M0 6V0H6M8 14H14V8M1 13L13 1"
                }

                MouseArea {
                    id: title
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        deck.keyboard = false;
                        deck.expanded = monitorPane.big ? -1 : monitorPane.index;
                        deck.inspected();
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                color: ["lost", "trace", "rejected"].includes(monitorPane.cue) ? deck.danger : deck.ink
                opacity: 0.16 * monitorPane.flash
                z: 2
            }

            Loader {
                x: deck.stacked ? (monitorPane.width - monitorPane.normalWidth) / 2 : 0
                width: monitorPane.normalWidth
                height: 125
                sourceComponent: [routePane, breachPane, swarmPane][monitorPane.index]
                opacity: Timeline.span(monitorPane.open, 0.8, 1)
            }

            Loader {
                active: monitorPane.big && !deck.stacked
                x: monitorPane.normalWidth + 18
                y: 30
                width: 1420 - x
                height: 92
                sourceComponent: detailsPane
            }
        }
    }

    Loader {
        active: deck.stacked && deck.expanded >= 0
        y: 234
        width: deck.width
        height: deck.height - y - 73
        sourceComponent: CrimsonInspector {
            frame: deck.frame
            tab: deck.expanded
            daemonIndex: deck.watched
            hop: deck.hop
            bot: deck.bot
            onSelectProxy: slot => deck.inspectProxy(slot)
            onSelectDaemon: (slot, cell) => deck.inspect(slot, cell)
        }
    }

    Component {
        id: routePane
        CrimsonRouteMonitor {
            frame: deck.frame
            animate: deck.animate
            hop: deck.hop
            overHop: deck.overHop
            replaced: deck.replaced
            onHopHovered: slot => deck.overHop = slot
            onHopExited: slot => {
                if (deck.overHop === slot)
                    deck.overHop = -1;
            }
            onHopClicked: slot => deck.inspectProxy(slot)
        }
    }

    Component {
        id: breachPane
        CrimsonBreachMonitor {
            frame: deck.frame
            watched: deck.watched
            onRowHovered: daemonIndex => deck.setRowHover(1, daemonIndex, -1)
            onRowExited: daemonIndex => deck.clearRowHover(1, daemonIndex)
            onRowClicked: daemonIndex => deck.inspect(daemonIndex, -1)
        }
    }

    Component {
        id: swarmPane
        CrimsonSwarmMonitor {
            frame: deck.frame
            watched: deck.watched
            bot: deck.bot
            onCellHovered: (daemonIndex, cell) => deck.setRowHover(2, daemonIndex, cell)
            onCellExited: daemonIndex => deck.clearRowHover(2, daemonIndex)
            onCellClicked: (daemonIndex, cell) => deck.inspect(daemonIndex, cell)
        }
    }

    Component {
        id: detailsPane
        CrimsonMonitorDetails {
            frame: deck.frame
            expanded: deck.expanded
            watched: deck.watched
            hop: deck.hop
            bot: deck.bot
            onHopHovered: slot => deck.overHop = slot
            onHopExited: slot => {
                if (deck.overHop === slot)
                    deck.overHop = -1;
            }
            onHopClicked: slot => deck.inspectProxy(slot)
            onRowHovered: daemonIndex => deck.setRowHover(3, daemonIndex, -1)
            onRowExited: daemonIndex => deck.clearRowHover(3, daemonIndex)
            onRowClicked: daemonIndex => deck.inspect(daemonIndex, -1)
        }
    }

    // Bottom status bar with event ticker and current inspection summary.
    Rectangle {
        y: deck.stacked ? deck.height - 65 : 130
        width: deck.width
        height: deck.stacked ? 65 : 28
        color: deck.shade
        opacity: deck.frame.booting ? Timeline.span(deck.frame.t, 0.86, 1.18) : 1

        DeckText {
            visible: deck.stacked
            x: 540
            y: 32
            width: 350
            height: 28
            horizontalAlignment: Text.AlignRight
            color: deck.frame.alarm ? deck.danger : deck.dim
            text: "ICE  " + deck.frame.tier + "   /   " + deck.frame.tactic.toUpperCase()
        }

        CrimsonFoil {
            path: "M0 0H192L175 28H0Z"
            start: 0
            end: 192
        }

        SwitchboardPath {
            x: 30
            y: 14
            path: "M0 -12L3 -3L11 0L3 3L0 12L-3 3L-11 0L-3 -3Z"
            fill: deck.base
            stroke: "transparent"
        }

        DeckText {
            x: 55
            height: 28
            text: "SKULD"
            color: deck.base
            font.family: Theme.display
            font.pixelSize: 23
            font.italic: true
            font.letterSpacing: 3
        }

        DeckText {
            x: 214
            height: 28
            text: "[" + deck.frame.sec.toFixed(2).padStart(5, "0") + "]"
            color: deck.dim
        }

        DeckText {
            x: deck.stacked ? 12 : 310
            y: deck.stacked ? 32 : 0
            height: 28
            width: 520
            text: Deck.eventText(deck.frame)
            font.pixelSize: 18
        }

        DeckText {
            x: deck.stacked ? 310 : 835
            width: 397
            height: 28
            horizontalAlignment: Text.AlignRight
            text: deck.info
            color: {
                if (deck.watched >= 0)
                    return deck.links[deck.active].color;
                return deck.hop >= 0 ? deck.ink : deck.dim;
            }
        }

        SwitchboardPath {
            x: deck.width - 186
            path: "M10 0H186V28H10V21H0V7H10Z"
            fill: {
                if (deck.frame.denied)
                    return deck.base;
                return deck.chasing ? deck.danger : deck.ink;
            }
            stroke: deck.ink

            DeckText {
                x: 12
                width: 174
                height: 28
                horizontalAlignment: Text.AlignHCenter
                color: deck.frame.denied ? deck.ink : deck.base
                font.letterSpacing: 1.4
                text: {
                    if (deck.frame.denied)
                        return "PATCH ARMED";
                    if (deck.routeState.sealed)
                        return "ISOLATED";
                    if (deck.frame.recovering)
                        return "REBUILD";
                    if (deck.frame.sessionOpen)
                        return "CLEAR";
                    if (deck.chasing)
                        return "TRACE";
                    if (deck.frame.accepted)
                        return "PUSH";
                    if (deck.frame.probe >= 0)
                        return "PROBE";
                    return deck.frame.hops === 3 ? "MASKED" : "LINKING";
                }
            }
        }
    }
}
