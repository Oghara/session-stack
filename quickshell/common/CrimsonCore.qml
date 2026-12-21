pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck
import "Timeline.js" as Timeline

// The stack is drawn around its centre. Hit testing uses the same origin.
Item {
    id: core

    required property var frame
    required property int watched
    required property bool animate
    required property bool pointerActive
    required property real pointerX
    required property real pointerY

    property bool cinematic: animate
    property real clock: 0

    readonly property int hoveredDaemon: interactive && pointerActive ? daemonAt(pointerX, pointerY) : -1
    readonly property color bg: Theme.background
    readonly property color host: frame.alarm || frame.tracing ? Theme.danger : Theme.host
    readonly property color err: Theme.danger
    readonly property color ink: Theme.ink
    readonly property color rule: Theme.edge

    readonly property real t: frame.t
    readonly property bool waking: frame.booting
    readonly property bool zooming: cinematic && waking && t < 0.74
    readonly property bool interactive: visible && t > 0 && !zooming
    readonly property real latch: frame.encore
        ? Timeline.span(t, Timeline.relayBreached, Timeline.sessionReady)
        : 0
    readonly property real closure: frame.closure
    readonly property real shift: (frame.trace || 0) * 10
        + (animate ? Math.sin(clock * 1.7) * 3 : 0)
        - 16 * latch - 4 * closure
    readonly property real expand: Timeline.span(t, -0.28, 0.64)
    readonly property real motion: Timeline.span(t, -0.50, 0.74)

    property real lookX: interactive && animate && pointerActive
        ? Math.max(-1, Math.min(1, pointerX / 420))
        : 0
    property real lookY: interactive && animate && pointerActive
        ? Math.max(-1, Math.min(1, pointerY / 300))
        : 0

    signal picked(int daemonIndex)

    opacity: waking ? Timeline.span(t, 0, 0.32) : 1
    focus: false
    activeFocusOnTab: false

    Behavior on lookX {
        enabled: core.animate
        SmoothedAnimation {
            velocity: 2.4
        }
    }

    Behavior on lookY {
        enabled: core.animate
        SmoothedAnimation {
            velocity: 2.4
        }
    }

    FrameAnimation {
        running: core.animate && core.visible
        onTriggered: core.clock += frameTime
    }

    function impactAt(index) {
        return frame.daemons[index].plateImpact;
    }

    function recoilXAt(index) {
        const age = frame.daemons[index].lossAge;
        if (age < 0 || age >= 0.65)
            return 0;
        const direction = index === Deck.GHOST ? 1 : -1;
        const kick = impactAt(index) * 11;
        const ring = cinematic ? Math.exp(-age * 6.5) * Math.sin(age * 34) * 5 : 0;
        return direction * (kick + ring);
    }

    function recoilYAt(index) {
        // A hit also moves the plates on either side of the impact.
        const own = impactAt(index) * [-5.5, 3.5, 6.5][index];
        const above = index > 0 ? impactAt(index - 1) * 2.6 : 0;
        const below = index < 2 ? impactAt(index + 1) * -2.2 : 0;
        return own + above + below;
    }

    // Use the resting position for hit tests so lifting a plate cannot end the hover.
    function restY(index) {
        return 49 * index - 41 + (index - 1) * shift;
    }

    function insidePlate(px, py, index) {
        const dx = Math.abs(px);
        const dy = py - restY(index);
        const taper = 1 - dx / 122;
        return dx <= 122 && dy >= -53 * taper && dy <= 26 + 56 * taper;
    }

    function daemonAt(px, py) {
        for (let i = 0; i < 3; i++) {
            if (insidePlate(px, py, i))
                return i;
        }
        return -1;
    }

    component CoreLayer: CrimsonPlate {
        id: layer
        required property int index
        property CrimsonPlate upperLayer: null

        layerIndex: index
        readonly property var daemon: core.frame.daemons[index]
        readonly property bool isDead: !!daemon.dead
        readonly property real hp: daemon.health
        readonly property bool threatened: core.frame.threats.includes(index) || core.frame.probe === index
        readonly property real depth: 1 - index
        readonly property real sway: core.animate ? Math.sin(core.clock * 34) * 5 * (1 - hp) * hp : 0

        dead: isDead
        health: hp
        intrusion: isDead ? 1 : (threatened ? 1 - hp : 0)
        repair: daemon.replacement ? daemon.rebuild : 1
        arc: core.cinematic && threatened ? (Math.floor((core.t + core.frame.clock) * 12) + index) % 4 : -1
        impact: core.impactAt(index)
        scars: Math.min(3, core.frame.repairs)
        auxActive: index === Deck.LEECH && (core.frame.recovering || (core.frame.route && core.frame.route.patch > 0))
        closure: core.closure

        property real dim: {
            if (core.watched >= 0)
                return core.watched !== index ? 1 : 0;
            if (core.frame.target >= 0 && !threatened && core.frame.assist !== index)
                return 0.36;
            return 0;
        }
        property real lift: core.hoveredDaemon === index ? 1 : 0
        property real gap: {
            if (core.hoveredDaemon < 0 || core.hoveredDaemon === index)
                return 0;
            return index < core.hoveredDaemon ? -1 : 1;
        }
        property real knock: (isDead ? 10 : 9 * intrusion) * (index % 2 ? 1 : -1)
        property real eject: (index - 1) * 7 * intrusion

        Behavior on dim {
            enabled: core.animate
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutCubic
            }
        }
        Behavior on lift {
            enabled: core.animate
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }
        Behavior on gap {
            enabled: core.animate
            NumberAnimation {
                duration: 240
                easing.type: Easing.OutCubic
            }
        }
        Behavior on knock {
            enabled: core.animate
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutBack
            }
        }

        x: knock + core.recoilXAt(index) + sway + 3.5 * depth * core.lookX
        y: core.restY(index) + eject + core.recoilYAt(index) + 11 * gap - 3 * lift + 2.5 * depth * core.lookY
        scale: 1 + 0.028 * impact

        // The shadow follows the plate above as the two move apart.
        shadowShiftX: upperLayer ? upperLayer.x - x : 0
        shadowShiftY: upperLayer ? upperLayer.y - y : -49
        castShadow: upperLayer
            ? Math.max(0.24, Math.min(0.78,
                0.54 + (shadowShiftY + 49) * 0.01 + 0.16 * core.latch + 0.10 * core.closure))
            : 0

        ink: {
            const base = core.frame.fighting ? core.err : core.host;
            const claimed = Theme.tint(base, Theme.daemonColors[index], daemon.claim);
            const shaded = Theme.tint(claimed, core.bg, 0.58 * dim + 0.14 * core.closure);
            const lit = Theme.tint(shaded, "#ffffff", 0.14 * lift);
            return Theme.tint(lit, core.err, 0.52 * impact);
        }

        property real logoOn: index === Deck.WRAITH && !core.frame.encore && core.frame.incident !== "sweep"
            && (!core.frame.fighting || core.frame.recovering) ? 1 : 0
        Behavior on logoOn {
            enabled: core.animate
            NumberAnimation {
                duration: 300
            }
        }
        logo: logoOn
    }

    component InterconnectBridge: Item {
        id: bridge
        required property CrimsonPlate upper
        required property CrimsonPlate lower
        required property int bridgeIndex

        readonly property bool severed: upper.dead || lower.dead
        readonly property bool rebuilding: upper.repair < 0.995 || lower.repair < 0.995
        readonly property bool hot: !severed && (upper.intrusion > 0 || lower.intrusion > 0)
        readonly property color pinColor: {
            if (rebuilding)
                return "#d8f8ff";
            if (severed)
                return "#5d2230";
            if (hot)
                return Theme.danger;
            return Theme.tint(upper.ink, lower.ink, 0.5);
        }
        readonly property real flowPhase: core.animate && !severed
            ? (core.clock * 1.9 + bridgeIndex * 0.45) % 1
            : 0.5

        Repeater {
            model: [-68, -26, 26, 68]
            Item {
                id: riser
                required property int index
                required property real modelData

                readonly property real offsetX: modelData
                readonly property bool inner: Math.abs(offsetX) < 40
                readonly property real upperOffsetY: 26 + (122 - Math.abs(offsetX)) * (56 / 122) - 4
                readonly property real lowerOffsetY: (122 - Math.abs(offsetX)) * (54 / 122) - (inner ? 5 : 3)
                readonly property real x1: bridge.upper.x + offsetX
                readonly property real y1: bridge.upper.y + upperOffsetY
                readonly property real x2: bridge.lower.x + offsetX
                readonly property real y2: Math.max(y1 + 2, bridge.lower.y + lowerOffsetY)
                readonly property real midX: (x1 + x2) * 0.5
                readonly property real midY: (y1 + y2) * 0.5
                readonly property bool gapVisible: bridge.severed && (y2 - y1) > 8

                function point(px, py) {
                    return px.toFixed(1) + " " + py.toFixed(1);
                }

                // A severed pin leaves a stub on each plate. Reach 1 would close the gap.
                function pinPath(reach) {
                    const top = point(x1, y1);
                    const bottom = point(x2, y2);
                    if (!bridge.severed)
                        return "M" + top + "L" + bottom;
                    return "M" + top + "L" + point(x1 + (midX - x1) * reach, y1 + (midY - y1) * reach)
                        + "M" + point(x2 + (midX - x2) * reach, y2 + (midY - y2) * reach) + "L" + bottom;
                }

                // Short bars across the broken ends.
                function stubEnds(reach) {
                    return "M" + point(x1 + (midX - x1) * reach - 2.2, y1 + (midY - y1) * reach) + "h4.4"
                        + "M" + point(x2 + (midX - x2) * reach - 2.2, y2 + (midY - y2) * reach) + "h4.4";
                }

                Shape {
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: bridge.pinColor
                        strokeWidth: 1.2
                        fillColor: "#0a0610"
                        joinStyle: ShapePath.MiterJoin
                        capStyle: ShapePath.FlatCap
                        PathSvg {
                            path: "M" + riser.point(riser.x2 - 5, riser.y2)
                                + "L" + riser.point(riser.x2, riser.y2 - 2.6)
                                + "L" + riser.point(riser.x2 + 5, riser.y2)
                                + "L" + riser.point(riser.x2, riser.y2 + 2.6) + "Z"
                        }
                    }
                    ShapePath {
                        strokeColor: "#140b15"
                        strokeWidth: riser.inner ? 5 : 4.2
                        fillColor: "transparent"
                        capStyle: ShapePath.FlatCap
                        PathSvg {
                            path: riser.pinPath(0.65)
                        }
                    }
                    ShapePath {
                        strokeColor: bridge.pinColor
                        strokeWidth: bridge.rebuilding ? 2.2 : (riser.inner ? 1.8 : 1.4)
                        fillColor: "transparent"
                        capStyle: ShapePath.FlatCap
                        PathSvg {
                            path: riser.pinPath(0.56)
                        }
                    }
                    ShapePath {
                        strokeColor: riser.gapVisible ? Theme.danger : "transparent"
                        strokeWidth: riser.gapVisible ? 1.8 : 0
                        fillColor: "transparent"
                        capStyle: ShapePath.FlatCap
                        PathSvg {
                            path: riser.gapVisible ? riser.stubEnds(0.56) : "M0 0"
                        }
                    }
                }

                Rectangle {
                    visible: core.animate && riser.inner && !bridge.severed && !bridge.rebuilding
                        && (riser.y2 - riser.y1) > 7
                    readonly property real travel: bridge.hot ? 1 - bridge.flowPhase : bridge.flowPhase
                    x: riser.x1 + (riser.x2 - riser.x1) * travel - 1.5
                    y: riser.y1 + (riser.y2 - riser.y1) * travel - 2
                    width: 3
                    height: 4
                    color: bridge.hot ? "#ffe6de" : "#e8fcff"
                    opacity: Math.sin(Math.PI * travel) * 0.9
                }
            }
        }
    }

    Item {
        id: seed
        visible: core.zooming && opacity > 0.001
        y: 107 * (1 - core.motion)
        opacity: Timeline.span(core.t, -0.61, -0.32) * (1 - Timeline.span(core.t, 0.01, 0.37))
        readonly property real radius: 38 + 160 * core.expand

        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: core.frame.sessionOpen ? core.ink : core.host
                strokeWidth: 2
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                joinStyle: ShapePath.MiterJoin
                PathSvg {
                    path: {
                        const r = seed.radius;
                        let corners = "";
                        const cornerPoints = [[-r, -r + 22], [-r, -r], [-r + 22, -r]];
                        for (let quarter = 0; quarter < 4; quarter++) {
                            const rotated = cornerPoints.map(pt => {
                                let x = pt[0];
                                let y = pt[1];
                                for (let step = 0; step < quarter; step++) {
                                    const nextX = -y;
                                    y = x;
                                    x = nextX;
                                }
                                return x.toFixed(2) + " " + y.toFixed(2);
                            });
                            corners += "M" + rotated[0] + "L" + rotated[1] + "L" + rotated[2];
                        }
                        return corners;
                    }
                }
            }
        }

        Shape {
            x: -29
            y: -22
            scale: 58 / 64
            transformOrigin: Item.TopLeft
            opacity: 1 - Timeline.span(core.t, -0.27, 0.14)
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillColor: core.host
                fillRule: ShapePath.OddEvenFill
                PathSvg {
                    path: "M0 0H64V48H51V19L35 48H29L13 19V48H0ZM21 9L32 30L43 9Z"
                }
            }
        }
    }

    Item {
        id: art
        opacity: core.zooming ? Timeline.span(core.t, -0.23, 0.09) : 1
        visible: opacity > 0.001
        transform: [
            Scale {
                xScale: core.zooming ? 0.26 + 0.74 * core.expand : 1
                yScale: xScale
            },
            Translate {
                y: core.zooming ? 107 * (1 - core.motion) : 0
            }
        ]

        // Overlapping contours give a glow without a full-window shader.
        Repeater {
            model: 4
            SwitchboardPath {
                required property int index
                path: "M-124 -41L0 -95L124 -41V84L0 140L-124 84Z"
                stroke: core.frame.alarm || core.frame.tracing ? core.host : core.ink
                thickness: 14 + index * 19
                opacity: 0.022 + 0.018 * core.frame.trace + 0.012 * core.closure
            }
        }

        Shape {
            x: -2 * core.lookX
            y: -1.5 * core.lookY
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: core.rule
                strokeWidth: 1
                fillColor: "transparent"
                strokeStyle: ShapePath.DashLine
                dashPattern: [4, 8]
                capStyle: ShapePath.FlatCap
                joinStyle: ShapePath.MiterJoin
                PathSvg {
                    path: [0, 1, 2].map(i => {
                        const w = 169 + i * 30;
                        const h = 77 + i * 14;
                        return "M-" + w + " 0L0 -" + h + "L" + w + " 0L0 " + h + "Z";
                    }).join("")
                }
            }
        }

        Shape {
            z: 1
            x: relayPlate.x * 0.4
            y: relayPlate.y + 38
            opacity: 0.52 + 0.18 * core.closure
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillColor: "#07040a"
                PathSvg {
                    path: "M-126 0L0 -55L126 0L0 58Z"
                }
            }
            ShapePath {
                strokeColor: core.rule
                strokeWidth: 1.2
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                PathSvg {
                    path: "M-58 26L0 52L58 26M-18 46V54M18 46V54"
                }
            }
        }

        // Draw from the bottom up, with each bridge between its two plates.
        CoreLayer {
            id: relayPlate
            index: Deck.LEECH
            z: 2
            upperLayer: scannerPlate
        }
        InterconnectBridge {
            z: 3
            upper: scannerPlate
            lower: relayPlate
            bridgeIndex: 1
        }
        CoreLayer {
            id: scannerPlate
            index: Deck.GHOST
            z: 4
            upperLayer: displayPlate
        }
        InterconnectBridge {
            z: 5
            upper: displayPlate
            lower: scannerPlate
            bridgeIndex: 0
        }
        CoreLayer {
            id: displayPlate
            index: Deck.WRAITH
            z: 6
        }

        Repeater {
            model: core.frame.encore ? 2 : 0
            Item {
                id: catchRail
                required property int index
                z: 7
                x: (index ? 1 : -1) * (152 - 29 * core.latch)
                y: 8
                opacity: core.latch
                transform: Scale {
                    xScale: catchRail.index ? -1 : 1
                }
                SwitchboardPath {
                    path: "M0 -34H-10L-17 -27V40L-10 47H0L-5 41V-28Z"
                    stroke: core.ink
                    thickness: 2
                    fill: "#162d3e"
                }
                SwitchboardPath {
                    path: "M-19 -9H-10M-19 0H-10M-19 9H-10"
                    stroke: "#d8f6ff"
                    thickness: 3
                }
            }
        }

        CrimsonIce {
            objectName: "blackIce"
            z: 8
            frame: core.frame
            animate: core.animate
            cinematic: core.cinematic
            clock: core.clock
            lookX: core.lookX
            lookY: core.lookY
        }

        // The scan changes colour when Ghost intercepts it.
        Item {
            id: sweep
            z: 9
            visible: core.frame.incident === "sweep" && core.cinematic
            readonly property color pen: core.frame.phase < 0.6 ? Theme.warning : core.ink
            readonly property real progress: core.frame.phase
            x: -145
            y: -104 + 230 * progress
            opacity: Math.min(1, progress * 8, (1 - progress) * 8)

            Rectangle {
                width: 290
                height: 37
                y: -37
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: "transparent"
                    }
                    GradientStop {
                        position: 1
                        color: Qt.alpha(sweep.pen, 0.22)
                    }
                }
            }
            SwitchboardPath {
                path: "M0 0H290M-7 -4L0 0L-7 4M297 -4L290 0L297 4"
                stroke: sweep.pen
                thickness: 2
            }
        }

        Shape {
            z: 7
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: core.frame.sessionOpen ? core.ink : core.host
                strokeWidth: core.closure > 0.2 ? 2.4 : 2
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                joinStyle: ShapePath.MiterJoin
                PathSvg {
                    path: {
                        const inset = 4.5 * core.closure;
                        const innerX = (117 - inset).toFixed(1);
                        const outerX = (161 - inset).toFixed(1);
                        const topY = (-127 + inset * 0.8).toFixed(1);
                        const bottomY = (135 - inset * 0.8).toFixed(1);
                        const lowerCornerY = (101 - inset * 0.8).toFixed(1);
                        return "M-" + innerX + " " + topY + "H-" + outerX + "v34"
                            + "M" + innerX + " " + topY + "H" + outerX + "v34"
                            + "M-" + outerX + " " + lowerCornerY + "V" + bottomY + "H-" + innerX
                            + "M" + outerX + " " + lowerCornerY + "V" + bottomY + "H" + innerX;
                    }
                }
            }
            ShapePath {
                strokeColor: core.closure > 0.05 ? Theme.danger : "transparent"
                strokeWidth: core.closure > 0.05 ? 2 : 0
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                PathSvg {
                    path: core.closure > 0.05
                        ? "M-151 -117h14M151 -117h-14M-151 125h14M151 125h-14"
                        : "M0 0"
                }
            }
        }

        Text {
            z: 7
            renderType: Text.CurveRendering
            text: {
                if (core.frame.sessionOpen)
                    return "SESSION OPEN";
                if (core.frame.tracing || core.frame.alarm)
                    return "CORE FIREWALL";
                return "SESSION CORE";
            }
            color: core.frame.sessionOpen ? core.ink : core.host
            font.family: Theme.mono
            font.pixelSize: 17
            font.letterSpacing: 2.7
            x: -(implicitWidth - font.letterSpacing) / 2
            y: -154 - baselineOffset
        }
    }

    // Let clicks outside the plates reach the board.
    Item {
        x: -130
        y: -120
        width: 260
        height: 300
        enabled: core.interactive
        containmentMask: QtObject {
            function contains(point: point): bool {
                return core.daemonAt(point.x - 130, point.y - 120) >= 0;
            }
        }
        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            gesturePolicy: TapHandler.ReleaseWithinBounds
            onTapped: eventPoint => {
                const pos = eventPoint.position;
                const index = core.daemonAt(pos.x - 130, pos.y - 120);
                if (index >= 0)
                    core.picked(index);
            }
        }
    }
}
