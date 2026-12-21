pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck
import "Timeline.js" as Timeline

// Header effects for the logo glitch and the endings where Ghost takes over.
Item {
    id: fx

    required property var frame
    required property bool animate

    readonly property real t: frame.t
    readonly property bool glitch: animate
        && (frame.incident === "glitch" || (frame.encore && frame.payoff === "spoof"))
    readonly property bool takeover: animate && frame.encore
        && (frame.finale === "header" || frame.payoff === "hijack")
    readonly property real takeoverOpacity: takeover
        ? Timeline.span(t, Timeline.takeoverIn[0], Timeline.takeoverIn[1])
            * (1 - Timeline.span(t, Timeline.takeoverOut[0], Timeline.takeoverOut[1]))
        : 0

    anchors.fill: parent
    visible: glitch || takeover

    Item {
        visible: fx.glitch
        x: 82
        y: 48

        Rectangle {
            width: 76
            height: 62
            color: Theme.terminal.base
            border.color: Theme.ink
        }

        CrimsonSprite {
            x: 7
            y: 0
            width: 62
            daemonIndex: Deck.WRAITH
            ink: Theme.daemonColors[Deck.WRAITH]
        }

        Repeater {
            model: 3
            Rectangle {
                required property int index
                x: 10 + index * 61 + 15 * Math.sin(28 * fx.frame.phase + index)
                y: 7 + index * 16
                width: 103
                height: index === 1 ? 4 : 2
                color: index === 1 ? "#140e15" : Theme.ink
            }
        }
    }

    Item {
        visible: fx.takeover
        x: fx.width / 2 + (fx.width < 1560 ? 57 : 0)
        y: 79
        opacity: fx.takeoverOpacity
        scale: (0.88 + 0.12 * opacity) * (fx.width < 1560 ? 0.77 : 1)

        SwitchboardPath {
            path: "M-205 -22H-193V-31H205V20H193V31H-205Z"
            fill: Theme.terminal.base
            stroke: Theme.ink
            thickness: 2
        }

        CrimsonSprite {
            x: -182
            y: -27 + 3 * Math.sin(fx.t * 12)
            width: 56
            daemonIndex: Deck.GHOST
            ink: Theme.daemonColors[Deck.GHOST]
        }

        DeckText {
            x: -98
            y: -26
            text: "GHOST OS"
            font.family: Theme.pixel
            font.pixelSize: 28
            color: Theme.ink
        }

        DeckText {
            x: -94
            y: 7
            text: fx.frame.payoff === "hijack" ? "TRACE REDIRECTED" : "AUTHORIZED GHOSTS ONLY"
            font.pixelSize: 16
            font.letterSpacing: 2
        }
    }
}
