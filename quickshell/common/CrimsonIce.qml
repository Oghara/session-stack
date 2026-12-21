pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck
import "Timeline.js" as Timeline

// The eye tracks a target until the strike, then turns to the next live daemon.
Item {
    id: eye

    required property var frame
    required property bool animate
    required property real lookX
    required property real lookY
    required property real clock

    property bool cinematic: animate

    readonly property real t: frame.t
    readonly property bool scanning: frame.incident === "sweep"
    readonly property real burst: frame.accepted
        ? Timeline.span(t, Timeline.relayBreached - 0.21, Timeline.relayBreached + 0.32)
        : 0
    readonly property real retreat: frame.recovering
        ? Timeline.span(t, Timeline.sessionReady, Timeline.sessionReady + 0.78)
        : 0
    readonly property real opening: {
        if (scanning)
            return Math.sin(Math.PI * frame.phase) * 0.78;
        if (frame.fighting)
            return Timeline.span(t, Timeline.traceStarted, Timeline.traceStarted + 0.36) * (1 - retreat);
        return 0;
    }
    readonly property real strain: frame.accepted ? 1 - frame.iceIntegrity : 0
    readonly property bool shattered: frame.payoff === "shatter"
    readonly property color ink: scanning ? Theme.warning : Theme.danger
    readonly property color hotInk: scanning ? "#ffe6a8" : "#ffe9df"

    // Hold the eye partly open while waiting for the verdict.
    readonly property real anticipation: {
        if (!frame.fighting || frame.recovering || frame.accepted || t >= Timeline.lastProxyLost)
            return 0;
        const hold = frame.resultVisible
            ? 0
            : Timeline.span(t, Timeline.iceWindup, Timeline.authPending) * 0.72;
        const target = frame.daemons[frame.target];
        if (!target || target.dead)
            return hold;
        const windup = Timeline.span(t, target.lostAt - 0.44, target.lostAt - 0.03);
        const damage = Timeline.span(1 - target.health, 0.40, 0.96) * 0.85;
        return Math.max(hold, windup, damage);
    }

    // Follow the daemon that just fell, even after the reticle moves on.
    readonly property int struckDaemon: {
        if (!frame.fighting || frame.recovering)
            return -1;
        for (let i = 0; i < frame.daemons.length; i++) {
            const age = frame.daemons[i].lossAge;
            if (age > 0 && age < 0.38)
                return i;
        }
        return -1;
    }

    readonly property real strike: struckDaemon < 0
        ? 0
        : Timeline.pulse(frame.daemons[struckDaemon].lossAge, 0.045, 0.38)
    readonly property real strikeX: struckDaemon === Deck.GHOST ? 1 : -1
    readonly property real strikeY: struckDaemon === Deck.LEECH ? 1 : -0.35
    readonly property real seal: frame.recovering
        ? (1 - Timeline.span(t, Timeline.sessionReady, Timeline.bridgeReady)) * (1 - retreat)
        : frame.closure

    readonly property real jitter: cinematic && strain > 0 ? Math.sin(t * 70) * 4 * strain : 0
    readonly property real coilPulse: animate && (anticipation > 0.15 || seal > 0.5)
        ? Math.sin(clock * (anticipation > 0.15 ? 9 : 2.6)) * 0.5 + 0.5
        : 0
    readonly property real blink: frame.denied && animate
        ? 1 - 0.86 * Math.sin(Math.PI * Math.min(1, ((clock + 1.9) % 4.8) / 0.23))
        : 1

    property real aimX: {
        if (scanning)
            return 2 * frame.phase - 1;
        if (strike > 0.05)
            return strikeX;
        if (seal > 0.5)
            return lookX * 0.35;
        if (frame.sight < 0)
            return lookX;
        return frame.sight === Deck.GHOST ? 1 : -1;
    }

    property real aimY: {
        if (scanning)
            return 0;
        if (strike > 0.05)
            return strikeY;
        if (seal > 0.5)
            return 0.25 + lookY * 0.25;
        if (frame.sight < 0)
            return lookY;
        return frame.sight === Deck.LEECH ? 1 : -0.46;
    }

    Behavior on aimX {
        enabled: eye.animate
        NumberAnimation {
            duration: 135
            easing.type: Easing.OutCubic
        }
    }
    Behavior on aimY {
        enabled: eye.animate
        NumberAnimation {
            duration: 135
            easing.type: Easing.OutCubic
        }
    }

    x: jitter + strikeX * strike * 9
    y: -127 + (84 - frame.trace * 12) * opening - 5 * anticipation + 6 * strike + 7 * seal
    visible: opacity > 0.001
    opacity: Timeline.span(t, 0.7, 1.22) * (1 - burst) * (1 - retreat)
        * (0.58 + 0.05 * Math.min(3, Math.max(0, frame.tier - 1)) + 0.37 * opening)

    transform: Scale {
        xScale: (0.38 + 0.62 * eye.opening) * (1 + 0.05 * eye.anticipation - 0.03 * eye.strike)
        yScale: (0.11 + 0.89 * eye.opening * eye.blink) * (1 - 0.14 * eye.seal + 0.06 * eye.anticipation)
    }

    component CrownSpike: ShapePath {
        property alias svgPath: svg.path
        joinStyle: ShapePath.MiterJoin
        capStyle: ShapePath.FlatCap
        PathSvg {
            id: svg
        }
    }

    SwitchboardPath {
        visible: eye.opening > 0.01
        opacity: eye.opening * (1 - eye.burst)
        path: "M-130 -10L-86 -41L-47 -48M-110 25L-79 45L-49 49M130 -10L86 -41L47 -48M110 25L79 45L49 49M-60 -39L-32 -52H32L60 -39M-58 37L-32 49H32L58 37"
        stroke: eye.ink
        thickness: 2.5
    }

    SwitchboardPath {
        path: "M-92 0L-32 -36H30L92 0L27 36H-34Z"
        stroke: eye.strike > 0.15 ? eye.hotInk : eye.ink
        thickness: eye.seal > 0.2 ? 2.6 : 2
        fill: "#120911"
        opacity: 1 - eye.burst
    }

    SwitchboardPath {
        visible: (eye.anticipation > 0.05 || eye.strike > 0.05) && eye.burst < 0.9
        path: "M-82 0L-28 -30H26L82 0L24 30H-30Z"
        stroke: eye.strike > 0.15 ? eye.hotInk : Theme.danger
        thickness: 1.6
        opacity: Math.max(eye.anticipation * (0.55 + 0.35 * eye.coilPulse), eye.strike) * (1 - eye.burst)
    }

    // Higher tiers add spikes to the crown.
    Shape {
        id: crownShape
        visible: eye.frame.tier >= 2 && eye.opening > 0.2 && eye.burst < 0.95
        opacity: (1 - eye.burst) * Math.min(1, eye.opening * 1.4)
        preferredRendererType: Shape.CurveRenderer

        readonly property real spreadX: eye.anticipation * 5 - eye.strike * 3 - eye.seal * 8
        readonly property real spreadY: eye.anticipation * 3 - eye.strike * 2 - eye.seal * 4

        CrownSpike {
            strokeColor: eye.ink
            strokeWidth: 1.8
            fillColor: "#421420"
            svgPath: {
                const sx = crownShape.spreadX;
                return "M" + (-92 - sx).toFixed(1) + " -3L" + (-110 - sx).toFixed(1) + " -10L"
                    + (-99 - sx).toFixed(1) + " 4Z"
                    + "M" + (92 + sx).toFixed(1) + " -3L" + (110 + sx).toFixed(1) + " -10L"
                    + (99 + sx).toFixed(1) + " 4Z";
            }
        }

        CrownSpike {
            strokeColor: eye.frame.tier >= 3 ? eye.ink : "transparent"
            strokeWidth: eye.frame.tier >= 3 ? 1.8 : 0
            fillColor: eye.frame.tier >= 3 ? "#5e1a28" : "transparent"
            svgPath: {
                if (eye.frame.tier < 3)
                    return "M0 0";
                const sy = crownShape.spreadY;
                return "M-34 " + (-38 - sy).toFixed(1) + "L-20 " + (-49 - sy).toFixed(1) + "L-8 "
                    + (-41 - sy).toFixed(1) + "Z"
                    + "M34 " + (-38 - sy).toFixed(1) + "L20 " + (-49 - sy).toFixed(1) + "L8 "
                    + (-41 - sy).toFixed(1) + "Z";
            }
        }

        CrownSpike {
            strokeColor: eye.frame.tier >= 4 ? eye.hotInk : "transparent"
            strokeWidth: eye.frame.tier >= 4 ? 1.6 : 0
            fillColor: eye.frame.tier >= 4 ? eye.ink : "transparent"
            svgPath: {
                if (eye.frame.tier < 4)
                    return "M0 0";
                const sy = crownShape.spreadY;
                return "M-9 " + (-42 - sy).toFixed(1) + "L0 " + (-53 - sy).toFixed(1) + "L9 "
                    + (-42 - sy).toFixed(1) + "L0 " + (-37 - sy).toFixed(1) + "Z";
            }
        }
    }

    Repeater {
        model: eye.seal > 0.01 ? 2 : 0
        Item {
            id: clampJaw
            required property int index
            readonly property int side: index ? 1 : -1

            x: side * (78 - 18 * eye.seal)
            y: 12 + 18 * eye.seal
            rotation: side * (-22 * (1 - eye.seal))
            opacity: Math.min(1, eye.seal * 1.5) * (1 - eye.burst)
            transform: Scale {
                xScale: clampJaw.side
            }

            SwitchboardPath {
                path: "M-8 -10H10L18 6L6 24H-10L-2 8Z"
                stroke: eye.ink
                thickness: 2
                fill: "#280d18"
            }
            SwitchboardPath {
                path: "M-4 2H9M-2 10H11M-4 17H6"
                stroke: Theme.danger
                thickness: 2
            }
        }
    }

    Item {
        x: eye.aimX * (28 - 10 * eye.seal)
        y: eye.aimY * (6 - 3 * eye.seal)
        opacity: 1 - eye.burst

        SwitchboardPath {
            path: "M-31 0L-19 -21H14L31 0L16 21H-16Z"
            stroke: eye.strike > 0.15 ? eye.hotInk : eye.ink
            thickness: 2.5
            fill: "#471725"
        }

        SwitchboardPath {
            path: "M-22 0L0 -22L22 0L0 22Z"
            stroke: eye.ink
            thickness: 2
            fill: "#100814"
        }

        Item {
            transform: Scale {
                xScale: Math.max(0.52, 1 - 0.38 * eye.anticipation + 0.28 * eye.strain)
                yScale: Math.max(0.75, 1 + 0.12 * eye.strike)
            }

            SwitchboardPath {
                path: "M-8 0L0 -16L8 0L0 16Z"
                stroke: "transparent"
                fill: eye.ink
            }
            Rectangle {
                x: -2
                y: -8
                width: 4
                height: 16
                color: eye.strike > 0.15 ? "#ffffff" : Theme.paper
            }
            Rectangle {
                x: 9
                y: -9
                width: 5
                height: 5
                color: Theme.paper
            }
        }

        SwitchboardPath {
            visible: eye.anticipation > 0.05 || eye.strike > 0.05 || eye.scanning
            readonly property real pad: 12 * (1 - eye.anticipation) - 3 * eye.strike
            path: "M" + (-38 - pad).toFixed(1) + " -10l-7 10l7 10M" + (38 + pad).toFixed(1)
                + " -10l7 10l-7 10"
                + "M-12 " + (-24 - pad * 0.4).toFixed(1) + "H12M-12 "
                + (24 + pad * 0.4).toFixed(1) + "H12"
            stroke: eye.strike > 0.15 ? eye.hotInk : eye.ink
            thickness: eye.strike > 0.15 ? 2.4 : 1.7
            opacity: Math.max(eye.anticipation, eye.strike, eye.scanning ? 0.85 : 0)
        }
    }

    // The shutters stay inside the hexagon, even when the eye closes.
    Item {
        visible: (eye.anticipation > 0.05 || eye.seal > 0.02) && eye.burst < 0.95
        opacity: (1 - eye.burst) * Math.min(1, Math.max(eye.anticipation * 1.1, eye.seal * 1.6))
        readonly property real drop: 4.5 * eye.anticipation + 10.5 * eye.seal

        SwitchboardPath {
            y: -21 + parent.drop
            path: "M-48 -9H46L34 4H-36Z"
            stroke: eye.ink
            thickness: 1.5
            fill: "#1b0b15"
        }
        SwitchboardPath {
            y: 21 - parent.drop
            path: "M-48 9H46L34 -4H-36Z"
            stroke: eye.ink
            thickness: 1.5
            fill: "#1b0b15"
        }
        SwitchboardPath {
            visible: eye.seal > 0.2
            path: "M-36 " + (-17 + parent.drop).toFixed(1) + "H34M-36 "
                + (17 - parent.drop).toFixed(1) + "H34"
            stroke: Theme.danger
            thickness: 1.5
            opacity: eye.seal
        }
    }

    // The four vanes separate when the relay breaks.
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

            x: side * (eye.anticipation * 7 - eye.strike * 5 - eye.seal * 9
                + eye.burst * (eye.shattered ? 108 : 68))
            y: half * (eye.anticipation * 4 - eye.strike * 3 - eye.seal * 6 + eye.strain * 5
                + eye.burst * (index % 2 ? 27 : 57))
            rotation: side * half * (-eye.anticipation * 6 + eye.strike * 4 - eye.seal * 7 + eye.burst * 26)

            SwitchboardPath {
                path: vane.modelData
                stroke: eye.strike > 0.15 ? eye.hotInk : eye.ink
                thickness: eye.seal > 0.3 ? 2 : 1.5
                fill: vane.index === 0 || vane.index === 3 ? eye.ink : "#67202c"
            }
        }
    }

    SwitchboardPath {
        path: "M-111 5H-125M90 -10H113M115 -10H122M34 30L80 4M-56 -17L-36 -30"
        stroke: eye.ink
        thickness: 3
        opacity: 1 - eye.burst
    }

    Repeater {
        model: eye.frame.tier
        Rectangle {
            required property int index
            x: 76 + index * 8
            y: -29
            width: 4
            height: 12
            rotation: -34
            color: eye.ink
            opacity: 1 - eye.burst
        }
    }

    SwitchboardPath {
        visible: eye.strain > 0.08 && eye.burst < 0.92
        path: "M-58 -24L-32 -8L-44 14M28 -28L12 -6L38 12M-16 26L4 10L26 24"
        stroke: "#d8c8ff"
        thickness: 1.8
        opacity: eye.strain * (1 - eye.burst)
    }

    Repeater {
        model: eye.strain > 0 ? (eye.shattered ? 32 : 16) : 0
        Rectangle {
            required property int index
            readonly property real angle: index * 2.4
            readonly property real distance: eye.burst * (78 + (index % 7) * 13)

            width: 3 + (index % 5)
            height: index % 3 ? 5 : 11
            x: Math.cos(angle) * (38 + distance)
            y: Math.sin(angle) * (19 + distance * 0.7) + 32 * eye.burst * eye.burst
            rotation: eye.burst * 150 + 19 * index
            color: index % 3 ? eye.ink : "#e4d7ff"
            opacity: eye.strain
        }
    }
}
