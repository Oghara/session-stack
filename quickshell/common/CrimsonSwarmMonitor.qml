pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck

// Bot pool matrix and CPU meter inside the ~/swarm monitor pane.
Item {
    id: swarm

    required property var frame
    required property int watched
    required property int bot

    signal cellHovered(int daemonIndex, int cell)
    signal cellExited(int daemonIndex)
    signal cellClicked(int daemonIndex, int cell)

    Repeater {
        model: 3
        Rectangle {
            id: pool
            required property int index

            readonly property var link: swarm.frame.links[index]
            // Bind to the counts, not the link object, so the 32 dots only
            // update when one changes.
            readonly property int online: link.bots.live
            readonly property int busted: link.bots.busted
            readonly property int offset: link.bots.offset
            readonly property var membership: ({ live: online, busted: busted, offset: offset })

            x: 2
            y: 32 + index * 30
            width: 281
            height: 29
            color: swarm.watched === index ? "#193049" : "transparent"

            DeckText {
                x: 9
                height: 29
                text: "0" + (pool.index + 1)
                font.pixelSize: 16
                color: pool.link.lost ? Theme.danger : Theme.terminal.dim
            }

            Repeater {
                model: 32
                Rectangle {
                    id: dot
                    required property int index

                    readonly property string status: Deck.botState(pool.membership, pool.index, index)

                    x: 39 + 10.5 * (index % 16) + 4 * Math.floor((index % 16) / 4)
                    y: 4 + 12 * Math.floor(index / 16)
                    width: 8
                    height: 8
                    color: {
                        if (status === "online")
                            return Theme.daemonColors[pool.index];
                        return status === "busted" ? "transparent" : Theme.terminal.rule;
                    }
                    border.color: Theme.paper
                    border.width: swarm.bot === pool.index * 32 + index ? 2 : 0

                    SwitchboardPath {
                        visible: dot.status === "busted"
                        path: "M0 0L8 8M0 8L8 0"
                        stroke: Theme.danger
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
                color: pool.link.lost ? Theme.danger : Theme.terminal.text
            }

            MouseArea {
                id: hit
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                readonly property int cell: {
                    if (mouseX < 37 || mouseX >= 218)
                        return -1;
                    // Each row has four groups of four dots. Gaps belong to the dot on the left.
                    const x = mouseX - 37;
                    const group = Math.floor(x / 46);
                    const column = group * 4 + Math.min(3, Math.floor((x % 46) / 10.5));
                    const row = mouseY >= 14 ? 1 : 0;
                    return pool.index * 32 + row * 16 + column;
                }

                onEntered: swarm.cellHovered(pool.index, cell)
                onCellChanged: {
                    if (containsMouse)
                        swarm.cellHovered(pool.index, cell);
                }
                onExited: swarm.cellExited(pool.index)
                onClicked: swarm.cellClicked(pool.index, cell)
            }
        }
    }

    Rectangle {
        x: 287
        y: 33
        width: 1
        height: 84
        color: Theme.terminal.rule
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
            color: Theme.terminal.dim
        }

        DeckText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: swarm.frame.free + "%"
            height: 49
            font.pixelSize: 50
            color: swarm.frame.vitals.color
        }

        DeckText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: swarm.frame.vitals.status
            font.pixelSize: 15
            color: swarm.frame.vitals.color
        }
    }
}
