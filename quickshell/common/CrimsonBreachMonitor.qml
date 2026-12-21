pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck

// Per-daemon assignment rows inside the ~/breach monitor pane.
Item {
    id: breach

    required property var frame
    required property int watched

    signal rowHovered(int daemonIndex)
    signal rowExited(int daemonIndex)
    signal rowClicked(int daemonIndex)

    Repeater {
        model: 3
        Rectangle {
            id: task
            required property int index

            readonly property var stateInfo: breach.frame.tasks[index]
            readonly property color pen: stateInfo.danger ? Theme.danger : Theme.daemonColors[index]

            x: 2
            y: 32 + index * 30
            width: 502
            height: 29
            color: breach.watched === index ? Qt.alpha(pen, 0.14) : "transparent"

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
                path: breach.frame.links[task.index].lost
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
                color: Qt.alpha(task.pen, 0.12)

                DeckText {
                    anchors.centerIn: parent
                    text: task.stateInfo.label
                    color: task.pen
                    font.pixelSize: 16
                    font.letterSpacing: 0.8
                }

                Rectangle {
                    visible: task.stateInfo.progress !== null
                    height: 2
                    y: 22
                    width: 139 * (task.stateInfo.progress || 0)
                    color: task.pen
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: breach.rowHovered(task.index)
                onExited: breach.rowExited(task.index)
                onClicked: breach.rowClicked(task.index)
            }
        }
    }
}
