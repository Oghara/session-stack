pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import QtQuick.Shapes
import "Timeline.js" as Timeline

// The stack is drawn around its centre. Hit testing uses the same origin.
Item {
    id: core
    required property var frame
    required property int watched
    required property bool animate
    property bool cinematic: animate
    required property real pointerX
    required property real pointerY
    readonly property int hoveredBranch: interactive ? branchAt(pointerX, pointerY) : -1
    signal picked(int branch)

    readonly property color bg: Theme.background
    readonly property color host: frame.alarm || frame.tracing ? Theme.danger : Theme.host
    readonly property color err: Theme.danger
    readonly property color ink: Theme.ink
    readonly property color rule: Theme.edge

    readonly property real t: frame.t
    readonly property bool waking: frame.booting
    readonly property bool zooming: cinematic && waking && t < .74
    readonly property bool interactive: visible && t > 0 && !zooming
    opacity: waking ? Timeline.span(t, 0, .32) : 1
    focus: false
    activeFocusOnTab: false

    function tint(a, b, r) {
        a = Qt.color(a);
        b = Qt.color(b);
        return Qt.rgba(a.r * (1 - r) + b.r * r, a.g * (1 - r) + b.g * r, a.b * (1 - r) + b.b * r, 1);
    }

    function impactAt(index) {
        return frame.workers[index].plateImpact;
    }
    function recoilXAt(index) {
        const age = frame.workers[index].lossAge;
        if (age < 0 || age >= .65)
            return 0;
        const direction = index === 1 ? 1 : -1;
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
    function restY(i) {
        return 49 * i - 41 + (i - 1) * shift;
    }
    function inside(px, py, i) {
        const dx = Math.abs(px), dy = py - restY(i), u = 1 - dx / 122;
        return dx <= 122 && dy >= -53 * u && dy <= 26 + 56 * u;
    }
    function branchAt(px, py) {
        for (let i = 0; i < 3; i++)
            if (inside(px, py, i))
                return i;
        return -1;
    }

    property real clock: 0
    FrameAnimation {
        running: core.animate && core.visible
        onTriggered: core.clock += frameTime
    }
    readonly property real latch: frame.encore
        ? Timeline.span(t, Timeline.relayBreached, Timeline.sessionReady)
        : 0
    readonly property real closure: frame.closure
    readonly property real shift: (frame.trace || 0) * 10
        + (animate ? Math.sin(clock * 1.7) * 3 : 0)
        - 16 * latch - 4 * closure

    property real lookX: interactive && animate && pointerX > -5000
        ? Math.max(-1, Math.min(1, pointerX / 420))
        : 0
    property real lookY: interactive && animate && pointerX > -5000
        ? Math.max(-1, Math.min(1, pointerY / 300))
        : 0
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

    readonly property real expand: Timeline.span(t, -.28, .64)
    readonly property real motion: Timeline.span(t, -.50, .74)

    component CoreLayer: CrimsonPlate {
        id: layer
        required property int index
        property CrimsonPlate upperLayer: null

        layerIndex: index
        readonly property var worker: core.frame.workers[index]
        readonly property bool isDead: !!worker.dead
        readonly property real hp: worker.health
        dead: isDead
        health: hp
        readonly property bool threatened: core.frame.threats.includes(index) || core.frame.probe === index
        intrusion: isDead ? 1 : threatened ? 1 - hp : 0
        repair: worker.replacement ? worker.rebuild : 1
        arc: core.cinematic && threatened ? (Math.floor((core.t + core.frame.clock) * 12) + index) % 4 : -1
        impact: core.impactAt(index)
        scars: Math.min(3, core.frame.repairs)
        auxActive: index === 2 && (core.frame.recovering || (core.frame.route && core.frame.route.patch > 0))
        closure: core.closure

        property real dim: core.watched >= 0 ? Number(core.watched !== index)
            : core.frame.target >= 0 && !threatened && core.frame.assist !== index ? .36 : 0
        property real lift: core.hoveredBranch === index ? 1 : 0
        property real gap: core.hoveredBranch < 0 || core.hoveredBranch === index ? 0
            : index < core.hoveredBranch ? -1 : 1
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

        readonly property real depth: 1 - index
        readonly property real sway: core.animate ? Math.sin(core.clock * 34) * 5 * (1 - hp) * hp : 0
        x: knock + core.recoilXAt(index) + sway + 3.5 * depth * core.lookX
        y: core.restY(index) + eject + core.recoilYAt(index) + 11 * gap - 3 * lift + 2.5 * depth * core.lookY
        scale: 1 + .028 * impact

        // The shadow follows the plate above as the two move apart.
        shadowShiftX: upperLayer ? upperLayer.x - x : 0
        shadowShiftY: upperLayer ? upperLayer.y - y : -49
        castShadow: upperLayer
            ? Math.max(.24, Math.min(.78, .54 + (shadowShiftY + 49) * .01 + .16 * core.latch
                + .10 * core.closure))
            : 0

        ink: {
            const base = core.frame.fighting ? core.err : core.host;
            const claimed = core.tint(base, Theme.branches[index], worker.claim);
            const shaded = core.tint(claimed, core.bg, .58 * dim + .14 * core.closure);
            const lit = core.tint(shaded, "#ffffff", .14 * lift);
            return core.tint(lit, core.err, .52 * impact);
        }
        property real logoOn: index === 0 && !core.frame.encore && core.frame.incident !== "sweep"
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
        readonly property bool rebuilding: upper.repair < .995 || lower.repair < .995
        readonly property bool hot: !severed && (upper.intrusion > 0 || lower.intrusion > 0)
        readonly property color pinColor: rebuilding ? "#d8f8ff"
            : severed ? "#5d2230"
            : hot ? Theme.danger
            : core.tint(upper.ink, lower.ink, .5)
        readonly property real flowPhase: core.animate && !severed
            ? (core.clock * 1.9 + bridgeIndex * .45) % 1
            : .5

        Repeater {
            model: [-68, -26, 26, 68]
            Item {
                id: riser
                required property int index
                required property real modelData
                readonly property real rx: modelData
                readonly property bool inner: Math.abs(rx) < 40
                readonly property real uOffY: 26 + (122 - Math.abs(rx)) * (56 / 122) - 4
                readonly property real lOffY: (122 - Math.abs(rx)) * (54 / 122) - (inner ? 5 : 3)
                readonly property real x1: bridge.upper.x + rx
                readonly property real y1: bridge.upper.y + uOffY
                readonly property real x2: bridge.lower.x + rx
                readonly property real y2: Math.max(y1 + 2, bridge.lower.y + lOffY)
                readonly property real midX: (x1 + x2) * .5
                readonly property real midY: (y1 + y2) * .5

                Shape {
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: bridge.pinColor
                        strokeWidth: 1.2
                        fillColor: "#0a0610"
                        joinStyle: ShapePath.MiterJoin
                        capStyle: ShapePath.FlatCap
                        PathSvg {
                            path: "M" + (riser.x2 - 5).toFixed(1) + " " + riser.y2.toFixed(1)
                                + "L" + riser.x2.toFixed(1) + " " + (riser.y2 - 2.6).toFixed(1)
                                + "L" + (riser.x2 + 5).toFixed(1) + " " + riser.y2.toFixed(1)
                                + "L" + riser.x2.toFixed(1) + " " + (riser.y2 + 2.6).toFixed(1) + "Z"
                        }
                    }
                    ShapePath {
                        strokeColor: "#140b15"
                        strokeWidth: riser.inner ? 5 : 4.2
                        fillColor: "transparent"
                        capStyle: ShapePath.FlatCap
                        PathSvg {
                            path: bridge.severed
                                ? "M" + riser.x1.toFixed(1) + " " + riser.y1.toFixed(1)
                                  + "L" + (riser.x1 + (riser.midX - riser.x1) * .65).toFixed(1) + " "
                                  + (riser.y1 + (riser.midY - riser.y1) * .65).toFixed(1)
                                  + "M" + (riser.x2 + (riser.midX - riser.x2) * .65).toFixed(1) + " "
                                  + (riser.y2 + (riser.midY - riser.y2) * .65).toFixed(1)
                                  + "L" + riser.x2.toFixed(1) + " " + riser.y2.toFixed(1)
                                : "M" + riser.x1.toFixed(1) + " " + riser.y1.toFixed(1)
                                  + "L" + riser.x2.toFixed(1) + " " + riser.y2.toFixed(1)
                        }
                    }
                    ShapePath {
                        strokeColor: bridge.pinColor
                        strokeWidth: bridge.rebuilding ? 2.2 : riser.inner ? 1.8 : 1.4
                        fillColor: "transparent"
                        capStyle: ShapePath.FlatCap
                        PathSvg {
                            path: bridge.severed
                                ? "M" + riser.x1.toFixed(1) + " " + riser.y1.toFixed(1)
                                  + "L" + (riser.x1 + (riser.midX - riser.x1) * .56).toFixed(1) + " "
                                  + (riser.y1 + (riser.midY - riser.y1) * .56).toFixed(1)
                                  + "M" + (riser.x2 + (riser.midX - riser.x2) * .56).toFixed(1) + " "
                                  + (riser.y2 + (riser.midY - riser.y2) * .56).toFixed(1)
                                  + "L" + riser.x2.toFixed(1) + " " + riser.y2.toFixed(1)
                                : "M" + riser.x1.toFixed(1) + " " + riser.y1.toFixed(1)
                                  + "L" + riser.x2.toFixed(1) + " " + riser.y2.toFixed(1)
                        }
                    }
                    ShapePath {
                        strokeColor: bridge.severed && (riser.y2 - riser.y1) > 8
                            ? Theme.danger
                            : "transparent"
                        strokeWidth: bridge.severed && (riser.y2 - riser.y1) > 8 ? 1.8 : 0
                        fillColor: "transparent"
                        capStyle: ShapePath.FlatCap
                        PathSvg {
                            path: bridge.severed && (riser.y2 - riser.y1) > 8
                                ? "M" + (riser.x1 + (riser.midX - riser.x1) * .56 - 2.2).toFixed(1) + " "
                                  + (riser.y1 + (riser.midY - riser.y1) * .56).toFixed(1) + "h4.4"
                                  + "M" + (riser.x2 + (riser.midX - riser.x2) * .56 - 2.2).toFixed(1) + " "
                                  + (riser.y2 + (riser.midY - riser.y2) * .56).toFixed(1) + "h4.4"
                                : "M0 0"
                        }
                    }
                }
                Rectangle {
                    visible: core.animate && riser.inner && !bridge.severed && !bridge.rebuilding
                        && (riser.y2 - riser.y1) > 7
                    readonly property real u: bridge.hot ? 1 - bridge.flowPhase : bridge.flowPhase
                    x: riser.x1 + (riser.x2 - riser.x1) * u - 1.5
                    y: riser.y1 + (riser.y2 - riser.y1) * u - 2
                    width: 3
                    height: 4
                    color: bridge.hot ? "#ffe6de" : "#e8fcff"
                    opacity: Math.sin(Math.PI * u) * .9
                }
            }
        }
    }

    Item {
        id: seed
        visible: core.zooming && opacity > 0.001
        y: 107 * (1 - core.motion)
        opacity: Timeline.span(core.t, -.61, -.32) * (1 - Timeline.span(core.t, .01, .37))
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
                        let d = "";
                        const pts = [[-r, -r + 22], [-r, -r], [-r + 22, -r]];
                        for (let k = 0; k < 4; k++) {
                            const rot = pts.map(p => {
                                let [x, y] = p;
                                for (let n = 0; n < k; n++)
                                    [x, y] = [-y, x];
                                return x.toFixed(2) + " " + y.toFixed(2);
                            });
                            d += "M" + rot[0] + "L" + rot[1] + "L" + rot[2];
                        }
                        return d;
                    }
                }
            }
        }
        Shape {
            x: -29
            y: -22
            scale: 58 / 64
            transformOrigin: Item.TopLeft
            opacity: 1 - Timeline.span(core.t, -.27, .14)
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
        opacity: core.zooming ? Timeline.span(core.t, -.23, .09) : 1
        visible: opacity > 0.001
        transform: [
            Scale {
                xScale: core.zooming ? .26 + .74 * core.expand : 1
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
                opacity: .022 + .018 * core.frame.trace + .012 * core.closure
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
                        const w = 169 + i * 30, h = 77 + i * 14;
                        return "M-" + w + " 0L0 -" + h + "L" + w + " 0L0 " + h + "Z";
                    }).join("")
                }
            }
        }

        Shape {
            z: 1
            x: relayPlate.x * .4
            y: relayPlate.y + 38
            opacity: .52 + .18 * core.closure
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
            index: 2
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
            index: 1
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
            index: 0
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
            readonly property color pen: core.frame.phase < .6 ? Theme.warning : core.ink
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
                        color: Qt.alpha(sweep.pen, .22)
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
                strokeWidth: core.closure > .2 ? 2.4 : 2
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                joinStyle: ShapePath.MiterJoin
                PathSvg {
                    path: {
                        const c = 4.5 * core.closure;
                        const ix = (117 - c).toFixed(1);
                        const ox = (161 - c).toFixed(1);
                        const ty = (-127 + c * .8).toFixed(1);
                        const by = (135 - c * .8).toFixed(1);
                        return "M-" + ix + " " + ty + "H-" + ox + "v34"
                            + "M" + ix + " " + ty + "H" + ox + "v34"
                            + "M-" + ox + " " + (101 - c * .8).toFixed(1) + "V" + by + "H-" + ix
                            + "M" + ox + " " + (101 - c * .8).toFixed(1) + "V" + by + "H" + ix;
                    }
                }
            }
            ShapePath {
                strokeColor: core.closure > .05 ? Theme.danger : "transparent"
                strokeWidth: core.closure > .05 ? 2 : 0
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                PathSvg {
                    path: core.closure > .05
                        ? "M-151 -117h14M151 -117h-14M-151 125h14M151 125h-14"
                        : "M0 0"
                }
            }
        }
        Text {
            z: 7
            renderType: Text.CurveRendering
            text: core.frame.sessionOpen
                ? "SESSION OPEN"
                : core.frame.tracing || core.frame.alarm
                ? "CORE FIREWALL"
                : "SESSION CORE"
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
                return core.branchAt(point.x - 130, point.y - 120) >= 0
            }
        }
        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            gesturePolicy: TapHandler.ReleaseWithinBounds
            onTapped: eventPoint => {
                const p = eventPoint.position;
                const i = core.branchAt(p.x - 130, p.y - 120);
                if (i >= 0)
                    core.picked(i);
            }
        }
    }
}
