pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline

// The sentry rests in the top bracket. Its four vanes separate on impact,
// exposing the same aperture that scanned the deck while it was idle.
Item {
    id: eye
    required property var frame
    required property bool animate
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
    readonly property color ink: scanning ? Theme.warning : Theme.host
    readonly property real jitter: animate && strain > 0 ? Math.sin(t * 70) * 4 * strain : 0
    readonly property real blink: frame.denied && animate ? 1 - .86 * Math.sin(Math.PI * Math.min(1, (clock + 1.9) % 4.8 / .23)) : 1
    property real aimX: scanning ? 2 * frame.phase - 1 : frame.target < 0 ? lookX : frame.target === 1 ? 1 : -1
    property real aimY: scanning ? 0 : frame.target < 0 ? lookY : frame.target === 2 ? 1 : -.46
    Behavior on aimX { enabled: eye.animate; NumberAnimation { duration: 135; easing.type: Easing.OutCubic } }
    Behavior on aimY { enabled: eye.animate; NumberAnimation { duration: 135; easing.type: Easing.OutCubic } }

    x: jitter
    y: -127 + (84 - frame.trace * 12) * opening
    visible: opacity > .001
    opacity: Timeline.span(t, .7, 1.22) * (1 - burst) * (1 - retreat) * (.58 + .42 * opening)
    transform: Scale { xScale: .38 + .62 * eye.opening; yScale: .11 + .89 * eye.opening * eye.blink }
    SwitchboardPath {
        path: "M-92 0L-32 -36H30L92 0L27 36H-34Z"
        stroke:eye.ink; thickness:2; fill:"#120b13"
        opacity:1 - eye.burst
    }

    // Bevels differ in each quadrant. The offset cut at the right doubles as a sight.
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
            x: side * eye.burst * (eye.shattered ? 108 : 68)
            y: half * (eye.strain * 5 + eye.burst * (index % 2 ? 27 : 57))
            rotation: side * half * eye.burst * 26
            SwitchboardPath {
                path: vane.modelData
                stroke: eye.ink; thickness: 1.5
                fill: vane.index === 0 || vane.index === 3 ? eye.ink : "#67202c"
            }
        }
    }
    SwitchboardPath {
        path:"M-111 5H-125M90 -10H113M115 -10H122M34 30L80 4M-56 -17L-36 -30"
        stroke:eye.ink; thickness:3
    }
    Repeater {
        model:eye.frame.tier
        Rectangle {
            required property int index
            x:76 + index * 8; y:-29; width:4; height:12
            rotation:-34; color:eye.ink
        }
    }
    Item {
        x: eye.aimX * 28; y: eye.aimY * 6
        opacity: 1 - eye.burst
        SwitchboardPath {
            path:"M-31 0L-19 -21H14L31 0L16 21H-16Z"
            stroke:eye.ink; thickness:2.5; fill:"#471725"
        }
        SwitchboardPath {
            path:"M-22 0L-13 -16H11L21 0L12 16H-11Z"
            stroke:"transparent"; fill:eye.ink
        }
        SwitchboardPath {
            path:"M-8 0L0 -16L8 0L0 16Z"
            stroke:"transparent"; fill:Theme.background
        }
        Rectangle { x:-2; y:-8; width:4; height:16; color:Theme.paper }
        Rectangle { x:9; y:-9; width:5; height:5; color:Theme.paper }
    }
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
