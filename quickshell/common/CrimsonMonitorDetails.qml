pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck

// Expanded right-side table shown when a landscape monitor pane is opened.
Item {
    id: details

    required property var frame
    required property int expanded
    required property int watched
    required property int hop
    required property int bot

    signal hopHovered(int slot)
    signal hopExited(int slot)
    signal hopClicked(int slot)
    signal rowHovered(int daemonIndex)
    signal rowExited(int daemonIndex)
    signal rowClicked(int daemonIndex)

    Rectangle {
        height: parent.height
        width: 1
        color: Theme.terminal.rule
    }

    Repeater {
        model: 3
        Rectangle {
            id: record
            required property int index

            readonly property bool routeRow: details.expanded === 0
            readonly property var proxy: details.frame.route.hops[index]
            readonly property var link: details.frame.links[index]
            readonly property var daemon: details.frame.daemons[index]
            readonly property color pen: routeRow
                ? (proxy.burned ? Theme.danger : Theme.ink)
                : link.color

            x: 13
            y: index * 31
            width: parent.width - 13
            height: 29
            color: (routeRow ? details.hop === index : details.watched === index)
                ? Qt.alpha(pen, 0.13)
                : "transparent"

            DeckText {
                x: 12
                height: 29
                color: record.pen
                text: record.routeRow
                    ? record.proxy.id + "  /  " + record.proxy.name
                    : Deck.daemonNames[record.index] + "  #" + record.daemon.pid
            }

            DeckText {
                x: 205
                height: 29
                color: Theme.terminal.dim
                text: {
                    if (record.routeRow) {
                        const latency = record.proxy.live ? "    " + record.proxy.ms + " ms" : "";
                        return record.proxy.status + latency;
                    }
                    if (details.expanded === 1) {
                        const count = record.link.retired
                            ? "FREE"
                            : record.link.connected + "/8 LINK";
                        return details.frame.tasks[record.index].target + "   /   " + count;
                    }
                    const { live, busted } = record.link.bots;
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
                        const hops = details.frame.route.hops;
                        const previous = index === 0 ? "DECK" : hops[index - 1].name;
                        const next = index === details.frame.hops - 1
                            ? "MILITECH"
                            : hops[index + 1].name;
                        return previous + "  →  " + record.proxy.name + "  →  " + next;
                    }
                    if (details.expanded === 1)
                        return details.frame.tasks[index].detail + "   /   " + record.link.status;
                    if (details.bot < 0 || Math.floor(details.bot / 32) !== index)
                        return "SELECT A BOT TO FOLLOW";
                    const slot = details.bot % 32;
                    const status = Deck.botState(record.link.bots, index, slot);
                    return "BOT " + Deck.botName(index, slot) + "   " + status.toUpperCase();
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                    if (record.routeRow)
                        details.hopHovered(record.index);
                    else
                        details.rowHovered(record.index);
                }
                onExited: {
                    if (record.routeRow)
                        details.hopExited(record.index);
                    else
                        details.rowExited(record.index);
                }
                onClicked: {
                    if (record.routeRow)
                        details.hopClicked(record.index);
                    else
                        details.rowClicked(record.index);
                }
            }
        }
    }
}
