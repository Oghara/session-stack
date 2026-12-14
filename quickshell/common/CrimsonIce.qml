pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline

// The sentry rests in the top bracket. Its armored vanes cock open on target
// lock, snap on strike, clamp into a containment seal on failure, and shatter on breach.
Item {
    id: eye
    required property var frame
    required property bool animate
    property bool cinematic: animate
    required property real lookX
    required property real lookY
    required property real clock
    readonly property real t: frame.t
    readonly property bool scanning: frame.incident === "sweep"
    readonly property bool routed: frame.accepted && frame.turned
    readonly property real burst: routed ? Timeline.span(t, Timeline.relayBreached - .21, Timeline.relayBreached + .32) : 0
    readonly property real retreat: frame.recovering ? Timeline.span(t, Timeline.sessionReady, Timeline.sessionReady + .78) : 0
    readonly property real opening: scanning ? Math.sin(Math.PI * frame.phase) * .78 :
        frame.fighting ? Timeline.span(t, Timeline.traceStarted, Timeline.traceStarted + .36) * (1 - retreat) : 0
    readonly property real strain: routed ? 1 - frame.iceIntegrity : 0
    readonly property bool shattered: frame.payoff === "shatter"
    readonly property color ink: scanning ? Theme.warning : Theme.danger
    readonly property color hotInk: scanning ? "#ffe6a8" : "#ffe9df"

    // Pure timeline-sampleable antagonist anticipation before each kill & during authPending hold.
    readonly property real anticipation: {
        if (!frame.fighting || frame.recovering || routed || frame.alarm && t >= Timeline.lastProxyLost) return 0;
        let a = !frame.turned ? Timeline.span(t, 4.45, Timeline.authPending) * .72 : 0;
        const idx = frame.target;
        if (idx >= 0 && frame.workers && frame.workers[idx] && frame.loss) {
            const tw = frame.workers[idx];
            if (!tw.dead) {
                const lossT = frame.loss[idx];
                const canKill = !frame.accepted || idx === frame.outer;
                const timeLead = canKill ? Timeline.span(t, lossT - .44, lossT - .03) : 0;
                const hpLead = Timeline.span(1 - tw.health, .40, .96) * .85;
                a = Math.max(a, timeLead, hpLead);
            }
        }
        return Math.max(0, Math.min(1, a));
    }

    // Pure sampleable kill-strike lunge from frame.t and frame.loss.
    readonly property var strikeState: {
        let best = 0, dx = 0, dy = 0;
        if (frame.fighting && !frame.recovering && frame.loss) {
            for (let i = 0; i < 3; i++) {
                if (frame.accepted && i !== frame.outer) continue;
                const age = t - frame.loss[i];
                if (age >= 0 && age < .38) {
                    const s = Timeline.span(age, 0, .045) * (1 - Timeline.span(age, .045, .38));
                    if (s > best) {
                        best = s;
                        dx = i === 1 ? 1 : -1;
                        dy = i === 2 ? 1 : -.35;
                    }
                }
            }
        }
        return { power: best, dx: dx, dy: dy };
    }
    readonly property real strike: strikeState.power

    // Deliberate failed closure: clamps down across the core once the last proxy falls.
    readonly property real closure: !frame.accepted && frame.alarm && !frame.recovering
        ? Timeline.span(t, Timeline.lastProxyLost, Timeline.patchStarted + .45)
        : 0
    // During ICEbreaker recovery, the containment clamps visibly crack open and retract.
    readonly property real seal: frame.recovering
        ? (1 - Timeline.span(t, Timeline.sessionReady, Timeline.bridgeReady)) * (1 - retreat)
        : closure

    readonly property real jitter: cinematic && strain > 0 ? Math.sin(t * 70) * 4 * strain : 0
    readonly property real coilPulse: animate && (anticipation > .15 || seal > .5)
        ? Math.sin(clock * (anticipation > .15 ? 9 : 2.6)) * .5 + .5
        : 0
    readonly property real blink: frame.denied && animate
        ? 1 - .86 * Math.sin(Math.PI * Math.min(1, (clock + 1.9) % 4.8 / .23))
        : 1

    property real aimX: scanning ? 2 * frame.phase - 1
        : strike > .05 ? strikeState.dx
        : seal > .5 ? lookX * .35
        : frame.sight < 0 ? lookX : frame.sight === 1 ? 1 : -1
    property real aimY: scanning ? 0
        : strike > .05 ? strikeState.dy
        : seal > .5 ? .25 + lookY * .25
        : frame.sight < 0 ? lookY : frame.sight === 2 ? 1 : -.46
    Behavior on aimX { enabled: eye.animate; NumberAnimation { duration: 135; easing.type: Easing.OutCubic } }
    Behavior on aimY { enabled: eye.animate; NumberAnimation { duration: 135; easing.type: Easing.OutCubic } }

    x: jitter + strikeState.dx * strike * 9
    y: -127 + (84 - frame.trace * 12) * opening - 5 * anticipation + 6 * strike + 7 * seal
    visible: opacity > .001
    opacity: Timeline.span(t, .7, 1.22) * (1 - burst) * (1 - retreat)
        * (.58 + .05 * Math.min(3, Math.max(0, frame.tier - 1)) + .37 * opening)
    transform: Scale {
        xScale: (.38 + .62 * eye.opening) * (1 + .05 * eye.anticipation - .03 * eye.strike)
        yScale: (.11 + .89 * eye.opening * eye.blink) * (1 - .14 * eye.seal + .06 * eye.anticipation)
    }

    // A second segmented shell separates the eye from the top plate.
    SwitchboardPath {
        visible: eye.opening > .01
        opacity: eye.opening * (1-eye.burst)
        path: "M-130 -10L-86 -41L-47 -48M-110 25L-79 45L-49 49M130 -10L86 -41L47 -48M110 25L79 45L49 49M-60 -39L-32 -52H32L60 -39M-58 37L-32 49H32L58 37"
        stroke: eye.ink; thickness: 2.5
    }
    // Main eye cavity housing.
    SwitchboardPath {
        path: "M-92 0L-32 -36H30L92 0L27 36H-34Z"
        stroke: eye.strike > .15 ? eye.hotInk : eye.ink
        thickness: eye.seal > .2 ? 2.6 : 2
        fill: "#120911"
        opacity: 1 - eye.burst
    }

    // Internal weapon-channel inner glow visible as vanes flare open during anticipation.
    SwitchboardPath {
        visible: (eye.anticipation > .05 || eye.strike > .05) && eye.burst < .9
        path: "M-82 0L-28 -30H26L82 0L24 30H-30Z"
        stroke: eye.strike > .15 ? eye.hotInk : Theme.danger
        thickness: 1.6
        opacity: Math.max(eye.anticipation * (.55 + .35 * eye.coilPulse), eye.strike) * (1 - eye.burst)
    }

    // Tier-scaled predator crown spikes & flank mandibles (tiers 2..4), moving cleanly with flare & closure.
    Shape {
        id: crownShape
        visible: eye.frame.tier >= 2 && eye.opening > .2 && eye.burst < .95
        opacity: (1 - eye.burst) * Math.min(1, eye.opening * 1.4)
        preferredRendererType: Shape.CurveRenderer
        readonly property real spreadX: eye.anticipation * 5 - eye.strike * 3 - eye.seal * 8
        readonly property real spreadY: eye.anticipation * 3 - eye.strike * 2 - eye.seal * 4
        // Tier 2+: side flank barbs.
        ShapePath {
            strokeColor: eye.ink; strokeWidth: 1.8; fillColor: "#421420"
            joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
            PathSvg {
                path: {
                    const sx = crownShape.spreadX;
                    return "M" + (-92 - sx).toFixed(1) + " -3L" + (-110 - sx).toFixed(1) + " -10L" + (-99 - sx).toFixed(1) + " 4Z"
                         + "M" + (92 + sx).toFixed(1) + " -3L" + (110 + sx).toFixed(1) + " -10L" + (99 + sx).toFixed(1) + " 4Z";
                }
            }
        }
        // Tier 3+: dorsal crown chevrons.
        ShapePath {
            strokeColor: eye.frame.tier >= 3 ? eye.ink : "transparent"
            strokeWidth: eye.frame.tier >= 3 ? 1.8 : 0
            fillColor: eye.frame.tier >= 3 ? "#5e1a28" : "transparent"
            joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
            PathSvg {
                path: {
                    if (eye.frame.tier < 3) return "M0 0";
                    const sy = crownShape.spreadY;
                    return "M-34 " + (-38 - sy).toFixed(1) + "L-20 " + (-49 - sy).toFixed(1) + "L-8 " + (-41 - sy).toFixed(1) + "Z"
                         + "M34 " + (-38 - sy).toFixed(1) + "L20 " + (-49 - sy).toFixed(1) + "L8 " + (-41 - sy).toFixed(1) + "Z";
                }
            }
        }
        // Tier 4: central elite sentinel crest.
        ShapePath {
            strokeColor: eye.frame.tier >= 4 ? eye.hotInk : "transparent"
            strokeWidth: eye.frame.tier >= 4 ? 1.6 : 0
            fillColor: eye.frame.tier >= 4 ? eye.ink : "transparent"
            joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
            PathSvg {
                path: {
                    if (eye.frame.tier < 4) return "M0 0";
                    const sy = crownShape.spreadY;
                    return "M-9 " + (-42 - sy).toFixed(1) + "L0 " + (-53 - sy).toFixed(1) + "L9 " + (-42 - sy).toFixed(1) + "L0 " + (-37 - sy).toFixed(1) + "Z";
                }
            }
        }
    }

    // Failed closure: heavy mechanical containment clamp jaws locking down over the core crown.
    Repeater {
        model: eye.seal > .01 ? 2 : 0
        Item {
            id: clampJaw
            required property int index
            readonly property int side: index ? 1 : -1
            x: side * (78 - 18 * eye.seal)
            y: 12 + 18 * eye.seal
            rotation: side * (-22 * (1 - eye.seal))
            opacity: Math.min(1, eye.seal * 1.5) * (1 - eye.burst)
            transform: Scale { xScale: clampJaw.side }
            SwitchboardPath {
                path: "M-8 -10H10L18 6L6 24H-10L-2 8Z"
                stroke: eye.ink; thickness: 2; fill: "#280d18"
            }
            SwitchboardPath {
                path: "M-4 2H9M-2 10H11M-4 17H6"
                stroke: Theme.danger; thickness: 2
            }
        }
    }

    // Predator iris & targeting reticle (clamped/framed by the internal shutter blades below).
    Item {
        x: eye.aimX * (28 - 10 * eye.seal)
        y: eye.aimY * (6 - 3 * eye.seal)
        opacity: 1 - eye.burst
        SwitchboardPath {
            path: "M-31 0L-19 -21H14L31 0L16 21H-16Z"
            stroke: eye.strike > .15 ? eye.hotInk : eye.ink
            thickness: 2.5; fill: "#471725"
        }
        SwitchboardPath {
            path: "M-22 0L0 -22L22 0L0 22Z"
            stroke: eye.ink; thickness: 2; fill: "#100814"
        }
        // Razor pupil narrows tightly during anticipation and widens in alarm under breach strain.
        Item {
            transform: Scale {
                xScale: Math.max(.52, 1 - .38 * eye.anticipation + .28 * eye.strain)
                yScale: Math.max(.75, 1 + .12 * eye.strike)
            }
            SwitchboardPath {
                path: "M-8 0L0 -16L8 0L0 16Z"
                stroke: "transparent"; fill: eye.ink
            }
            Rectangle {
                x: -2; y: -8; width: 4; height: 16
                color: eye.strike > .15 ? "#ffffff" : Theme.paper
            }
            Rectangle { x: 9; y: -9; width: 5; height: 5; color: Theme.paper }
        }
        // Targeting reticle brackets converging around the iris on anticipation / scan / strike.
        SwitchboardPath {
            visible: eye.anticipation > .05 || eye.strike > .05 || eye.scanning
            readonly property real pad: 12 * (1 - eye.anticipation) - 3 * eye.strike
            path: "M" + (-38 - pad).toFixed(1) + " -10l-7 10l7 10M" + (38 + pad).toFixed(1) + " -10l7 10l-7 10"
                + "M-12 " + (-24 - pad * .4).toFixed(1) + "H12M-12 " + (24 + pad * .4).toFixed(1) + "H12"
            stroke: eye.strike > .15 ? eye.hotInk : eye.ink
            thickness: eye.strike > .15 ? 2.4 : 1.7
            opacity: Math.max(eye.anticipation, eye.strike, eye.scanning ? .85 : 0)
        }
    }

    // Internal mechanical shutter lids: tucked strictly inside the hex cavity; narrow on anticipation, clamp into a cold visor slit on failure.
    Item {
        visible: (eye.anticipation > .05 || eye.seal > .02) && eye.burst < .95
        opacity: (1 - eye.burst) * Math.min(1, Math.max(eye.anticipation * 1.1, eye.seal * 1.6))
        readonly property real drop: 4.5 * eye.anticipation + 10.5 * eye.seal
        SwitchboardPath {
            y: -21 + parent.drop
            path: "M-48 -9H46L34 4H-36Z"
            stroke: eye.ink; thickness: 1.5; fill: "#1b0b15"
        }
        SwitchboardPath {
            y: 21 - parent.drop
            path: "M-48 9H46L34 -4H-36Z"
            stroke: eye.ink; thickness: 1.5; fill: "#1b0b15"
        }
        // Glowing visor rim along the sealed slit during failed closure.
        SwitchboardPath {
            visible: eye.seal > .2
            path: "M-36 " + (-17 + parent.drop).toFixed(1) + "H34M-36 " + (17 - parent.drop).toFixed(1) + "H34"
            stroke: Theme.danger; thickness: 1.5; opacity: eye.seal
        }
    }

    // Four articulated armor vanes: flare back on anticipation, snap on strike, clamp shut on failure, blow out on breach.
    Repeater {
        model: [
            "M-105 -3L-41 -44H-6L-16 -32H-35L-81 -3Z",
            "M1 -44H30L83 -13H60L29 -30H-8Z",
            "M-96 4H-75L-30 30H-9L0 43H-36Z",
            "M-1 30H29L81 0H107L37 43H10Z"
        ]
        Item {
            id: vane
            required property int index
            required property string modelData
            readonly property int side: index % 2 ? 1 : -1
            readonly property int half: index < 2 ? -1 : 1
            x: side * (eye.anticipation * 7 - eye.strike * 5 - eye.seal * 9 + eye.burst * (eye.shattered ? 108 : 68))
            y: half * (eye.anticipation * 4 - eye.strike * 3 - eye.seal * 6 + eye.strain * 5 + eye.burst * (index % 2 ? 27 : 57))
            rotation: side * half * (-eye.anticipation * 6 + eye.strike * 4 - eye.seal * 7 + eye.burst * 26)
            SwitchboardPath {
                path: vane.modelData
                stroke: eye.strike > .15 ? eye.hotInk : eye.ink
                thickness: eye.seal > .3 ? 2 : 1.5
                fill: vane.index === 0 || vane.index === 3 ? eye.ink : "#67202c"
            }
        }
    }

    // Outer optical sight & sensor leads.
    SwitchboardPath {
        path: "M-111 5H-125M90 -10H113M115 -10H122M34 30L80 4M-56 -17L-36 -30"
        stroke: eye.ink; thickness: 3
        opacity: 1 - eye.burst
    }

    // Escalation tier tally marks (1..4).
    Repeater {
        model: eye.frame.tier
        Rectangle {
            required property int index
            x: 76 + index * 8; y: -29; width: 4; height: 12
            rotation: -34; color: eye.ink
            opacity: 1 - eye.burst
        }
    }

    // Breach fracture veins spreading across the sentry during Leech's assault.
    SwitchboardPath {
        visible: eye.strain > .08 && eye.burst < .92
        path: "M-58 -24L-32 -8L-44 14M28 -28L12 -6L38 12M-16 26L4 10L26 24"
        stroke: "#d8c8ff"; thickness: 1.8
        opacity: eye.strain * (1 - eye.burst)
    }

    // Deterministic shatter debris on relay breach.
    Repeater {
        model: eye.strain > 0 ? (eye.shattered ? 32 : 16) : 0
        Rectangle {
            required property int index
            readonly property real angle: index * 2.4
            readonly property real distance: eye.burst * (78 + index % 7 * 13)
            width: 3 + index % 5; height: index % 3 ? 5 : 11
            x: Math.cos(angle) * (38 + distance)
            y: Math.sin(angle) * (19 + distance * .7) + 32 * eye.burst * eye.burst
            rotation: eye.burst * 150 + 19 * index
            color: index % 3 ? eye.ink : "#e4d7ff"
            opacity: eye.strain
        }
    }
}
