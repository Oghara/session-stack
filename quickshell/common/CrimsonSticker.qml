pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck

Item {
    id: sticker

    required property int daemonIndex
    required property color ink
    required property bool lost

    readonly property string cut: [
        "M-65 -47L-16 -32L62 -55L52 -24L66 -29L47 10L63 9L-9 64L-18 37L-77 18L-50 13L-78 3L-51 -6Z",
        "M-55 0a55 55 0 1 0 110 0a55 55 0 1 0 -110 0Z",
        "M-61 -46L-20 -32L-1 -56L18 -32L64 -48L52 -7L71 18L39 26L0 56L-38 25L-69 17L-51 -7Z"
    ][daemonIndex]

    CrimsonFoil {
        path: sticker.cut
        start: -60
        end: 62
        visible: !sticker.lost
    }

    SwitchboardPath {
        path: sticker.cut
        transform: Scale {
            xScale: 0.928
            yScale: 0.928
        }
        fill: sticker.lost ? "#29141d" : ["#081329", "#161733", "#271326"][sticker.daemonIndex]
        stroke: sticker.lost ? Theme.danger : "transparent"
        thickness: 2
    }

    SwitchboardPath {
        visible: sticker.daemonIndex === Deck.GHOST
        rotation: -27
        y: -6
        path: "M-65 0a65 15 0 1 0 130 0a65 15 0 1 0 -130 0Z"
        stroke: sticker.ink
        thickness: 3
    }

    SwitchboardPath {
        path: [
            "M-69 -52L-36 -39L-58 -40ZM-77 30L-25 43L-60 39Z",
            "M46 -57L49 -46L58 -43L49 -40L46 -29L43 -40L34 -43L43 -46Z",
            "M-62 -54l-14 -14M-50 -54l-3 -17M-68 -41l-15 -4"
        ][sticker.daemonIndex]
        stroke: sticker.daemonIndex === Deck.LEECH ? sticker.ink : "transparent"
        fill: sticker.daemonIndex === Deck.LEECH ? "transparent" : sticker.ink
        thickness: 4
    }
}
