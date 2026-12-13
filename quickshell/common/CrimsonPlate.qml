pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import QtQuick.Shapes

// One isometric layer of the session core, drawn around its own origin.
Item {
    id: plate
    property color ink: Theme.host
    property real health: 1
    property real intrusion: 0
    property real repair: 1
    property int arc: -1
    property real logo: 0
    property color logoInk: ink
    readonly property color panel: "#22121b"
    readonly property color base: Theme.background
    readonly property color rule: Theme.edge
    readonly property int lit: Math.round(health * 10)

    function ticks(on) {
        let d = "";
        for (let j = 0; j < 10; j++)
            if ((j < plate.lit) === on) d += "M" + (16 + j * 9) + " " + (53 - j * 4) + "v11";
        return d || "M0 0";
    }

    Shape {
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: plate.ink; strokeWidth: 2; fillColor: plate.panel
            joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
            PathSvg { path: "M-122 0L0 -53L122 0V26L0 82L-122 26Z" }
        }
        ShapePath {
            strokeColor: plate.ink; strokeWidth: 2; fillColor: plate.base
            joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
            PathSvg { path: "M-122 0L0 54L122 0L0 -53Z" }
        }
        ShapePath {
            strokeColor: plate.rule; strokeWidth: 1.5; fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            PathSvg { path: "M0 54V82M-117 12L-7 61M-117 17L-7 66M-117 22L-7 71" }
        }
        ShapePath {
            strokeColor: plate.ink; strokeWidth: 4; fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            PathSvg { path: plate.ticks(true) + "M-105 17l15 7" }
        }
        ShapePath {
            strokeColor: plate.rule; strokeWidth: 4; fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            PathSvg { path: plate.ticks(false) }
        }
        ShapePath {
            strokeColor: plate.rule; strokeWidth: 1; fillColor: "transparent"
            strokeStyle: ShapePath.DashLine; dashPattern: [4, 4]
            capStyle: ShapePath.FlatCap; joinStyle: ShapePath.MiterJoin
            PathSvg { path: "M-91 0L0 -39L91 0L0 39Z" }
        }
    }
    // The host takes the left-side traces from the socket inward.
    Item {
        x: -117; y: 12
        visible: plate.intrusion > 0
        transform: Matrix4x4 {
            matrix: Qt.matrix4x4(1,0,0,0, .445,1,0,0, 0,0,1,0, 0,0,0,1)
        }
        Repeater {
            model: 3
            Rectangle {
                required property int index
                y: index * 5 - 1; height: 2
                width: 110 * Math.max(0, Math.min(1, plate.intrusion * 1.4 - .2 * index))
                color: Theme.host
                Rectangle {
                    visible: parent.width > 0 && plate.intrusion < 1
                    x: parent.width - 3; width: 4; height: 3; color: "#fff2df"
                }
            }
        }
    }
    SwitchboardPath {
        visible: plate.arc >= 0 && plate.arc < 3
        x: -122; y: 4
        path: plate.arc === 0 ? "M0 0L-17 11L-11 13L-21 26L2 42" :
              plate.arc === 1 ? "M0 5L-9 23L-19 18L-21 33L6 42" :
                                "M0 14L-25 16L-13 25L-17 34L0 44"
        stroke: "#ffc4bc"; thickness: 1.8
    }
    Repeater {
        model: plate.repair < 1 ? 14 : 0
        Rectangle {
            required property int index
            readonly property int side: index % 2 ? -1 : 1
            readonly property real reach: Math.floor(index / 2) * 16 + 17
            x: side * (reach + (1 - plate.repair) * (47 + index * 3))
            y: 58 - reach * .446 - (1 - plate.repair) * (20 + index % 5 * 9)
            width: 7; height: 5; color: index % 4 ? plate.ink : "#edfcff"
            opacity: 1 - plate.repair
        }
    }
    // matrix(.95 .422 -1 .44 0 -38) applied to the 64-unit logo scaled to 90.
    Shape {
        id: logoShape
        visible: plate.logo > 0.001
        opacity: plate.logo
        preferredRendererType: Shape.CurveRenderer
        readonly property real k: 90 / 64
        transform: Matrix4x4 {
            matrix: Qt.matrix4x4(.95 * logoShape.k, -logoShape.k, 0, 0,
                                 .422 * logoShape.k, .44 * logoShape.k, 0, -38,
                                 0, 0, 1, 0,
                                 0, 0, 0, 1)
        }
        ShapePath {
            strokeColor: "transparent"; fillColor: plate.logoInk
            fillRule: ShapePath.OddEvenFill
            PathSvg { path: "M0 0H64V48H51V19L35 48H29L13 19V48H0ZM21 9L32 30L43 9Z" }
        }
    }
}
