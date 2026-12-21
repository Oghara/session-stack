pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck

// The effect each daemon plays on its socket. Index 3 is ICEbreaker.
Item {
    id: fx

    required property int daemonIndex
    required property var frame
    required property bool animate

    property int direction: daemonIndex === Deck.GHOST ? -1 : 1

    readonly property color ink: daemonIndex < Deck.BREAKER ? Theme.daemonColors[daemonIndex] : Theme.ink
    readonly property bool casting: {
        if (daemonIndex === Deck.BREAKER)
            return frame.route.patch > 0.2;
        if (frame.assist === daemonIndex)
            return true;
        if (daemonIndex === Deck.WRAITH)
            return frame.incident === "glitch";
        if (daemonIndex === Deck.GHOST)
            return frame.probe === Deck.GHOST || (frame.jamming && frame.jammer === Deck.GHOST);
        return frame.incident === "swarm" || (frame.breaching && frame.iceIntegrity > 0);
    }

    // Based on scene time instead of a timer, so it survives seeking.
    readonly property real phase: ((frame.t + frame.clock) / 0.62) % 1

    visible: animate && casting && !frame.sessionOpen
        && (daemonIndex === Deck.BREAKER || !frame.daemons[daemonIndex].dead)

    transform: Scale {
        xScale: fx.direction
    }

    // Sparks across the ICEbreaker socket while its bridge is up.
    SwitchboardPath {
        visible: fx.daemonIndex === Deck.BREAKER
        path: fx.phase < 0.5
            ? "M-34 -2L-15 -8L-19 2L8 -4L4 5L27 0L42 2"
            : "M-34 -2L-20 1L-14 8L0 -5L18 3L24 -4L42 2"
        stroke: "#d8f6ff"
        thickness: 2
        opacity: fx.frame.route.patch * (0.65 + 0.35 * Math.sin(fx.phase * 6.28))
    }

    // Wraith splits the connection into two intermittent copies.
    Repeater {
        model: fx.visible && fx.daemonIndex === Deck.WRAITH ? 2 : 0
        Item {
            required property int index
            readonly property real offset: (fx.phase + index / 2) % 1
            x: offset * 31
            y: (index ? -1 : 1) * (10 + 7 * offset)
            opacity: Math.sin(Math.PI * offset)

            SwitchboardPath {
                path: "M-22 0H-6M-6 -6H6V6H-6ZM6 0H18"
                stroke: fx.ink
                thickness: 2
                fill: Theme.terminal.base
            }
            Rectangle {
                x: -2
                y: -2
                width: 4
                height: 4
                color: Theme.terminal.text
            }
        }
    }

    // Ghost catches an incoming trace in a pair of hexagonal fields.
    Repeater {
        model: fx.visible && fx.daemonIndex === Deck.GHOST ? 2 : 0
        SwitchboardPath {
            required property int index
            readonly property real wave: (fx.phase + index / 2) % 1
            path: "M-23 0L-12 -19H12L23 0L12 19H-12Z"
            stroke: fx.ink
            thickness: 2
            fill: Qt.alpha(fx.ink, 0.09)
            scale: 0.91 + 0.47 * wave
            opacity: 1 - wave
        }
    }

    SwitchboardPath {
        visible: fx.daemonIndex === Deck.GHOST
        path: "M18 -17L29 0L18 17M25 -18L37 0L25 18"
        stroke: Theme.terminal.text
        thickness: 2
    }

    // Leech releases bots in staggered waves.
    Repeater {
        model: fx.visible && fx.daemonIndex === Deck.LEECH ? 12 : 0
        Rectangle {
            required property int index
            readonly property real progress: (fx.phase + index / 12) % 1
            width: index % 3 ? 5 : 8
            height: 4
            x: -44 + progress * 84
            y: (index % 2 ? 1 : -1) * (6 + (index % 5) * 3)
            opacity: Math.sin(Math.PI * progress)
            color: index % 3 ? fx.ink : "#f7eaff"
        }
    }
}
