pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonDeck.js" as Deck
import "CrimsonTheme.js" as Theme

// The large terminal view in portrait. CrimsonMonitors keeps the selection, so it
// survives this view being unloaded.
Rectangle {
    id: view

    required property var frame
    required property int tab
    required property int daemonIndex
    required property int hop
    required property int bot

    readonly property real row: (height - 60) / 3

    signal selectProxy(int slot)
    signal selectDaemon(int slot, int cell)

    color: Theme.terminal.base
    border.color: Theme.terminal.rule

    DeckText {
        x: 20
        height: 48
        color: Theme.ink
        font.pixelSize: 22
        text: ["RELAY REGISTER", "ASSIGNMENTS", "BOT MATRIX"][view.tab] || ""
    }

    DeckText {
        anchors.right: parent.right
        anchors.rightMargin: 20
        height: 48
        font.pixelSize: 19
        color: Theme.terminal.dim
        text: {
            if (view.tab === 0)
                return "BURNED   /   " + view.frame.history.length + " RETAINED";
            if (view.tab === 1)
                return view.frame.tactic.toUpperCase() + "   /   TIER " + view.frame.tier;
            return "SELECT BOT   /   16 × 6";
        }
    }

    Repeater {
        model: view.tab === 2 ? 0 : 3
        Rectangle {
            id: entry
            required property int index

            readonly property bool route: view.tab === 0
            readonly property var proxy: view.frame.route.hops[index]
            readonly property var task: view.frame.tasks[index]
            readonly property var link: view.frame.links[index]
            readonly property color ink: {
                if (route)
                    return proxy.burned ? Theme.danger : Theme.ink;
                return task.danger ? Theme.danger : Theme.daemonColors[index];
            }
            readonly property bool selected: (route ? view.hop : view.daemonIndex) === index

            x: 12
            y: 48 + index * view.row
            width: view.width - 24
            height: view.row - 5
            color: selected || hit.containsMouse ? Qt.alpha(ink, 0.13) : Theme.terminal.shade

            Rectangle {
                width: 4
                height: parent.height
                color: entry.ink
            }

            DeckText {
                x: 20
                height: parent.height / 2
                font.pixelSize: 24
                color: entry.ink
                text: entry.route
                    ? entry.proxy.id + "   " + entry.proxy.name
                    : Deck.daemonNames[entry.index] + "   /   " + entry.task.target
            }

            DeckText {
                x: 20
                y: parent.height / 2
                height: y
                font.pixelSize: 20
                text: entry.route
                    ? entry.proxy.status + (entry.proxy.live ? "   " + entry.proxy.ms + " ms" : "")
                    : entry.task.detail + "   /   " + entry.link.status
            }

            DeckText {
                visible: !entry.route
                x: 566
                height: parent.height / 2
                width: 284
                horizontalAlignment: Text.AlignRight
                text: entry.task.label
                font.pixelSize: 22
                color: entry.ink
            }

            Repeater {
                model: entry.route ? 3 : 0
                DeckText {
                    required property int index
                    readonly property var old: view.frame.history[3 * entry.index + index]
                    x: 350 + index * 174
                    height: entry.height
                    font.pixelSize: 20
                    color: old ? Theme.danger : Theme.terminal.dim
                    text: old ? old.id + " " + old.name : "—"
                }
            }

            MouseArea {
                id: hit
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: {
                    if (entry.route)
                        view.selectProxy(entry.index);
                    else
                        view.selectDaemon(entry.index, -1);
                }
            }
        }
    }

    Repeater {
        model: view.tab === 2 ? 96 : 0
        Rectangle {
            id: cell
            required property int index
            objectName: "botCell" + index

            readonly property int group: Math.floor(index / 32)
            readonly property string status: Deck.botState(view.frame.links[group].bots, group, index % 32)
            readonly property color ink: {
                if (status === "busted")
                    return Theme.danger;
                return status === "online" ? Theme.daemonColors[group] : Theme.terminal.dim;
            }

            x: 19 + (index % 16) * 54
            y: 48 + Math.floor(index / 16) * view.row / 2
            width: 49
            height: view.row / 2 - 5
            color: view.bot === index ? ink : Qt.alpha(ink, status === "online" ? 0.16 : 0.04)
            border.color: botHit.containsMouse ? Theme.paper : Theme.terminal.rule

            DeckText {
                anchors.centerIn: parent
                font.pixelSize: 20
                text: Deck.botName(cell.group, cell.index % 32)
                font.strikeout: cell.status === "busted"
                color: view.bot === cell.index ? Theme.background : cell.ink
            }

            MouseArea {
                id: botHit
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: view.selectDaemon(cell.group, cell.index)
            }
        }
    }
}
