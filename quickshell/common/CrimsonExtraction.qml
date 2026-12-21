pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline

// The badge over the core for the rarer endings. Positions only depend on scene
// time, so seeking works.
Item {
    id: effect

    required property var frame
    required property bool animate

    readonly property string kind: frame.payoff
    readonly property real age: frame.t - Timeline.relayBreached
    readonly property real phase: animate
        ? Timeline.span(age, 0, Timeline.sessionReady - Timeline.relayBreached)
        : 1
    readonly property int hero: ["spoof", "hijack", "swarm"].indexOf(kind)
    readonly property color ink: hero < 0 ? Theme.ink : Theme.daemonColors[hero]

    visible: frame.encore

    CrimsonSprite {
        visible: effect.hero >= 0
        daemonIndex: Math.max(0, effect.hero)
        ink: effect.ink
        width: 76
        x: -38
        y: -37 - 13 * Math.sin(Math.PI * effect.phase)
        scale: 0.65 + 0.35 * Timeline.span(effect.phase, 0, 0.35)
    }

    // The rescued daemons line up, repairs and all.
    Repeater {
        model: effect.kind === "rescue" ? 3 : 0
        CrimsonSprite {
            required property int index
            readonly property real join: Timeline.span(effect.phase, 0.04 * index, 0.6 + 0.08 * index)
            daemonIndex: index
            ink: Theme.daemonColors[index]
            width: 56
            repairs: effect.frame.repairs
            x: (index - 1) * (128 - 67 * join) - width / 2
            y: -27 - (index === 1 ? 18 : 0) - 25 * Math.sin(join * Math.PI)
            opacity: join
        }
    }

    // The bots settle into the same 16 by 6 grid as the portrait bot matrix.
    // Index 72 is B73, the straggler.
    Repeater {
        model: effect.kind === "swarm" ? 96 : 0
        Rectangle {
            required property int index
            readonly property bool isStraggler: index === 72
            readonly property real arrive: Timeline.span(
                effect.phase,
                isStraggler ? 0.61 : (index % 8) * 0.042,
                isStraggler ? 0.98 : 0.72 + (index % 8) * 0.025
            )
            readonly property real angle: index * 2.4 + arrive * 2

            x: (1 - arrive) * 175 * Math.cos(angle)
                + arrive * (((index % 16) - 7.5) * 9 + (index % 16 < 8 ? -41 : 41))
            y: (1 - arrive) * 91 * Math.sin(angle) + arrive * (Math.floor(index / 16) - 3) * 9
            color: isStraggler ? Theme.warning : Theme.daemonColors[Math.floor(index / 32)]
            width: isStraggler ? 7 : 5
            height: width
            opacity: Timeline.span(effect.phase, 0, 0.12)
        }
    }

    Repeater {
        model: effect.kind === "shatter" ? 2 : 0
        SwitchboardPath {
            id: fragment
            required property int index
            readonly property real split: Timeline.span(effect.phase, 0, 0.72)

            transform: Scale {
                xScale: fragment.index ? -1 : 1
            }
            x: (index ? -1 : 1) * (10 + 68 * split)
            y: -15 + 19 * split * split
            rotation: (index ? -1 : 1) * 43 * split
            path: "M0 -34L23 -33L54 0L23 33H0L11 14L-5 7L6 -6L-7 -16Z"
            stroke: Theme.host
            fill: "#460e23"
            thickness: 3
        }
    }

    SwitchboardPath {
        visible: effect.kind === "clean"
        path: "M-32 -19L0 -37L32 -19V19L0 37L-32 19ZM-16 0L-4 12L17 -11"
        stroke: effect.ink
        fill: Theme.terminal.base
        thickness: 4
        scale: 0.65 + 0.35 * Timeline.span(effect.phase, 0, 0.35)
    }

    SwitchboardPath {
        visible: effect.kind === "spoof"
        x: 17 + 65 * (1 - effect.phase)
        y: -32 - effect.phase * 21
        rotation: 28 * effect.phase
        scale: 0.6
        path: "M0 0H66V50H52V20L36 50H30L14 20V50H0ZM21 9L33 29L45 9Z"
        fill: Theme.host
        stroke: Theme.background
        thickness: 3
    }

    Repeater {
        model: effect.animate && effect.phase < 1 && effect.kind !== "swarm"
            ? (effect.kind === "shatter" ? 20 : 6)
            : 0
        Rectangle {
            required property int index
            readonly property real wave: Timeline.span(effect.age, (index % 6) * 0.07, 1.32)
            readonly property real angle: index * 2.4
            readonly property real reach: 38 + 125 * wave

            x: Math.cos(angle) * reach
            y: Math.sin(angle) * reach * 0.64
            rotation: angle * 57.3 + wave * 80
            color: effect.kind === "shatter" ? Theme.danger : effect.ink
            opacity: Math.sin(wave * Math.PI)
            width: 12
            height: 4
        }
    }

    DeckText {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 39
        height: 30
        font.pixelSize: 20
        font.family: Theme.pixel
        color: effect.ink
        opacity: Timeline.span(effect.phase, 0.14, 0.52)
        text: ({
            clean: "CLEAN EXIT",
            rescue: "CREW SAFE",
            shatter: "ICE BROKEN",
            spoof: "ID CLONED",
            hijack: "GHOST OS",
            swarm: "RELAY DOWN"
        })[effect.kind] || ""

        Rectangle {
            z: -1
            color: Theme.terminal.base
            border.color: effect.ink
            anchors.fill: parent
            anchors.leftMargin: -10
            anchors.rightMargin: -10
        }
    }
}
