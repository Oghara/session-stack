pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import QtQuick.Shapes

// One isometric layer of the session core, drawn around its own origin.
// Layer 0 = Display/Ingress, Layer 1 = Policy/Scanner, Layer 2 = Broker/Relay.
Item {
    id: plate
    property color ink: Theme.host
    property real health: 1
    property real intrusion: 0
    property real repair: 1
    property int arc: -1
    property real logo: 0
    // Optional physical differentiation, occlusion, impact & persistent marks.
    property int layerIndex: 0
    property real impact: 0
    property int scars: 0
    property bool dead: false
    property bool auxActive: false
    property real closure: 0
    property real castShadow: 0
    property real shadowShiftX: 0
    property real shadowShiftY: -49

    readonly property color panel: dead ? "#190c14" : ["#22121b", "#1e1320", "#24111c"][layerIndex]
    readonly property color base: Theme.background
    readonly property color recess: "#0b0710"
    readonly property color rule: Theme.edge
    readonly property color copper: "#ffb978"
    readonly property int lit: Math.round(health * 10)
    readonly property real shadowDrop: Math.max(-18, Math.min(10, (shadowShiftY + 49) * .48))
    readonly property real shadowDx: Math.max(-9, Math.min(9, shadowShiftX * .32))
    readonly property real lockFlash: repair < 1 && repair > .72
        ? Math.sin(Math.PI * Math.min(1, (repair - .72) / .28))
        : 0

    function ticks(on) {
        let d = "";
        const h = layerIndex === 2 ? 13 : 11;
        for (let j = 0; j < 10; j++) {
            if ((j < plate.lit) === on) {
                const tx = 16 + j * 9;
                const ty = (layerIndex === 2 ? 52 : 53) - j * 4;
                d += "M" + tx + " " + ty + "v" + h;
            }
        }
        return d || "M0 0";
    }

    // Left-skirt cooling/relay geometry distinct per hardware layer.
    readonly property string leftChannelPath: {
        if (layerIndex === 0)
            // Ingress: 3 precision credential trace lines.
            return "M0 54V82M-117 11L-7 60M-117 16.5L-7 65.5M-117 22L-7 71";
        if (layerIndex === 1)
            // Policy: twin heavier optical relay channels with vertical repeater couplers.
            return "M0 54V82M-116 11L-8 59M-116 21L-8 69M-96 20v10M-71 31v10M-46 42v10M-21 53v10";
        // Broker: 7 deep cooling louver slots along a recessed manifold rail.
        let d = "M0 54V82M-117 10L-8 58M-117 23L-8 71";
        for (let k = 0; k < 7; k++) {
            const vx = -108 + k * 14.5;
            const vy = 14 + k * 6.4;
            d += "M" + vx.toFixed(1) + " " + vy.toFixed(1) + "v10.5";
        }
        return d;
    }

    // Left-skirt accent contact bars distinct per layer.
    readonly property string leftAccentPath: layerIndex === 0
        ? "M-105 16.5l16 7"
        : layerIndex === 1
        ? "M-108 15l12 5.4M-83 26l12 5.4M-58 37l12 5.4"
        : "M-112 12v10M-97.5 18.4v10M-83 24.8v10M14 68.5L108 26.5"

    // Main isometric slab + layer-specific aperture, contacts and cooling/relay channels.
    Shape {
        preferredRendererType: Shape.CurveRenderer
        // Bottom credential-port flange on Layer 2.
        ShapePath {
            strokeColor: plate.layerIndex === 2 ? plate.ink : "transparent"
            strokeWidth: plate.layerIndex === 2 ? 1.8 : 0
            fillColor: plate.layerIndex === 2 ? plate.recess : "transparent"
            joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
            PathSvg { path: plate.layerIndex === 2 ? "M-13 76L0 82L13 76V84L0 90L-13 84Z" : "M0 0" }
        }
        // Side contact collars (ingress left dock on 0, optical right manifold on 1, power + AUX docks on 2).
        ShapePath {
            strokeColor: plate.ink; strokeWidth: 1.5; fillColor: plate.recess
            joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
            PathSvg {
                path: plate.layerIndex === 0
                    ? "M-122 2h-7v19h7Z"
                    : plate.layerIndex === 1
                    ? "M122 2h7v19h-7Z"
                    : "M-122 2h-8v21h8Z"
            }
        }
        // Layer 2 dedicated right-side AUX / ICEbreaker backdoor dock.
        ShapePath {
            strokeColor: plate.layerIndex === 2 ? (plate.auxActive ? Theme.ink : plate.rule) : "transparent"
            strokeWidth: plate.layerIndex === 2 ? (plate.auxActive ? 2 : 1.4) : 0
            fillColor: plate.layerIndex === 2 ? (plate.auxActive ? "#122b3b" : plate.recess) : "transparent"
            joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
            PathSvg { path: plate.layerIndex === 2 ? "M122 2h8v21h-8Z" : "M0 0" }
        }
        // Side skirt body.
        ShapePath {
            strokeColor: plate.ink; strokeWidth: 2; fillColor: plate.panel
            joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
            PathSvg { path: "M-122 0L0 -53L122 0V26L0 82L-122 26Z" }
        }
        // Top deck surface.
        ShapePath {
            strokeColor: plate.ink; strokeWidth: 2; fillColor: plate.base
            joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
            PathSvg { path: "M-122 0L0 54L122 0L0 -53Z" }
        }
        // Recessed aperture well (distinct per layer: display bay on 0, optical ring on 1, armored relay bed on 2).
        ShapePath {
            strokeColor: plate.rule; strokeWidth: 1.2; fillColor: plate.recess
            joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
            PathSvg {
                path: plate.layerIndex === 0
                    ? "M-82 0L0 -36L82 0L0 36Z"
                    : plate.layerIndex === 1
                    ? "M-92 0L-28 -28L0 -40L28 -28L92 0L28 28L0 41L-28 28Z"
                    : "M-88 0L0 -38L88 0L0 39Z"
            }
        }
        // Dashed inner trace / scanner track + exposed shoulder contacts & aperture ticks.
        ShapePath {
            strokeColor: plate.rule; strokeWidth: 1; fillColor: "transparent"
            strokeStyle: ShapePath.DashLine; dashPattern: plate.layerIndex === 1 ? [6, 3] : [4, 4]
            capStyle: ShapePath.FlatCap; joinStyle: ShapePath.MiterJoin
            PathSvg {
                path: plate.layerIndex === 0
                    ? "M-95 0L0 -41L95 0L0 42Z"
                    : plate.layerIndex === 1
                    ? "M-66 0L0 -29L66 0L0 30Z"
                    : "M-101 0L0 -44L101 0L0 45Z"
            }
        }
        // Exposed deck hardware details (contacts, reticles, cooling ribs) visible even while stacked.
        ShapePath {
            strokeColor: plate.ink; strokeWidth: 1.3; fillColor: "transparent"
            capStyle: ShapePath.FlatCap; joinStyle: ShapePath.MiterJoin
            PathSvg {
                path: plate.layerIndex === 0
                    // Corner aperture clamps + front-left ingress contact pads + side dock pins.
                    ? "M-88 0l9 -4M-88 0l9 4M88 0l-9 -4M88 0l-9 4M0 44l-9 -4M0 44l9 -4"
                      + "M-94 12l8 3.6M-78 19l8 3.6M-62 26l8 3.6M-128 7h5M-128 12h5M-128 17h5"
                    : plate.layerIndex === 1
                    // Exposed shoulder optical contacts + front reticle ticks + right optic manifold pins.
                    ? "M-108 -1l9 4M-97 4l9 4M108 -1l-9 4M97 4l-9 4"
                      + "M-44 26l-5 2.2M-22 36l-5 2.2M22 36l5 2.2M44 26l5 2.2M0 45v5"
                      + "M123 7h5M123 15h5"
                    // Layer 2: heat-sink corner ribs on wings + front busbar contacts + left power pins.
                    : "M-109 -2l10 -4.3M-101 2l10 -4.3M109 -2l-10 -4.3M101 2l-10 -4.3"
                      + "M-52 24l11 4.9M-30 34l11 4.9M52 24l-11 4.9M30 34l-11 4.9"
                      + "M-129 8h6M-129 16h6"
            }
        }
        // AUX dock indicator bars on Layer 2 right edge.
        ShapePath {
            strokeColor: plate.layerIndex === 2 && plate.auxActive ? "#d8f6ff" : "transparent"
            strokeWidth: plate.layerIndex === 2 && plate.auxActive ? 2 : 0
            fillColor: "transparent"; capStyle: ShapePath.FlatCap
            PathSvg { path: plate.layerIndex === 2 && plate.auxActive ? "M124 8h5M124 16h5" : "M0 0" }
        }
        // Left-skirt cooling / relay channels.
        ShapePath {
            strokeColor: plate.rule; strokeWidth: plate.layerIndex === 1 ? 2 : 1.5; fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            PathSvg { path: plate.leftChannelPath }
        }
        // Health telemetry ticks (lit) + layer-specific left-skirt contact highlight.
        ShapePath {
            strokeColor: plate.ink; strokeWidth: plate.layerIndex === 2 ? 4.4 : 4; fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            PathSvg { path: plate.ticks(true) + plate.leftAccentPath }
        }
        // Health telemetry ticks (unlit).
        ShapePath {
            strokeColor: plate.rule; strokeWidth: plate.layerIndex === 2 ? 4.4 : 4; fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            PathSvg { path: plate.ticks(false) }
        }
        // Layer 1 dual-bank telemetry split groove along front-right skirt.
        ShapePath {
            strokeColor: plate.layerIndex === 1 ? plate.panel : "transparent"
            strokeWidth: plate.layerIndex === 1 ? 2.2 : 0; fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            PathSvg { path: plate.layerIndex === 1 ? "M13 60L109 17.5" : "M0 0" }
        }
        // Subtle recessed sub-grid on Layer 0 when M logo hides during combat/encore.
        ShapePath {
            strokeColor: plate.layerIndex === 0 && plate.logo < .5 ? "#261522" : "transparent"
            strokeWidth: 1; fillColor: "transparent"; capStyle: ShapePath.FlatCap
            PathSvg {
                path: plate.layerIndex === 0 && plate.logo < .5
                    ? "M-44 0L0 -19L44 0L0 19ZM-22 -9.5L22 9.5M-22 9.5L22 -9.5"
                    : "M0 0"
            }
        }
    }

    // Cast occlusion shadow from the upper plate onto this plate's top deck (layers 1 & 2).
    Shape {
        visible: plate.layerIndex > 0 && plate.castShadow > .01
        opacity: plate.castShadow
        preferredRendererType: Shape.CurveRenderer
        // Outer soft penumbra confined strictly within top diamond.
        ShapePath {
            strokeColor: "transparent"; fillColor: "#060309"
            PathSvg {
                path: "M" + (-86 + plate.shadowDx).toFixed(1) + " " + (-3.5 + plate.shadowDrop * .26).toFixed(1)
                    + "L" + plate.shadowDx.toFixed(1) + " " + (40 + plate.shadowDrop).toFixed(1)
                    + "L" + (86 + plate.shadowDx).toFixed(1) + " " + (-3.5 + plate.shadowDrop * .26).toFixed(1)
                    + "L0 -45Z"
            }
        }
        // Tighter core contact shadow directly beneath the upper slab.
        ShapePath {
            strokeColor: "transparent"; fillColor: "#040207"
            PathSvg {
                path: "M" + (-74 + plate.shadowDx).toFixed(1) + " " + (-6 + plate.shadowDrop * .22).toFixed(1)
                    + "L" + plate.shadowDx.toFixed(1) + " " + (31 + plate.shadowDrop * .85).toFixed(1)
                    + "L" + (74 + plate.shadowDx).toFixed(1) + " " + (-6 + plate.shadowDrop * .22).toFixed(1)
                    + "L0 -41Z"
            }
        }
    }

    // Persistent copper patch jumper scars on core plates after surviving ICEbreaker recoveries.
    Shape {
        visible: plate.scars > 0 && !plate.dead
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: plate.copper; strokeWidth: 1.7; fillColor: "transparent"
            capStyle: ShapePath.FlatCap; joinStyle: ShapePath.MiterJoin
            PathSvg {
                path: (plate.scars >= 1
                        ? (plate.layerIndex === 0 ? "M-112 6l8 3.6M-108 11l8 3.6"
                         : plate.layerIndex === 1 ? "M96 4l8 -3.6M100 9l8 -3.6"
                         : "M-94 14l9 4M-90 19l9 4")
                        : "")
                    + (plate.scars >= 2
                        ? (plate.layerIndex === 0 ? "M86 9l9 -4"
                         : plate.layerIndex === 1 ? "M-92 14l9 4"
                         : "M84 11l9 -4")
                        : "")
                    + (plate.scars >= 3 ? "M-14 50l6 2.6M14 50l-6 2.6" : "")
            }
        }
    }

    // Dead / quarantined hairline fracture on front skirt bezel.
    SwitchboardPath {
        visible: plate.dead
        path: plate.layerIndex === 0
            ? "M-64 29L-48 41L-54 56M-48 41L-31 44"
            : plate.layerIndex === 1
            ? "M38 40L52 46L44 61M52 46L68 38"
            : "M-32 42L-14 54L-22 70M-14 54L4 62"
        stroke: Theme.danger; thickness: 1.3; opacity: .78
    }

    // The host takes the left-side traces from the socket inward.
    Item {
        x: -117; y: 12
        visible: plate.intrusion > 0
        transform: Matrix4x4 {
            matrix: Qt.matrix4x4(1, 0, 0, 0, .445, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
        }
        Repeater {
            model: plate.layerIndex === 1 ? 2 : 3
            Rectangle {
                required property int index
                y: plate.layerIndex === 1 ? index * 10 - 1 : index * 5.2 - 1
                height: plate.layerIndex === 1 ? 2.6 : 2
                width: 110 * Math.max(0, Math.min(1, plate.intrusion * 1.4 - .2 * index))
                color: Theme.host
                Rectangle {
                    visible: parent.width > 0 && plate.intrusion < 1
                    x: parent.width - 3; width: 4; height: parent.height + 1; color: "#fff2df"
                }
            }
        }
    }

    // Active electrical intrusion arc at the left flank (gated by arc >= 0 from core.cinematic).
    SwitchboardPath {
        visible: plate.arc >= 0 && plate.arc < 3
        x: -122; y: 4
        path: plate.arc === 0 ? "M0 0L-17 11L-11 13L-21 26L2 42" :
              plate.arc === 1 ? "M0 5L-9 23L-19 18L-21 33L6 42" :
                                "M0 14L-25 16L-13 25L-17 34L0 44"
        stroke: "#ffc4bc"; thickness: 1.8
    }

    // Sampleable impact shock-diamond and bright bevel flash (no lifecycle hitPulse).
    Shape {
        visible: plate.impact > .01
        opacity: plate.impact
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "#ffe2d8"; strokeWidth: 2.2; fillColor: "transparent"
            joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
            PathSvg {
                path: {
                    const pad = 12 * (1 - plate.impact);
                    const wx = (122 + pad).toFixed(1);
                    const hy = (54 + pad * .45).toFixed(1);
                    const ty = (-53 - pad * .45).toFixed(1);
                    return "M-" + wx + " 0L0 " + ty + "L" + wx + " 0L0 " + hy + "Z";
                }
            }
        }
        ShapePath {
            strokeColor: Theme.danger; strokeWidth: 3; fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            PathSvg { path: "M-122 0L0 54L122 0" }
        }
    }

    // Containment seal clamp highlights along front edges on failed closure.
    SwitchboardPath {
        visible: plate.closure > .05 && plate.layerIndex === 0
        path: "M-86 16L-58 29M86 16L58 29M-18 46L0 54L18 46"
        stroke: Theme.danger; thickness: 2.4; opacity: plate.closure * .9
    }

    // Architectural reconstruction: blueprint wireframe, clamping corner brackets, scan sweep & isometric shards.
    Item {
        visible: plate.repair < .995
        readonly property real prog: Math.max(0, Math.min(1, plate.repair))
        readonly property real rem: 1 - prog
        // Wireframe assembly blueprint + converging vertex clamps.
        Shape {
            preferredRendererType: Shape.CurveRenderer
            opacity: Math.min(1, parent.rem * 1.6)
            ShapePath {
                strokeColor: plate.ink; strokeWidth: 1.4; fillColor: "transparent"
                strokeStyle: ShapePath.DashLine; dashPattern: [5, 4]
                joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
                PathSvg { path: "M-122 0L0 -53L122 0L0 54Z" }
            }
            // Four corner alignment clamps sliding onto the diamond vertices.
            ShapePath {
                strokeColor: "#e6fbff"; strokeWidth: 2; fillColor: "transparent"
                joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
                PathSvg {
                    path: {
                        const d = 24 * (1 - plate.repair);
                        const lx = (-122 - d).toFixed(1);
                        const rx = (122 + d).toFixed(1);
                        const ty = (-53 - d * .5).toFixed(1);
                        const by = (54 + d * .5).toFixed(1);
                        return "M" + lx + " -6l-6 6l6 6M" + rx + " -6l6 6l-6 6"
                             + "M-9 " + ty + "l9 -4l9 4M-9 " + by + "l9 4l9 -4";
                    }
                }
            }
            // Assembly scan-line sweeping diagonally across the top deck.
            ShapePath {
                strokeColor: "#edfcff"; strokeWidth: 2.2; fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                PathSvg {
                    path: {
                        const u = plate.repair;
                        const x1 = (-122 + 122 * u).toFixed(1);
                        const y1 = (-53 * u).toFixed(1);
                        const x2 = (122 * u).toFixed(1);
                        const y2 = (54 * (1 - u)).toFixed(1);
                        return "M" + x1 + " " + y1 + "L" + x2 + " " + y2;
                    }
                }
            }
        }
        // Isometric-axis converging chassis fragments.
        Repeater {
            model: plate.repair < .995 ? 12 : 0
            Rectangle {
                required property int index
                readonly property int side: index % 2 ? -1 : 1
                readonly property real reach: Math.floor(index / 2) * 18 + 18
                readonly property real rem: 1 - plate.repair
                x: side * (reach + rem * (42 + index * 3.5))
                y: 54 - reach * .445 - rem * (18 + (index % 4) * 10)
                width: index % 3 ? 8 : 5; height: 4
                color: index % 3 ? plate.ink : "#edfcff"
                opacity: rem
            }
        }
    }
    // Crisp lock-in flash as reconstruction completes.
    SwitchboardPath {
        visible: plate.lockFlash > .01
        path: "M-122 0L0 54L122 0"
        stroke: "#e8fcff"; thickness: 2.6; opacity: plate.lockFlash * .85
    }

    // matrix(.95 .422 -1 .44 0 -38) applied to the 64-unit logo scaled to 90.
    Item {
        id: logoShape
        objectName: "coreInsignia"
        visible: plate.logo > 0.001
        opacity: plate.logo
        readonly property real k: 90 / 64
        transform: Matrix4x4 {
            matrix: Qt.matrix4x4(.95 * logoShape.k, -logoShape.k, 0, 0,
                                 .422 * logoShape.k, .44 * logoShape.k, 0, -38,
                                 0, 0, 1, 0,
                                 0, 0, 0, 1)
        }
        SwitchboardPath {
            stroke: "transparent"; fill: Theme.host
            path: "M0 0H64V48H51V19L35 48H29L13 19V48H0ZM21 9L32 30L43 9Z"
        }
    }
}
