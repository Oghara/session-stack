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
    signal picked(int daemonIndex)
    signal keyboardPicked(int daemonIndex)
    property bool keyboard: false
    property string pinnedId: ""
    readonly property bool replaced: pinnedHop >= 0 && pinnedId !== ""
        && routeState.hops[pinnedHop].id !== pinnedId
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
        const step = terminal >= 0 ? 0 : sign;
        if (expanded === 0) {
            pinnedHop = (Math.max(0, pinnedHop) + step + 3) % 3;
            pinnedId = routeState.hops[pinnedHop].id;
        } else if (expanded === 1) {
            keyboardPicked(terminal >= 0 ? 0 : (watched + step + 3) % 3);
        } else {
            pinnedBot = (Math.max(0, pinnedBot) + step * (horizontal ? 1 : 16) + 96) % 96;
            keyboardPicked(Math.floor(pinnedBot / 32));
        }
        return true;
    }
    signal inspected
    property real stackHeight: 0
    readonly property bool stacked: stackHeight > 0
    readonly property real step: (stackHeight - 69) / 3
    width: stacked ? 902 : 1440
    height: stacked ? stackHeight : 158
    property int expanded: -1
    property int hovered: -1
    property int overBot: -1
    property int pinnedBot: -1
    property int pane: -1
    readonly property int bot: !keyboard && overBot >= 0 ? overBot : pinnedBot
    readonly property int active: watched >= 0 ? watched : frame.outer
    property int pinnedHop: -1
    property int overHop: -1
    readonly property int hop: {
        if (keyboard)
            return pinnedHop;
        if (overHop >= 0)
            return overHop;
        return hovered >= 0 ? -1 : pinnedHop;
    }
    readonly property var routeState: frame.route
    readonly property var selected: hop >= 0 ? routeState.hops[hop] : null
    signal routePicked
    function inspectProxy(index) {
        keyboard = false;
        pinnedBot = -1;
        pinnedHop = pinnedHop === index && !replaced ? -1 : index;
        pinnedId = pinnedHop < 0 ? "" : routeState.hops[index].id;
        routePicked();
        inspected();
    }
    component ProxyHit: MouseArea {
        required property int slot
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: deck.overHop = slot
        onExited: if (deck.overHop === slot)
            deck.overHop = -1
        onClicked: deck.inspectProxy(slot)
    }
    readonly property var links: frame.links
    readonly property color ink: Theme.ink
    readonly property color danger: Theme.danger
    readonly property color dim: Theme.terminal.dim
    readonly property color rule: Theme.terminal.rule
    readonly property color base: Theme.terminal.base
    readonly property color shade: Theme.terminal.shade
    readonly property bool chasing: routeState.traced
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
    function inspect(index, cell) {
        keyboard = false;
        pinnedBot = cell >= 0 && pinnedBot !== cell ? cell : -1;
        picked(index);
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
    component RowHit: MouseArea {
        required property int daemonIndex
        required property int monitor
        property int cell: -1
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: {
            deck.pane = monitor;
            deck.hovered = daemonIndex;
            deck.overBot = cell;
        }
        onCellChanged: if (containsMouse)
            deck.overBot = cell
        onExited: if (deck.hovered === daemonIndex && deck.pane === monitor) {
            deck.hovered = -1;
            deck.overBot = -1;
            deck.pane = -1;
        }
        onClicked: deck.inspect(daemonIndex, cell)
    }
    Repeater {
        model: 3
        Rectangle {
            id: pane
            required property int index
            objectName: "monitor" + index
            readonly property int normalWidth: Deck.paneWidth[index] - 9
            readonly property bool big: deck.expanded === index
            readonly property real start: Deck.paneStart(index)
            readonly property real open: deck.frame.booting
                ? Timeline.span(deck.frame.t, start, start + .51)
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
                ? 1 - Timeline.span(deck.frame.t - deck.frame.event.time, 0, .42)
                : 0
            z: big ? 3 : 1
            x: deck.stacked || big ? 0 : Deck.paneX[index]
            y: deck.stacked && !big ? index * deck.step : 0
            readonly property real fit: deck.stacked
                ? Math.min(deck.width / normalWidth, (big ? 225 : deck.step - 10) / 125)
                : 1
            transform: Scale {
                xScale: pane.fit
                yScale: pane.fit
            }
            Behavior on y {
                enabled: deck.animate && deck.expanded >= 0
                NumberAnimation {
                    duration: 260
                    easing.type: Easing.OutCubic
                }
            }
            width: big && !deck.stacked
                ? 1440
                : 54 + ((deck.stacked ? deck.width / fit : normalWidth) - 54) * Timeline.span(open, 0, .78)
            height: 27 + 98 * Timeline.span(open, .19, .92)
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
            visible: deck.expanded < 0 || big
            enabled: deck.expanded < 0 || big
            clip: true
            color: deck.base
            border.width: 1.5
            border.color: big || title.containsMouse ? deck.ink : deck.rule
            Rectangle {
                x: 1
                y: 1
                height: 26
                width: parent.width - 2
                color: title.containsMouse ? "#1d384b" : deck.shade
                SwitchboardPath {
                    path: "M0 0H41V7H48V19H41V26H0Z"
                    fill: pane.big || title.containsMouse
                        ? Theme.terminal.text
                        : Theme.daemonColors[pane.index]
                    stroke: "transparent"
                }
                DeckText {
                    x: 10
                    height: 26
                    text: "0" + (pane.index + 1)
                    color: deck.base
                }
                DeckText {
                    x: 64
                    height: 26
                    text: ["~/route", "~/breach", "~/swarm"][pane.index]
                    color: Theme.daemonColors[pane.index]
                    font.pixelSize: 18
                    font.letterSpacing: .6
                }
                DeckText {
                    anchors.right: parent.right
                    anchors.rightMargin: 46
                    height: 26
                    text: deck.header(pane.index)
                    color: pane.accent
                }
                DeckText {
                    visible: pane.index === 0 && pane.big && !deck.stacked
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
                    visible: pane.index === 1 && deck.frame.fighting
                    x: parent.width - 240
                    y: 10
                    height: 6
                    width: 105
                    color: deck.rule
                    Rectangle {
                        height: 6
                        width: 105 * deck.frame.iceIntegrity
                        color: pane.accent
                    }
                }
                SwitchboardPath {
                    x: parent.width - 26
                    y: 6
                    stroke: deck.ink
                    thickness: 1.7
                    path: pane.big ? "M0 0L14 14M14 0L0 14" : "M0 6V0H6M8 14H14V8M1 13L13 1"
                }
                MouseArea {
                    id: title
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        deck.keyboard = false;
                        deck.expanded = pane.big ? -1 : pane.index;
                        deck.inspected();
                    }
                }
            }
            Rectangle {
                anchors.fill: parent
                color: ["lost", "trace", "rejected"].includes(pane.cue) ? deck.danger : deck.ink
                opacity: .16 * pane.flash
                z: 2
            }
            Loader {
                x: deck.stacked ? (pane.width - pane.normalWidth) / 2 : 0
                width: pane.normalWidth
                height: 125
                sourceComponent: [route, login, swarm][pane.index]
                opacity: Timeline.span(pane.open, .8, 1)
            }
            Loader {
                active: pane.big && !deck.stacked
                x: pane.normalWidth + 18
                y: 30
                width: 1420 - x
                height: 92
                sourceComponent: details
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
        id: route
        Item {
            id: chain
            readonly property bool down: deck.routeState.sealed || deck.frame.sessionOpen
            readonly property real spacing: 316 / (deck.frame.hops + 1)
            readonly property color ink: down ? deck.rule : deck.hop >= 0 ? Theme.terminal.text : deck.ink
            readonly property real last: 74 + deck.frame.hops * spacing
            // Usually a packet going from the deck to MT. During a
            // trace it is ICE, coming from MT toward the last live
            // proxy.
            Rectangle {
                x: 65
                y: 60
                width: 335
                height: 2
                color: chain.ink
                visible: deck.frame.hops > 0
                opacity: .62
            }
            Item {
                visible: deck.frame.hops > 0
                property real phase: 0
                NumberAnimation on phase {
                    from: 0
                    to: 1
                    duration: 1900
                    loops: Animation.Infinite
                    running: chain.visible && deck.animate && !deck.chasing && deck.frame.hops > 0
                }
                x: deck.chasing ? 399 - (399 - chain.last) * deck.routeState.progress : 68 + 329 * phase
                y: 61
                opacity: deck.chasing ? 1 : Math.min(1, phase * 12, (1 - phase) * 12)
                SwitchboardPath {
                    path: deck.chasing ? "M12 -5L5 0L12 5M3 -5L-4 0L3 5" : "M-7 -5L0 0L-7 5"
                    stroke: deck.chasing ? deck.danger : Theme.terminal.text
                    thickness: 2.6
                }
            }
            SwitchboardPath {
                x: 8
                y: 45
                path: "M0 6L6 0H57V26L51 32H0Z"
                fill: deck.shade
                stroke: deck.ink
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
                fill: deck.shade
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
                    readonly property var node: deck.routeState.hops[index]
                    readonly property bool selected: deck.hop === index
                        && (!deck.replaced || deck.overHop === index)
                    readonly property color pen: {
                        if (node.burned)
                            return deck.danger;
                        if (node.targeted || node.status === "DELAYED")
                            return Theme.warning;
                        return node.live ? deck.ink : deck.dim;
                    }
                    x: node.live ? 74 + chain.spacing * (index + 1) : 153 + 79 * index
                    y: 61
                    Behavior on x {
                        enabled: deck.animate
                        NumberAnimation {
                            duration: 260
                            easing.type: Easing.OutCubic
                        }
                    }
                    opacity: node.live || chain.down ? 1 : 0
                    enabled: node.live || chain.down
                    Behavior on opacity {
                        enabled: deck.animate
                        NumberAnimation {
                            duration: 120
                        }
                    }
                    SwitchboardPath {
                        path: "M-33 -6L-27 -12H33V6L27 12H-33Z"
                        stroke: proxy.pen
                        fill: proxy.selected ? "#1c3e55" : proxy.node.burned ? "#331721" : deck.shade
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
                        color: proxy.selected ? "#ffffff" : deck.dim
                        font.pixelSize: 14
                    }
                    DeckText {
                        x: -39
                        width: 78
                        y: 13
                        height: 18
                        horizontalAlignment: Text.AlignHCenter
                        text: proxy.node.live ? proxy.node.ms + " ms" : proxy.node.burned ? "LOST" : "FREE"
                        color: proxy.pen
                        font.pixelSize: 14
                    }
                    SwitchboardPath {
                        visible: proxy.node.burned
                        path: "M-27 11L27 -11"
                        stroke: deck.danger
                        thickness: 2
                    }
                    SwitchboardPath {
                        visible: proxy.selected || proxy.node.targeted
                        path: "M-37 -6v-10h8M29 -16h8v10M-37 6v10h8M29 16h8v-10"
                        stroke: proxy.node.targeted ? deck.danger : Theme.terminal.text
                        thickness: 2
                    }
                    ProxyHit {
                        x: -39
                        y: -30
                        width: 78
                        height: 60
                        slot: proxy.index
                    }
                }
            }
            DeckText {
                x: 12
                y: 93
                height: 29
                width: 306
                text: "> " + Deck.headline(deck.frame)
                color: deck.chasing ? deck.danger : Theme.terminal.text
            }
            DeckText {
                width: 138
                x: 315
                y: 93
                height: 29
                horizontalAlignment: Text.AlignRight
                text: {
                    if (deck.frame.sessionOpen)
                        return "CLEAN";
                    if (deck.frame.recovering)
                        return "REROUTING";
                    if (deck.routeState.sealed)
                        return "TRACE CUT";
                    if (deck.chasing)
                        return "TRACE " + Math.round(deck.frame.trace * 100) + "%";
                    return deck.frame.hops ? deck.routeState.ms + " ms TOTAL" : "STAGING";
                }
                color: deck.chasing ? deck.danger : deck.dim
            }
        }
    }
    Component {
        id: login
        Item {
            Repeater {
                model: 3
                Rectangle {
                    id: task
                    required property int index
                    readonly property var stateInfo: deck.frame.tasks[index]
                    readonly property color pen: stateInfo.danger ? deck.danger : Theme.daemonColors[index]
                    x: 2
                    y: 32 + index * 30
                    width: 502
                    height: 29
                    color: deck.watched === index ? Qt.alpha(pen, .14) : "transparent"
                    DeckText {
                        x: 10
                        height: 29
                        text: "0" + (task.index + 1)
                        color: task.pen
                        font.pixelSize: 16
                    }
                    DeckText {
                        x: 46
                        height: 29
                        text: Deck.daemonNames[task.index]
                        color: task.pen
                        font.pixelSize: 18
                    }
                    SwitchboardPath {
                        x: 139
                        y: 14
                        stroke: task.pen
                        thickness: 2
                        path: deck.links[task.index].lost
                            ? "M-16 0H-7M7 0H16M-4 -5L4 5M-4 5L4 -5"
                            : "M-16 0H13M6 -6L13 0L6 6"
                    }
                    DeckText {
                        x: 169
                        height: 29
                        text: task.stateInfo.target
                        font.pixelSize: 18
                    }
                    Rectangle {
                        x: 352
                        y: 3
                        width: 139
                        height: 23
                        color: Qt.alpha(task.pen, .12)
                        DeckText {
                            anchors.centerIn: parent
                            text: task.stateInfo.label
                            color: task.pen
                            font.pixelSize: 16
                            font.letterSpacing: .8
                        }
                        Rectangle {
                            visible: task.stateInfo.progress !== null
                            height: 2
                            y: 22
                            width: 139 * (task.stateInfo.progress || 0)
                            color: task.pen
                        }
                    }
                    RowHit {
                        anchors.fill: parent
                        daemonIndex: task.index
                        monitor: 1
                    }
                }
            }
        }
    }
    Component {
        id: swarm
        Item {
            Repeater {
                model: 3
                Rectangle {
                    id: pool
                    required property int index
                    readonly property var link: deck.links[index]
                    // Bind to the counts, not the link
                    // object, so the 32 dots only update when
                    // one changes.
                    readonly property int online: link.bots.live
                    readonly property int busted: link.bots.busted
                    readonly property int offset: link.bots.offset
                    readonly property var membership: ({live: online, busted, offset})
                    x: 2
                    y: 32 + index * 30
                    width: 281
                    height: 29
                    color: deck.watched === index ? "#193049" : "transparent"
                    DeckText {
                        x: 9
                        height: 29
                        text: "0" + (pool.index + 1)
                        font.pixelSize: 16
                        color: pool.link.lost ? deck.danger : deck.dim
                    }
                    Repeater {
                        model: 32
                        Rectangle {
                            id: bot
                            required property int index
                            readonly property string status: Deck.botState(pool.membership, pool.index, index)
                            x: 39 + 10.5 * (index % 16) + 4 * Math.floor((index % 16) / 4)
                            y: 4 + 12 * Math.floor(index / 16)
                            width: 8
                            height: 8
                            color: status === "online"
                                ? Theme.daemonColors[pool.index]
                                : status === "busted"
                                ? "transparent"
                                : deck.rule
                            border.color: Theme.paper
                            border.width: deck.bot === pool.index * 32 + index ? 2 : 0
                            SwitchboardPath {
                                visible: bot.status === "busted"
                                path: "M0 0L8 8M0 8L8 0"
                                stroke: deck.danger
                                thickness: 2
                            }
                        }
                    }
                    DeckText {
                        x: 217
                        width: 59
                        height: 29
                        horizontalAlignment: Text.AlignRight
                        text: Deck.poolCount(pool.link)
                        font.pixelSize: 16
                        color: pool.link.lost ? deck.danger : Theme.terminal.text
                    }
                    RowHit {
                        anchors.fill: parent
                        daemonIndex: pool.index
                        monitor: 2
                        cell: {
                            if (mouseX < 37 || mouseX >= 218)
                                return -1;
                            // Each row has four groups of four dots. Gaps belong to the dot on the left.
                            const x = mouseX - 37;
                            const group = Math.floor(x / 46);
                            const column = group * 4 + Math.min(3, Math.floor((x % 46) / 10.5));
                            const row = mouseY >= 14 ? 1 : 0;
                            return daemonIndex * 32 + row * 16 + column;
                        }
                    }
                }
            }
            Rectangle {
                x: 287
                y: 33
                width: 1
                height: 84
                color: deck.rule
            }
            Column {
                x: 289
                y: 31
                width: 150
                DeckText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "CPU FREE"
                    font.letterSpacing: 2
                    font.pixelSize: 16
                    color: deck.dim
                }
                DeckText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: deck.frame.free + "%"
                    height: 49
                    font.pixelSize: 50
                    color: deck.frame.vitals.color
                }
                DeckText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: deck.frame.vitals.status
                    font.pixelSize: 15
                    color: deck.frame.vitals.color
                }
            }
        }
    }
    Component {
        id: details
        Item {
            Rectangle {
                height: parent.height
                width: 1
                color: deck.rule
            }
            Repeater {
                model: 3
                Rectangle {
                    id: record
                    required property int index
                    readonly property bool routeRow: deck.expanded === 0
                    readonly property var proxy: deck.routeState.hops[index]
                    readonly property var link: deck.links[index]
                    readonly property var daemon: deck.frame.daemons[index]
                    readonly property color pen: routeRow
                        ? (proxy.burned ? deck.danger : deck.ink)
                        : link.color
                    x: 13
                    y: index * 31
                    width: parent.width - 13
                    height: 29
                    color: (routeRow ? deck.hop === index : deck.watched === index)
                        ? Qt.alpha(pen, .13)
                        : "transparent"
                    DeckText {
                        x: 12
                        height: 29
                        color: record.pen
                        text: record.routeRow ? record.proxy.id + "  /  " + record.proxy.name
                            : Deck.daemonNames[record.index] + "  #" + record.daemon.pid
                    }
                    DeckText {
                        x: 205
                        height: 29
                        color: deck.dim
                        text: {
                            if (record.routeRow) {
                                const latency = record.proxy.live ? "    " + record.proxy.ms + " ms" : "";
                                return record.proxy.status + latency;
                            }
                            if (deck.expanded === 1) {
                                const count = record.link.retired
                                    ? "FREE"
                                    : record.link.connected + "/8 LINK";
                                return deck.frame.tasks[record.index].target + "   /   " + count;
                            }
                            const {live, busted} = record.link.bots;
                            return live + " LIVE    " + busted + " LOST    " + (32 - busted - live) + " IDLE";
                        }
                    }
                    DeckText {
                        x: 525
                        y: 0
                        width: parent.width - x - 8
                        height: 29
                        text: {
                            const index = record.index;
                            if (record.routeRow) {
                                if (!record.proxy.live)
                                    return record.proxy.burned ? "REMOVED FROM ROUTE" : "NO CARRIER";
                                const hops = deck.routeState.hops;
                                const previous = index === 0 ? "DECK" : hops[index - 1].name;
                                const next = index === deck.frame.hops - 1
                                    ? "MILITECH"
                                    : hops[index + 1].name;
                                return previous + "  →  " + record.proxy.name + "  →  " + next;
                            }
                            if (deck.expanded === 1)
                                return deck.frame.tasks[index].detail + "   /   " + record.link.status;
                            if (deck.bot < 0 || Math.floor(deck.bot / 32) !== index)
                                return "SELECT A BOT TO FOLLOW";
                            const slot = deck.bot % 32;
                            const status = Deck.botState(record.link.bots, index, slot);
                            return "BOT " + Deck.botName(index, slot) + "   " + status.toUpperCase();
                        }
                    }
                    ProxyHit {
                        anchors.fill: parent
                        enabled: record.routeRow
                        slot: record.index
                    }
                    RowHit {
                        anchors.fill: parent
                        enabled: !record.routeRow
                        monitor: 3
                        daemonIndex: record.index
                    }
                }
            }
        }
    }
    Rectangle {
        y: deck.stacked ? deck.height - 65 : 130
        width: deck.width
        height: deck.stacked ? 65 : 28
        color: deck.shade
        opacity: deck.frame.booting ? Timeline.span(deck.frame.t, .86, 1.18) : 1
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
            color: deck.watched < 0 ? deck.hop >= 0 ? deck.ink : deck.dim : deck.links[deck.active].color
        }
        SwitchboardPath {
            x: deck.width - 186
            path: "M10 0H186V28H10V21H0V7H10Z"
            fill: deck.frame.denied ? deck.base : deck.chasing ? deck.danger : deck.ink
            stroke: deck.ink
            DeckText {
                x: 12
                width: 174
                height: 28
                horizontalAlignment: Text.AlignHCenter
                color: deck.frame.denied ? deck.ink : deck.base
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
                font.letterSpacing: 1.4
            }
        }
    }
}
