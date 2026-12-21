pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck

// Layer 0 is the display (Wraith), 1 the scanner (Ghost) and 2 the relay (Leech).
Item {
    id: plate

    property color ink: Theme.host
    property real health: 1
    property real intrusion: 0
    property real repair: 1
    property int arc: -1
    property real logo: 0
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
    readonly property real shadowDrop: Math.max(-18, Math.min(10, (shadowShiftY + 49) * 0.48))
    readonly property real shadowDx: Math.max(-9, Math.min(9, shadowShiftX * 0.32))
    readonly property real lockFlash: repair < 1 && repair > 0.72
        ? Math.sin(Math.PI * Math.min(1, (repair - 0.72) / 0.28))
        : 0

    readonly property string leftChannelPath: {
        if (layerIndex === Deck.WRAITH)
            return "M0 54V82M-117 11L-7 60M-117 16.5L-7 65.5M-117 22L-7 71";
        if (layerIndex === Deck.GHOST)
            return "M0 54V82M-116 11L-8 59M-116 21L-8 69M-96 20v10M-71 31v10M-46 42v10M-21 53v10";
        // The relay has seven vents along its left edge.
        let vents = "M0 54V82M-117 10L-8 58M-117 23L-8 71";
        for (let k = 0; k < 7; k++) {
            const vx = -108 + k * 14.5;
            const vy = 14 + k * 6.4;
            vents += "M" + vx.toFixed(1) + " " + vy.toFixed(1) + "v10.5";
        }
        return vents;
    }

    readonly property string leftAccentPath: {
        if (layerIndex === Deck.WRAITH)
            return "M-105 16.5l16 7";
        if (layerIndex === Deck.GHOST)
            return "M-108 15l12 5.4M-83 26l12 5.4M-58 37l12 5.4";
        return "M-112 12v10M-97.5 18.4v10M-83 24.8v10M14 68.5L108 26.5";
    }

    function ticks(on) {
        let d = "";
        const height = layerIndex === Deck.LEECH ? 13 : 11;
        const baseY = layerIndex === Deck.LEECH ? 52 : 53;
        for (let j = 0; j < 10; j++) {
            if ((j < plate.lit) === on) {
                const tx = 16 + j * 9;
                const ty = baseY - j * 4;
                d += "M" + tx + " " + ty + "v" + height;
            }
        }
        return d || "M0 0";
    }

    component PlatePath: ShapePath {
        property alias svgPath: svg.path
        fillColor: "transparent"
        joinStyle: ShapePath.MiterJoin
        capStyle: ShapePath.FlatCap
        PathSvg {
            id: svg
        }
    }

    Shape {
        preferredRendererType: Shape.CurveRenderer

        // Credential port (relay plate only)
        PlatePath {
            strokeColor: plate.layerIndex === Deck.LEECH ? plate.ink : "transparent"
            strokeWidth: plate.layerIndex === Deck.LEECH ? 1.8 : 0
            fillColor: plate.layerIndex === Deck.LEECH ? plate.recess : "transparent"
            svgPath: plate.layerIndex === Deck.LEECH
                ? "M-13 76L0 82L13 76V84L0 90L-13 84Z"
                : "M0 0"
        }

        // Side connectors
        PlatePath {
            strokeColor: plate.ink
            strokeWidth: 1.5
            fillColor: plate.recess
            svgPath: {
                if (plate.layerIndex === Deck.WRAITH)
                    return "M-122 2h-7v19h7Z";
                if (plate.layerIndex === Deck.GHOST)
                    return "M122 2h7v19h-7Z";
                return "M-122 2h-8v21h8Z";
            }
        }

        // ICEbreaker plugs into the right side of the relay.
        PlatePath {
            strokeColor: plate.layerIndex === Deck.LEECH
                ? (plate.auxActive ? Theme.ink : plate.rule)
                : "transparent"
            strokeWidth: plate.layerIndex === Deck.LEECH ? (plate.auxActive ? 2 : 1.4) : 0
            fillColor: plate.layerIndex === Deck.LEECH
                ? (plate.auxActive ? "#122b3b" : plate.recess)
                : "transparent"
            svgPath: plate.layerIndex === Deck.LEECH ? "M122 2h8v21h-8Z" : "M0 0"
        }

        // Outer shell and top deck
        PlatePath {
            strokeColor: plate.ink
            strokeWidth: 2
            fillColor: plate.panel
            svgPath: "M-122 0L0 -53L122 0V26L0 82L-122 26Z"
        }
        PlatePath {
            strokeColor: plate.ink
            strokeWidth: 2
            fillColor: plate.base
            svgPath: "M-122 0L0 54L122 0L0 -53Z"
        }

        // Inner recess
        PlatePath {
            strokeColor: plate.rule
            strokeWidth: 1.2
            fillColor: plate.recess
            svgPath: {
                if (plate.layerIndex === Deck.WRAITH)
                    return "M-82 0L0 -36L82 0L0 36Z";
                if (plate.layerIndex === Deck.GHOST)
                    return "M-92 0L-28 -28L0 -40L28 -28L92 0L28 28L0 41L-28 28Z";
                return "M-88 0L0 -38L88 0L0 39Z";
            }
        }

        // Dashed trim ring
        PlatePath {
            strokeColor: plate.rule
            strokeWidth: 1
            strokeStyle: ShapePath.DashLine
            dashPattern: plate.layerIndex === Deck.GHOST ? [6, 3] : [4, 4]
            svgPath: {
                if (plate.layerIndex === Deck.WRAITH)
                    return "M-95 0L0 -41L95 0L0 42Z";
                if (plate.layerIndex === Deck.GHOST)
                    return "M-66 0L0 -29L66 0L0 30Z";
                return "M-101 0L0 -44L101 0L0 45Z";
            }
        }

        // Keep the edge details visible when the stack closes.
        PlatePath {
            strokeColor: plate.ink
            strokeWidth: 1.3
            svgPath: {
                if (plate.layerIndex === Deck.WRAITH) {
                    return "M-88 0l9 -4M-88 0l9 4M88 0l-9 -4M88 0l-9 4M0 44l-9 -4M0 44l9 -4"
                        + "M-94 12l8 3.6M-78 19l8 3.6M-62 26l8 3.6M-128 7h5M-128 12h5M-128 17h5";
                }
                if (plate.layerIndex === Deck.GHOST) {
                    return "M-108 -1l9 4M-97 4l9 4M108 -1l-9 4M97 4l-9 4"
                        + "M-44 26l-5 2.2M-22 36l-5 2.2M22 36l5 2.2M44 26l5 2.2M0 45v5"
                        + "M123 7h5M123 15h5";
                }
                return "M-109 -2l10 -4.3M-101 2l10 -4.3M109 -2l-10 -4.3M101 2l-10 -4.3"
                    + "M-52 24l11 4.9M-30 34l11 4.9M52 24l-11 4.9M30 34l-11 4.9"
                    + "M-129 8h6M-129 16h6";
            }
        }

        PlatePath {
            strokeColor: plate.layerIndex === Deck.LEECH && plate.auxActive ? "#d8f6ff" : "transparent"
            strokeWidth: plate.layerIndex === Deck.LEECH && plate.auxActive ? 2 : 0
            svgPath: plate.layerIndex === Deck.LEECH && plate.auxActive ? "M124 8h5M124 16h5" : "M0 0"
        }

        PlatePath {
            strokeColor: plate.rule
            strokeWidth: plate.layerIndex === Deck.GHOST ? 2 : 1.5
            svgPath: plate.leftChannelPath
        }

        PlatePath {
            strokeColor: plate.ink
            strokeWidth: plate.layerIndex === Deck.LEECH ? 4.4 : 4
            svgPath: plate.ticks(true) + plate.leftAccentPath
        }

        PlatePath {
            strokeColor: plate.rule
            strokeWidth: plate.layerIndex === Deck.LEECH ? 4.4 : 4
            svgPath: plate.ticks(false)
        }

        PlatePath {
            strokeColor: plate.layerIndex === Deck.GHOST ? plate.panel : "transparent"
            strokeWidth: plate.layerIndex === Deck.GHOST ? 2.2 : 0
            svgPath: plate.layerIndex === Deck.GHOST ? "M13 60L109 17.5" : "M0 0"
        }

        // The grid shows through when the logo fades.
        PlatePath {
            strokeColor: plate.layerIndex === Deck.WRAITH && plate.logo < 0.5 ? "#261522" : "transparent"
            strokeWidth: 1
            svgPath: plate.layerIndex === Deck.WRAITH && plate.logo < 0.5
                ? "M-44 0L0 -19L44 0L0 19ZM-22 -9.5L22 9.5M-22 9.5L22 -9.5"
                : "M0 0"
        }
    }

    Shape {
        visible: plate.layerIndex > 0 && plate.castShadow > 0.01
        opacity: plate.castShadow
        preferredRendererType: Shape.CurveRenderer

        PlatePath {
            strokeColor: "transparent"
            fillColor: "#060309"
            svgPath: "M" + (-86 + plate.shadowDx).toFixed(1) + " "
                + (-3.5 + plate.shadowDrop * 0.26).toFixed(1)
                + "L" + plate.shadowDx.toFixed(1) + " " + (40 + plate.shadowDrop).toFixed(1)
                + "L" + (86 + plate.shadowDx).toFixed(1) + " "
                + (-3.5 + plate.shadowDrop * 0.26).toFixed(1)
                + "L0 -45Z"
        }
        PlatePath {
            strokeColor: "transparent"
            fillColor: "#040207"
            svgPath: "M" + (-74 + plate.shadowDx).toFixed(1) + " " + (-6 + plate.shadowDrop * 0.22).toFixed(1)
                + "L" + plate.shadowDx.toFixed(1) + " " + (31 + plate.shadowDrop * 0.85).toFixed(1)
                + "L" + (74 + plate.shadowDx).toFixed(1) + " " + (-6 + plate.shadowDrop * 0.22).toFixed(1)
                + "L0 -41Z"
        }
    }

    // Each repair adds a copper jumper.
    Shape {
        visible: plate.scars > 0 && !plate.dead
        preferredRendererType: Shape.CurveRenderer
        PlatePath {
            strokeColor: plate.copper
            strokeWidth: 1.7
            svgPath: {
                if (!plate.scars)
                    return "";
                const first = [
                    "M-112 6l8 3.6M-108 11l8 3.6",
                    "M96 4l8 -3.6M100 9l8 -3.6",
                    "M-94 14l9 4M-90 19l9 4"
                ];
                const second = ["M86 9l9 -4", "M-92 14l9 4", "M84 11l9 -4"];
                let jumpers = first[plate.layerIndex];
                if (plate.scars >= 2)
                    jumpers += second[plate.layerIndex];
                if (plate.scars >= 3)
                    jumpers += "M-14 50l6 2.6M14 50l-6 2.6";
                return jumpers;
            }
        }
    }

    SwitchboardPath {
        visible: plate.dead
        stroke: Theme.danger
        thickness: 1.3
        opacity: 0.78
        path: {
            if (plate.layerIndex === Deck.WRAITH)
                return "M-64 29L-48 41L-54 56M-48 41L-31 44";
            if (plate.layerIndex === Deck.GHOST)
                return "M38 40L52 46L44 61M52 46L68 38";
            return "M-32 42L-14 54L-22 70M-14 54L4 62";
        }
    }

    // Host-coloured traces creep in from the left socket as ICE takes over.
    Item {
        x: -117
        y: 12
        visible: plate.intrusion > 0
        transform: Matrix4x4 {
            matrix: Qt.matrix4x4(1, 0, 0, 0, 0.445, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
        }

        Repeater {
            model: plate.layerIndex === Deck.GHOST ? 2 : 3
            Rectangle {
                required property int index
                y: plate.layerIndex === Deck.GHOST ? index * 10 - 1 : index * 5.2 - 1
                height: plate.layerIndex === Deck.GHOST ? 2.6 : 2
                width: 110 * Math.max(0, Math.min(1, plate.intrusion * 1.4 - 0.2 * index))
                color: Theme.host

                Rectangle {
                    visible: parent.width > 0 && plate.intrusion < 1
                    x: parent.width - 3
                    width: 4
                    height: parent.height + 1
                    color: "#fff2df"
                }
            }
        }
    }

    SwitchboardPath {
        visible: plate.arc >= 0 && plate.arc < 3
        x: -122
        y: 4
        stroke: "#ffc4bc"
        thickness: 1.8
        path: {
            if (plate.arc === 0)
                return "M0 0L-17 11L-11 13L-21 26L2 42";
            if (plate.arc === 1)
                return "M0 5L-9 23L-19 18L-21 33L6 42";
            return "M0 14L-25 16L-13 25L-17 34L0 44";
        }
    }

    Shape {
        visible: plate.impact > 0.01
        opacity: plate.impact
        preferredRendererType: Shape.CurveRenderer

        PlatePath {
            strokeColor: "#ffe2d8"
            strokeWidth: 2.2
            svgPath: {
                const pad = 12 * (1 - plate.impact);
                const wx = (122 + pad).toFixed(1);
                const hy = (54 + pad * 0.45).toFixed(1);
                const ty = (-53 - pad * 0.45).toFixed(1);
                return "M-" + wx + " 0L0 " + ty + "L" + wx + " 0L0 " + hy + "Z";
            }
        }
        PlatePath {
            strokeColor: Theme.danger
            strokeWidth: 3
            svgPath: "M-122 0L0 54L122 0"
        }
    }

    SwitchboardPath {
        visible: plate.closure > 0.05 && plate.layerIndex === Deck.WRAITH
        path: "M-86 16L-58 29M86 16L58 29M-18 46L0 54L18 46"
        stroke: Theme.danger
        thickness: 2.4
        opacity: plate.closure * 0.9
    }

    // Rebuild the outline before the solid plate returns.
    Item {
        visible: plate.repair < 0.995
        readonly property real prog: Math.max(0, Math.min(1, plate.repair))
        readonly property real rem: 1 - prog

        Shape {
            preferredRendererType: Shape.CurveRenderer
            opacity: Math.min(1, parent.rem * 1.6)

            PlatePath {
                strokeColor: plate.ink
                strokeWidth: 1.4
                strokeStyle: ShapePath.DashLine
                dashPattern: [5, 4]
                svgPath: "M-122 0L0 -53L122 0L0 54Z"
            }

            PlatePath {
                strokeColor: "#e6fbff"
                strokeWidth: 2
                svgPath: {
                    const inset = 24 * (1 - plate.repair);
                    const lx = (-122 - inset).toFixed(1);
                    const rx = (122 + inset).toFixed(1);
                    const ty = (-53 - inset * 0.5).toFixed(1);
                    const by = (54 + inset * 0.5).toFixed(1);
                    return "M" + lx + " -6l-6 6l6 6M" + rx + " -6l6 6l-6 6"
                        + "M-9 " + ty + "l9 -4l9 4M-9 " + by + "l9 4l9 -4";
                }
            }

            PlatePath {
                strokeColor: "#edfcff"
                strokeWidth: 2.2
                svgPath: {
                    const u = plate.repair;
                    const x1 = (-122 + 122 * u).toFixed(1);
                    const y1 = (-53 * u).toFixed(1);
                    const x2 = (122 * u).toFixed(1);
                    const y2 = (54 * (1 - u)).toFixed(1);
                    return "M" + x1 + " " + y1 + "L" + x2 + " " + y2;
                }
            }
        }

        Repeater {
            model: plate.repair < 0.995 ? 12 : 0
            Rectangle {
                required property int index
                readonly property int side: index % 2 ? -1 : 1
                readonly property real reach: Math.floor(index / 2) * 18 + 18
                readonly property real rem: 1 - plate.repair

                x: side * (reach + rem * (42 + index * 3.5))
                y: 54 - reach * 0.445 - rem * (18 + (index % 4) * 10)
                width: index % 3 ? 8 : 5
                height: 4
                color: index % 3 ? plate.ink : "#edfcff"
                opacity: rem
            }
        }
    }

    SwitchboardPath {
        visible: plate.lockFlash > 0.01
        path: "M-122 0L0 54L122 0"
        stroke: "#e8fcff"
        thickness: 2.6
        opacity: plate.lockFlash * 0.85
    }

    // Isometric projection matrix(.95 .422 -1 .44 0 -38) applied to the 64-unit logo scaled to 90.
    Item {
        id: logoShape
        objectName: "coreInsignia"
        visible: plate.logo > 0.001
        opacity: plate.logo
        readonly property real k: 90 / 64

        transform: Matrix4x4 {
            matrix: Qt.matrix4x4(
                0.95 * logoShape.k, -logoShape.k, 0, 0,
                0.422 * logoShape.k, 0.44 * logoShape.k, 0, -38,
                0, 0, 1, 0,
                0, 0, 0, 1
            )
        }

        SwitchboardPath {
            stroke: "transparent"
            fill: Theme.host
            path: "M0 0H64V48H51V19L35 48H29L13 19V48H0ZM21 9L32 30L43 9Z"
        }
    }
}
