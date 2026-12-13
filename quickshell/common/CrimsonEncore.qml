pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonDeck.js" as Art

// Decorations never handle input or delay the session handoff.
Item {
    id: fx
    required property var frame
    required property bool animate
    anchors.fill: parent
    readonly property real t: frame.t
    readonly property bool glitch: animate && frame.incident==="glitch"
    readonly property bool takeover: animate && frame.encore && frame.finale==="header"
    readonly property bool farewell: animate && frame.encore && frame.finale==="farewell"
    visible: glitch || takeover || farewell

    Item {
        visible:fx.glitch
        x:75; y:53
        Rectangle { width:76; height:59; color:"#140e15" }
        SwitchboardPath {
            x:8; y:8; path:Art.buildSpritePath(0)
            fill:"#73d9ff"; stroke:"transparent"
        }
        Repeater {
            model:3
            Rectangle {
                required property int index
                x:10+index*61+15*Math.sin(28*fx.frame.phase+index)
                y:7+index*16; width:103; height:index===1?4:2
                color:index===1?"#140e15":"#73d9ff"
            }
        }
    }

    Item {
        visible:fx.takeover
        x:fx.width/2; y:79
        opacity:Art.span(fx.t,7.35,7.51)*(1-Art.span(fx.t,8.51,8.79))
        scale:.88+.12*opacity
        SwitchboardPath {
            path:"M-205 -19l12 -12H205V19l-12 12H-205Z"
            fill:"#08111d"; stroke:"#73d9ff"; thickness:2
        }
        SwitchboardPath {
            x:-182; y:-22+4*Math.sin(fx.t*12); path:Art.buildSpritePath(1)
            fill:"#73d9ff"; stroke:"transparent"
        }
        DeckText {
            x:-98; y:-26; text:"GHOST OS"; font.family:"Silkscreen"; font.pixelSize:28; color:"#73d9ff"
        }
        DeckText { x:-94; y:7; text:"AUTHORIZED GHOSTS ONLY"; font.pixelSize:16; font.letterSpacing:2 }
    }

    Item {
        visible:fx.farewell
        anchors.fill:parent
        readonly property real fold:Art.span(fx.t,8.43,8.69)
        readonly property real pinch:Art.span(fx.t,8.67,8.79)
        Item {
            x:fx.width*.5; y:fx.height*.5
            rotation:-9
            opacity:Art.span(fx.t,7.78,8.08)*(1-Art.span(fx.t,8.49,8.66))
            scale:.75+.25*opacity
            SwitchboardPath {
                path:"M-148 -44H161L140 41H-163Z"; stroke:"transparent"; fill:"#08111d"
            }
            DeckText {
                anchors.centerIn:parent; text:"SEE YA!"; color:"#73d9ff"
                font.family:"Permanent Marker"; font.pixelSize:65
            }
            SwitchboardPath { path:"M-128 36L124 28M34 40L140 30"; stroke:"#73d9ff"; thickness:5 }
        }
        Rectangle { width:parent.width; height:parent.height*.5*parent.fold; color:"#050508" }
        Rectangle { width:parent.width; height:parent.height*.5*parent.fold; anchors.bottom:parent.bottom; color:"#050508" }
        Rectangle {
            anchors.centerIn:parent; color:"#d0f7ff"; height:3
            width:parent.width*(1-parent.pinch); opacity:parent.fold*(1-parent.pinch)
        }
    }
}
