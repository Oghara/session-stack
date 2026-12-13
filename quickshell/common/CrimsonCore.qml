pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import QtQuick.Shapes
import "Timeline.js" as Timeline

// The origin is the centre of the plate stack. Wires and the laugh sprite
// stay with the caller. The item takes no focus or keys.
Item {
    id: core
    required property var frame
    required property int watched
    required property bool animate
    required property real pointerX
    required property real pointerY
    readonly property int hoveredBranch: interactive ? branchAt(pointerX, pointerY) : -1
    signal picked(int branch)

    readonly property color bg: Theme.background
    readonly property color host: Theme.host
    readonly property color err: Theme.danger
    readonly property color ink: Theme.ink
    readonly property color rule: Theme.edge
    readonly property var branchInk: [Theme.ink, "#76cbff", Theme.violet]
    readonly property var nodeIds: ["display", "policy", "broker"]

    readonly property real t: frame.t
    readonly property bool waking: frame.state === 1
    readonly property bool zooming: animate && waking && t < .74
    readonly property bool interactive: visible && t > 0 && !zooming
    opacity: waking ? span(t, 0, .32) : 1
    focus: false
    activeFocusOnTab: false

    function span(v, a, b) {
        const x = Math.min(1, Math.max(0, (v - a) / (b - a)));
        return x * x * (3 - 2 * x);
    }
    function tint(a, b, r) {
        a = Qt.color(a); b = Qt.color(b);
        return Qt.rgba(a.r * (1 - r) + b.r * r, a.g * (1 - r) + b.g * r, a.b * (1 - r) + b.b * r, 1);
    }
    // Resting layer heights, without hover separation, so hover never flickers.
    function restY(i) { return 49 * i - 41 + (i - 1) * shift; }
    function inside(px, py, i) {
        const dx = Math.abs(px), dy = py - restY(i), u = 1 - dx / 122;
        return dx <= 122 && dy >= -53 * u && dy <= 26 + 56 * u;
    }
    function branchAt(px, py) {
        for (let i = 0; i < 3; i++) if (inside(px, py, i)) return i;
        return -1;
    }

    // Ambient clock; the deck uses wall seconds for the same sway.
    property real clock: 0
    FrameAnimation {
        running: core.animate && core.visible
        onTriggered: core.clock += frameTime
    }
    // A hit parts the plates. At extraction they draw together and latch.
    readonly property real latch: frame.encore ? Timeline.span(t, Timeline.relayBreached, Timeline.sessionReady) : 0
    readonly property real shift: (frame.trace || 0) * 10 + (animate ? Math.sin(clock * 1.7) * 3 : 0)
                                  - 16 * latch

    // Pointer perspective, smoothed and bounded to a few board units.
    property real lookX: interactive && animate && pointerX > -5000 ? Math.max(-1, Math.min(1, pointerX / 420)) : 0
    property real lookY: interactive && animate && pointerX > -5000 ? Math.max(-1, Math.min(1, pointerY / 300)) : 0
    Behavior on lookX { enabled: core.animate; SmoothedAnimation { velocity: 2.4 } }
    Behavior on lookY { enabled: core.animate; SmoothedAnimation { velocity: 2.4 } }

    readonly property real expand: span(t, -.28, .64)
    readonly property real motion: span(t, -.50, .74)

    // Wake seed: four corner brackets and the plate logo rising to the core.
    Item {
        id: seed
        visible: core.zooming && opacity > 0.001
        y: 107 * (1 - core.motion)
        opacity: core.span(core.t, -.61, -.32) * (1 - core.span(core.t, .01, .37))
        readonly property real radius: 38 + 160 * core.expand
        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: core.frame.held ? core.ink : core.host; strokeWidth: 2; fillColor: "transparent"
                capStyle: ShapePath.FlatCap; joinStyle: ShapePath.MiterJoin
                PathSvg {
                    path: {
                        const r = seed.radius;
                        let d = "";
                        const pts = [[-r, -r + 22], [-r, -r], [-r + 22, -r]];
                        for (let k = 0; k < 4; k++) {
                            const rot = pts.map(p => {
                                let [x, y] = p;
                                for (let n = 0; n < k; n++) [x, y] = [-y, x];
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
            x: -29; y: -22; scale: 58 / 64; transformOrigin: Item.TopLeft
            opacity: 1 - core.span(core.t, -.27, .14)
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"; fillColor: core.host
                fillRule: ShapePath.OddEvenFill
                PathSvg { path: "M0 0H64V48H51V19L35 48H29L13 19V48H0ZM21 9L32 30L43 9Z" }
            }
        }
    }

    Item {
        id: art
        opacity: core.zooming ? core.span(core.t, -.23, .09) : 1
        visible: opacity > 0.001
        transform: [
            Scale { xScale: core.zooming ? .26 + .74 * core.expand : 1; yScale: xScale },
            Translate { y: core.zooming ? 107 * (1 - core.motion) : 0 }
        ]

        // Low-opacity contour bands supply a local glow without a full-window shader.
        Repeater {
            model: 4
            SwitchboardPath {
                required property int index
                path:"M-124 -41L0 -95L124 -41V84L0 140L-124 84Z"
                stroke:core.frame.alarm || core.frame.tracing ? core.host : core.ink
                thickness:14 + index * 19
                opacity: .022 + .018 * core.frame.trace
            }
        }

        // Dotted orbit rings, sliding slightly against the pointer.
        Shape {
            x: -2 * core.lookX; y: -1.5 * core.lookY
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: core.rule; strokeWidth: 1; fillColor: "transparent"
                strokeStyle: ShapePath.DashLine; dashPattern: [4, 8]
                capStyle: ShapePath.FlatCap; joinStyle: ShapePath.MiterJoin
                PathSvg {
                    path: [0, 1, 2].map(i => {
                        const w = 169 + i * 30, h = 77 + i * 14;
                        return "M-" + w + " 0L0 -" + h + "L" + w + " 0L0 " + h + "Z";
                    }).join("")
                }
            }
        }

        Repeater {
            model: 3
            CrimsonPlate {
                id: layer
                required property int index
                readonly property var worker: core.frame.workers[index]
                readonly property var node: core.frame.nodes[core.nodeIds[index]]
                readonly property bool dead: !!worker.dead
                readonly property real hp: worker.health
                z: 3 - index
                health: hp
                readonly property bool threatened: core.frame.target === index || (worker.attacked && !worker.dead
                    && !core.frame.turned && core.frame.tier >= 3)
                intrusion: dead ? 1 : threatened ? 1 - hp : 0
                repair: worker.replacement ? worker.rebuild : 1
                arc: core.animate && threatened ? (Math.floor(core.clock * 12) + index) % 4 : -1

                // Selection, hover and ICE hits ease rather than jump.
                property real dim: core.watched >= 0 ? Number(core.watched !== index)
                                    : core.frame.target >= 0 && !threatened && core.frame.assist !== index ? .36 : 0
                property real lift: core.hoveredBranch === index ? 1 : 0
                property real gap: core.hoveredBranch < 0 || core.hoveredBranch === index ? 0
                                   : index < core.hoveredBranch ? -1 : 1
                property real knock: (dead ? 10 : 9 * intrusion) * (index % 2 ? 1 : -1)
                property real eject: (index - 1) * 7 * intrusion
                property real hit: 0
                Behavior on dim { enabled: core.animate; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                Behavior on lift { enabled: core.animate; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on gap { enabled: core.animate; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                Behavior on knock { enabled: core.animate; NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                onDeadChanged: if (dead && core.animate) hitPulse.restart()
                SequentialAnimation {
                    id: hitPulse
                    NumberAnimation { target: layer; property: "hit"; to: 1; duration: 70; easing.type: Easing.OutQuad }
                    NumberAnimation { target: layer; property: "hit"; to: 0; duration: 420; easing.type: Easing.InOutQuad }
                }

                readonly property real depth: 1 - index
                readonly property real sway: core.animate ? Math.sin(core.clock * 34) * 5 * (1 - hp) * hp : 0
                x: knock + sway + 3.5 * depth * core.lookX
                y: core.restY(index) + eject + 11 * gap - 3 * lift + 2.5 * depth * core.lookY
                scale: 1 + .025 * hit
                ink: {
                    const claim = node ? node.claim : 0;
                    const c = core.tint(core.frame.fighting ? core.err : core.host, core.branchInk[index], claim);
                    return core.tint(core.tint(core.tint(c, core.bg, .58 * dim), "#ffffff", .14 * lift), core.err, .5 * hit);
                }
                logoInk: ink
                property real logoOn: index === 0 && !core.frame.encore && core.frame.incident !== "sweep"
                                     && (!core.frame.fighting || core.frame.recovering) ? 1 : 0
                Behavior on logoOn { enabled: core.animate; NumberAnimation { duration: 300 } }
                logo: logoOn
            }
        }

        // The side catches follow the shrinking stack and lock into the edge rails.
        Repeater {
            model: core.frame.encore ? 2 : 0
            Item {
                id: catchRail
                required property int index
                x: (index ? 1 : -1) * (152 - 29 * core.latch)
                y: 8
                opacity: core.latch
                transform: Scale { xScale: catchRail.index ? -1 : 1 }
                SwitchboardPath {
                    path:"M0 -34H-10L-17 -27V40L-10 47H0L-5 41V-28Z"
                    stroke: core.ink; thickness: 2; fill: "#162d3e"
                }
                SwitchboardPath {
                    path:"M-19 -9H-10M-19 0H-10M-19 9H-10"
                    stroke: "#d8f6ff"; thickness: 3
                }
            }
        }

        CrimsonIce {
            objectName: "blackIce"
            z: 5
            frame: core.frame
            animate: core.animate
            clock: core.clock
            lookX: core.lookX
            lookY: core.lookY
        }

        // A host scan crosses the stack and turns blue at Ghost's intercept.
        Item {
            id:sweep
            z: 6
            visible:core.frame.incident==="sweep" && core.animate
            readonly property color pen: core.frame.phase<.6 ? Theme.warning : core.ink
            property real progress:0
            x:-145; y:-104+230*progress
            opacity:Math.min(1,progress*8,(1-progress)*8)
            NumberAnimation on progress {
                running:sweep.visible
                from:0; to:1; duration:2000
            }
            Rectangle {
                width:290; height:37; y:-37
                gradient: Gradient {
                    GradientStop { position:0; color:"transparent" }
                    GradientStop { position:1; color:Qt.alpha(sweep.pen,.22) }
                }
            }
            SwitchboardPath { path:"M0 0H290M-7 -4L0 0L-7 4M297 -4L290 0L297 4"; stroke:sweep.pen; thickness:2 }
        }

        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: core.frame.held ? core.ink : core.host; strokeWidth: 2; fillColor: "transparent"
                capStyle: ShapePath.FlatCap; joinStyle: ShapePath.MiterJoin
                PathSvg { path: "M-117 -127h-44v34M117 -127h44v34M-161 101v34h44M161 101v34h-44" }
            }
        }
        Text {
            renderType: Text.CurveRendering
            text: core.frame.held ? "SESSION OPEN" : core.frame.tracing || core.frame.alarm ? "CORE FIREWALL" : "SESSION CORE"
            color: core.frame.held ? core.ink : core.host
            font.family: Theme.mono; font.pixelSize: 17; font.letterSpacing: 2.7
            x: -(implicitWidth - font.letterSpacing) / 2
            y: -154 - baselineOffset
        }
    }

    // Accepts presses only on a plate; everything else passes through.
    Item {
        x: -130; y: -120; width: 260; height: 300
        enabled: core.interactive
        containmentMask: QtObject {
            function contains(point: point): bool {
                return core.branchAt(point.x - 130, point.y - 120) >= 0;
            }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler {
            gesturePolicy: TapHandler.ReleaseWithinBounds
            onTapped: eventPoint => {
                const p = eventPoint.position;
                const i = core.branchAt(p.x - 130, p.y - 120);
                if (i >= 0) core.picked(i);
            }
        }
    }
}
