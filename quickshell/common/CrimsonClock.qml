pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline

Item {
    id: clock

    required property date now
    required property real time

    readonly property real open: Timeline.span(time, 0, Timeline.clockDocked)

    anchors.fill: parent
    visible: open < 1

    Repeater {
        model: 2
        Item {
            id: shutter
            required property int index

            width: clock.width / 2
            height: clock.height
            x: index * width + (index ? 1 : -1) * (width + 30) * clock.open
            clip: true

            Rectangle {
                anchors.fill: parent
                color: Theme.background
            }

            Item {
                x: shutter.width * (1 - shutter.index)
                y: clock.height / 2 - 3
                rotation: clock.open * 65

                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: 584 + 50 * index
                        height: width
                        radius: width / 2
                        anchors.centerIn: parent
                        color: "transparent"
                        border.color: Theme.edge
                        border.width: 1
                    }
                }

                Repeater {
                    model: 2
                    SwitchboardPath {
                        required property int index
                        readonly property bool majorTicks: index === 1

                        stroke: majorTicks ? Theme.host : Theme.edge
                        thickness: 2
                        path: {
                            let ticks = "";
                            for (let i = 0; i < 60; i++) {
                                const isMajor = i % 5 === 0;
                                if (isMajor !== majorTicks)
                                    continue;
                                const angle = i * Math.PI / 30;
                                const dx = Math.sin(angle);
                                const dy = -Math.cos(angle);
                                const inner = majorTicks ? 302 : 315;
                                ticks += "M" + (dx * 320) + " " + (dy * 320)
                                    + "L" + (dx * inner) + " " + (dy * inner);
                            }
                            return ticks;
                        }
                    }
                }
            }

            // A line runs up the seam before the shutters open.
            Rectangle {
                x: shutter.index ? 0 : shutter.width - 5
                width: 5
                height: shutter.height * Timeline.span(clock.time, 0.03, 0.49)
                anchors.bottom: parent.bottom
                color: Theme.ink
            }

            Rectangle {
                x: shutter.index ? 0 : shutter.width - 2
                width: 2
                height: shutter.height
                color: Theme.host
                opacity: Timeline.span(clock.time, 0, 0.1)
            }
        }
    }

    Item {
        width: 1600
        height: 900
        anchors.centerIn: parent
        opacity: 1 - Timeline.span(clock.time, 0.03, 0.43)

        SwitchboardPath {
            x: 771
            y: 217
            path: "M0 0H58V43H46V17L32 43H27L12 17V43H0ZM19 8L29 26L39 8Z"
            fill: Theme.host
            stroke: "transparent"
        }

        Text {
            renderType: Text.CurveRendering
            anchors.horizontalCenter: parent.horizontalCenter
            y: 281
            text: "MILITECH  /  OS 10"
            color: Theme.host
            font.family: Theme.display
            font.pixelSize: 20
            font.letterSpacing: 3
        }

        Text {
            renderType: Text.CurveRendering
            anchors.horizontalCenter: parent.horizontalCenter
            y: 532
            text: Qt.formatDate(clock.now, "dddd d MMMM").toUpperCase()
            color: Theme.muted
            font.family: Theme.mono
            font.pixelSize: 21
            font.letterSpacing: 4
        }

        Text {
            renderType: Text.CurveRendering
            anchors.horizontalCenter: parent.horizontalCenter
            y: 630
            text: "[ PRESS ANY KEY ]"
            color: Theme.paper
            font.family: Theme.mono
            font.pixelSize: 20
            font.letterSpacing: 2
        }
    }

    // Shrinks from the dormant 165px display clock into the 42px header clock (42 / 165 ≈ 0.25455).
    Text {
        objectName: "dormantClock"
        renderType: Text.CurveRendering
        font.family: Theme.display
        font.pixelSize: 165
        font.letterSpacing: 5
        color: Theme.paper
        text: Qt.formatTime(clock.now, "HH:mm")
        scale: 1 - 0.74545 * clock.open
        x: clock.width / 2 + (clock.width / 2 - 137) * clock.open - width / 2
        y: (clock.height / 2 - 14) * (1 - clock.open)
            + 74 * clock.open
            - 98 * Math.sin(Math.PI * clock.open)
            - height / 2
    }
}
