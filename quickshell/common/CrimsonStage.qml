pragma ComponentBehavior: Bound
import QtQuick

// Allocate more space on larger desktops, while keeping type readable on
// smaller logical screens. Qt applies the output pixel ratio separately.
Item {
    id: stage
    readonly property bool portrait: parent.width < parent.height
    readonly property real room: Math.max(0, Math.min(1,
        (Math.min(parent.width / 1600, parent.height / 900) - 1) / 0.6))
    readonly property real baseWidth: portrait ? 1080 : 1600 + 320 * room
    readonly property real baseHeight: portrait ? 1690 : 900 + 180 * room
    scale: Math.max(0.001, Math.min(parent.width / baseWidth, parent.height / baseHeight))
    width: Math.min(baseWidth * 1.36, parent.width / scale)
    height: Math.min(portrait ? 2160 : baseHeight * 1.18, parent.height / scale)
    anchors.centerIn: parent
    anchors.alignWhenCentered: false

    // Keep the CRT texture at a single physical pixel, even on a scaled output.
    readonly property real unit: 1 / (scale * Screen.devicePixelRatio)
    readonly property real pitch: Math.max(4, Math.round(4 / unit)) * unit
    Repeater {
        model: Math.ceil(stage.height / stage.pitch)
        Rectangle {
            required property int index
            y: index * stage.pitch
            width: stage.width; height: stage.unit
            color: "#10000000"
            z: 50
        }
    }
}
