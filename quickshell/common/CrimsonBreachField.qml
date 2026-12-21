pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline

// Backdrop for the deck and the captured cards.
Item {
    id: field

    required property var frame
    required property var layout
    required property real bleedX
    required property real bleedY

    anchors.fill: parent

    Rectangle {
        objectName: "localDeck"
        x: -field.bleedX
        width: field.width + 2 * field.bleedX
        y: field.layout.rail
        height: field.height - y + field.bleedY
        color: Theme.deckGround
        opacity: field.frame.booting ? Timeline.span(field.frame.t, 0, 0.4) : 1
    }

    // Faint background grid.
    SwitchboardPath {
        x: 70
        y: 125
        stroke: Theme.host
        opacity: 0.052
        path: {
            const width = field.width - 140;
            const height = field.layout.rail - 125;
            let grid = "";
            for (let x = 0; x < width; x += 46)
                grid += "M" + x + " 0v" + height;
            for (let y = 0; y < height; y += 46)
                grid += "M0 " + y + "h" + width;
            return grid;
        }
    }

    // Dark backing that slides in behind a card as its socket is captured.
    Repeater {
        model: 3
        Item {
            id: wedge
            required property int index
            objectName: "breachField" + index

            readonly property real claim: field.frame.daemons[index].claim

            visible: claim > 0
            x: field.layout.margin + field.layout.cards[index] + 137
            y: field.layout.boardY + field.layout.boardScale * (field.layout.rows[Math.floor(index / 2)] + 39)
            opacity: claim
            scale: field.layout.portrait ? 1.27 : 1

            transform: Scale {
                yScale: field.layout.boardScale
            }

            Rectangle {
                x: -141
                y: -49
                height: 99
                width: 282 * wedge.claim
                color: Theme.deckGround
            }

            Rectangle {
                x: -141
                y: -49
                height: 99
                width: 3
                visible: wedge.claim < 1
                color: Theme.daemonColors[wedge.index]
                transform: Translate {
                    x: 282 * wedge.claim
                }
            }
        }
    }
}
