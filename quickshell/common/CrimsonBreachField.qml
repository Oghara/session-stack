pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline

// An underlay in stage coordinates. The deck stays on local power even when
// the host recovers all three sockets. Only a captured socket extends its ink.
Item {
    id: field
    required property var frame
    required property var layout
    required property real bleedX
    required property real bleedY
    anchors.fill: parent

    Rectangle {
        objectName: "localDeck"
        x: -field.bleedX; width: field.width + 2*field.bleedX
        y: field.layout.rail
        height: field.height-y + field.bleedY
        color: Theme.deckGround
        opacity: field.frame.state === 1 ? Timeline.span(field.frame.t,0,.4) : 1
    }

    // Static registration grid. Its geometry only changes with the viewport.
    SwitchboardPath {
        x: 70; y: 125
        stroke: Theme.host; opacity: .052
        path: {
            const w = field.width-140, h = field.layout.rail-125;
            let grid = "";
            for (let x=0; x<w; x+=46) grid += "M"+x+" 0v"+h;
            for (let y=0; y<h; y+=46) grid += "M0 "+y+"h"+w;
            return grid;
        }
    }
    // Local shadows only extend as far as the decal. The runner's cables
    // and the host grid stay visible around it.
    Repeater {
        model: 3
        Item {
            id: wedge
            required property int index
            objectName: "breachField" + index
            readonly property real claim: field.frame.workers[index].claim
            visible: claim > 0
            x: field.layout.margin+field.layout.cards[index]+137
            y: field.layout.boardY + field.layout.boardScale*(field.layout.rows[index>>1]+39)
            opacity: claim
            scale: field.layout.portrait ? 1.27 : 1
            transform: Scale { yScale: field.layout.boardScale }
            Rectangle {
                x: -141; y: -49; height: 99; width: 282*wedge.claim
                color: Theme.deckGround
            }
            Rectangle {
                x: -141; y: -49; height: 99; width: 3
                visible: wedge.claim < 1
                color: Theme.branches[wedge.index]
                transform: Translate { x: 282*wedge.claim }
            }
        }
    }
}
