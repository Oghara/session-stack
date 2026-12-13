pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

// One isometric layer of the session core, drawn around its own origin like
// block() in CrimsonDeck.js.
Item {
    id: plate
    property color ink: "#ff5360"
    property real health: 1
    property real logo: 0
    property color logoInk: ink
    readonly property color panel: "#22121b"
    readonly property color base: "#110d14"
    readonly property color rule: "#52303c"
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
