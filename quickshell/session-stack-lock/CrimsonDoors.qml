pragma ComponentBehavior: Bound
import QtQuick
import "common/Timeline.js" as Timeline

// The last lock screen frame, cut in half and slid apart to show the desktop.
Item {
    id: doors

    required property url source
    required property real progress

    property bool farewell: false

    readonly property bool ready: leftWing.status === Image.Ready && rightWing.status === Image.Ready
    readonly property bool failed: leftWing.status === Image.Error || rightWing.status === Image.Error
    readonly property real unit: Math.min(width / 1600, height / 900)
    readonly property real seam: Timeline.span(progress, 0.04, 0.27)
    readonly property real travel: Timeline.span(progress, 0.23, 1)
    readonly property real gap: Math.ceil(width / 2) * travel
    readonly property real light: (1 - Timeline.span(progress, 0.85, 1)) * seam

    component Shutter: Item {
        id: wing
        required property int side

        readonly property int status: frame.status
        readonly property real origin: side < 0 ? 0 : Math.floor(doors.width / 2)
        readonly property real edge: side < 0 ? width : 0

        width: side < 0 ? Math.floor(doors.width / 2) : Math.ceil(doors.width / 2)
        height: doors.height
        x: origin + side * doors.gap
        clip: true

        Image {
            id: frame
            x: -wing.origin
            width: doors.width
            height: doors.height
            source: doors.source
            fillMode: Image.Stretch
        }

        Rectangle {
            visible: doors.farewell && opacity > 0
            anchors.fill: parent
            color: "#050508"
            opacity: 1 - Timeline.span(doors.progress, 0.03, 0.23)
        }

        // Glow along the edge where the doors meet.
        Item {
            x: wing.edge
            y: wing.height / 2
            opacity: doors.light
            transform: Scale {
                xScale: wing.side * doors.unit
                yScale: doors.unit
            }

            Rectangle {
                height: doors.seam * wing.height / Math.max(0.001, doors.unit)
                y: -height / 2
                width: 42
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0
                        color: "#b073d9ff"
                    }
                    GradientStop {
                        position: 0.12
                        color: "#5573d9ff"
                    }
                    GradientStop {
                        position: 1
                        color: "#0073d9ff"
                    }
                }
            }

            Rectangle {
                height: doors.seam * wing.height / Math.max(0.001, doors.unit)
                y: -height / 2
                width: 2
                color: "#dbf7ff"
            }

            Repeater {
                model: 2
                Item {
                    id: latch
                    required property int index
                    y: (index ? 1 : -1) * (54 + 210 * doors.seam + 130 * doors.travel)

                    Repeater {
                        model: 5
                        Rectangle {
                            required property int index
                            x: 7
                            y: index * 9 * (latch.index ? 1 : -1)
                            width: 15
                            height: 4
                            rotation: latch.index ? -26 : 26
                            color: index === 0 ? "#ffffff" : "#73d9ff"
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        visible: doors.farewell && doors.progress < 0.27
        anchors.centerIn: parent
        z: 1
        color: "#d0f7ff"
        width: Math.max(2, 3 * doors.unit)
        height: 108 * doors.unit + doors.seam * (doors.height - 108 * doors.unit)
        opacity: 1 - Timeline.span(doors.progress, 0.12, 0.27)
    }

    Shutter {
        id: leftWing
        side: -1
    }

    Shutter {
        id: rightWing
        side: 1
    }
}
