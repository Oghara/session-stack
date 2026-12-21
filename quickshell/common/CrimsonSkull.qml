pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline

Item {
    id: skull

    required property var frame
    required property bool animate

    readonly property real age: animate ? frame.t - Timeline.relayBreached : 2
    readonly property real rise: Timeline.span(age, 0, 0.42)
    readonly property bool bite: animate && frame.finale === "bite"
    readonly property bool crew: animate && frame.finale === "crew"
    readonly property real chomp: bite ? beat(0.14, 0.55) : 0
    readonly property real jaw: chomp > 0
        ? chomp * 2.7
        : Math.max(beat(0.32, 0.68), beat(0.7, 1.02), beat(1.04, 1.6))

    visible: frame.encore && !frame.payoff
    x: 800
    y: 291 - 44 * rise - 7 * jaw + (bite ? 16 * (1 - Timeline.span(age, 0.45, 0.7)) : 0)
    opacity: rise
    scale: 0.55 + 0.55 * rise
    rotation: (frame.variant === 1 ? -1 : 1) * (jaw * 7 - 3)

    function beat(start, end) {
        return Math.sin(Math.PI * Timeline.span(age, start, end));
    }

    SwitchboardPath {
        path: "M-34 -24L-19 -37H19L34 -24V1L25 12H17V20H-17V12H-25L-34 1Z"
        fill: Theme.ink
        stroke: Theme.background
        thickness: 4
    }

    SwitchboardPath {
        path: (skull.jaw > 0.48
            ? "M-20 1L-14 -5L-7 1M9 1L15 -5L21 1"
            : "M-21 -10L-7 -7V-1L-12 4H-19ZM21 -10L7 -7V-1L12 4H19Z")
            + "M0 -4l5 10H-5Z"
        fill: Theme.background
        stroke: Theme.background
        thickness: 3
    }

    SwitchboardPath {
        path: "M-22 20v10l7 6H15l7-6V20H14v7H-14V20Z"
        y: 10 * skull.jaw
        fill: Theme.ink
        stroke: Theme.background
        thickness: 3
    }

    Repeater {
        model: 5
        Rectangle {
            required property int index
            x: -16 + 7 * index
            y: 16
            width: 5
            height: 7
            color: Theme.ink

            Rectangle {
                y: 8 + 10 * skull.jaw
                width: 5
                height: 6
                color: Theme.ink
            }
        }
    }

    // The skull bites the Militech logo to pieces.
    SwitchboardPath {
        visible: skull.bite && skull.age < 0.52
        x: -33
        y: 19
        path: "M0 0H66V50H52V20L36 50H30L14 20V50H0ZM21 9L33 29L45 9Z"
        fill: Theme.host
        stroke: Theme.background
        thickness: 2
        transform: Scale {
            origin.x: 33
            xScale: 1.15 - 0.45 * skull.rise
            yScale: 0.08 + skull.chomp * 0.58
        }
    }

    Repeater {
        model: skull.bite ? 12 : 0
        Rectangle {
            required property int index
            readonly property real travel: Timeline.span(skull.age, 0.47, 0.94)
            visible: skull.age >= 0.47
            x: (index % 2 ? -1 : 1) * (16 + travel * (42 + index * 4))
            y: 20 + travel * (index * 9 - 60) + travel * travel * 21
            width: 5
            height: 5
            rotation: travel * 185
            color: index % 3 ? Theme.host : Theme.paper
            opacity: 1 - travel
        }
    }

    Repeater {
        model: skull.crew ? 3 : 0
        CrimsonSprite {
            required property int index
            x: (index - 1) * 76 - 27
            y: 63 - 18 * Math.abs(Math.sin(skull.age * 9 - index * 0.65))
            width: 54
            daemonIndex: index
            ink: Theme.daemonColors[index]
            opacity: Timeline.span(skull.age, 0.18 + index * 0.13, 0.47 + index * 0.13)
        }
    }

    Repeater {
        model: 3
        DeckText {
            required property int index
            property bool toLeft: (index === 1) !== (skull.frame.variant === 1)
            opacity: skull.bite && index === 0
                ? 0
                : skull.beat([0.32, 0.7, 1.04][index], [0.68, 1.02, 1.60][index])
            x: toLeft ? -88 - 14 * opacity : 51 + 14 * opacity
            y: -38 - 18 * opacity
            rotation: toLeft ? -18 : 16
            font.family: Theme.marker
            font.pixelSize: 24
            color: Theme.ink
            text: skull.frame.variant === 2 && index === 2 ? "GG!" : "HA!"
        }
    }
}
