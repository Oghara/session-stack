pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline

// CRT switch-off for the farewell ending. It isn't part of the captured frame, so
// CrimsonDoors draws the same vertical line and opens from there.
Item {
    id: fx

    required property real t

    readonly property real unit: Math.min(width / 1600, height / 900)
    readonly property real fold: Timeline.span(t, Timeline.screenFold[0], Timeline.screenFold[1])
    readonly property real pinch: Timeline.span(t, Timeline.screenPinch[0], Timeline.screenPinch[1])

    anchors.fill: parent

    Item {
        x: fx.width * 0.5
        y: fx.height * 0.5
        rotation: -9
        opacity: Timeline.span(fx.t, Timeline.farewellIn[0], Timeline.farewellIn[1])
            * (1 - Timeline.span(fx.t, Timeline.farewellOut[0], Timeline.farewellOut[1]))
        scale: fx.unit * (0.75 + 0.25 * opacity)

        SwitchboardPath {
            path: "M-148 -44H161L140 41H-163Z"
            stroke: "transparent"
            fill: Theme.terminal.base
        }

        DeckText {
            anchors.centerIn: parent
            text: "SEE YA!"
            color: Theme.ink
            font.family: Theme.marker
            font.pixelSize: 65
        }

        SwitchboardPath {
            path: "M-128 36L124 28M34 40L140 30"
            stroke: Theme.ink
            thickness: 5
        }
    }

    Rectangle {
        width: fx.width
        height: Math.ceil(fx.height * 0.5 * fx.fold)
        color: "#050508"
    }

    Rectangle {
        width: fx.width
        height: Math.ceil(fx.height * 0.5 * fx.fold)
        anchors.bottom: fx.bottom
        color: "#050508"
    }

    Rectangle {
        anchors.centerIn: parent
        color: "#d0f7ff"
        height: Math.max(2, 3 * fx.unit)
        width: fx.width * (1 - fx.pinch) + 108 * fx.unit * fx.pinch
        rotation: 90 * Timeline.span(fx.pinch, 0.5, 1)
        opacity: fx.fold
    }
}
