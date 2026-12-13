pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline

Item {
    id: clock
    required property date now
    required property real time
    anchors.fill: parent
    readonly property real open: Timeline.span(time,0,1.08)
    visible: open < 1
    Repeater {
        model: 2
        Item {
            id: shutter
            required property int index
            width: clock.width/2; height: clock.height
            x: index*width + (index ? 1 : -1)*(width+30)*clock.open; clip: true
            Rectangle { anchors.fill: parent; color: Theme.background }
            Item {
                x: shutter.width*(1-shutter.index); y: clock.height/2-3
                rotation: clock.open*65
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: 584+50*index; height: width; radius: width/2
                        anchors.centerIn: parent
                        color: "transparent"; border.color: Theme.edge; border.width: 1
                    }
                }
                Repeater {
                    model: 60
                    Item {
                        required property int index
                        rotation: index*6
                        Rectangle { x: -1; y: -320; width: 2; height: parent.index%5===0 ? 18 : 5; color: parent.index%5===0 ? Theme.host : Theme.edge }
                    }
                }
            }
            Rectangle { x: shutter.index ? 0 : shutter.width-2; width: 2; height: shutter.height; color: Theme.host; opacity: Timeline.span(clock.time,0,.1) }
        }
    }
    Item {
        width: 1600; height: 900; anchors.centerIn: parent; opacity: 1-Timeline.span(clock.time,.03,.43)
        SwitchboardPath {
            x: 771; y: 217
            path: "M0 0H58V43H46V17L32 43H27L12 17V43H0ZM19 8L29 26L39 8Z"
            fill: Theme.host; stroke: "transparent"
        }
        Text { renderType: Text.CurveRendering; anchors.horizontalCenter: parent.horizontalCenter; y: 281; text: "MILITECH  /  OS 10"; color: Theme.host; font.family: Theme.display; font.pixelSize: 20; font.letterSpacing: 3 }
        Text { renderType: Text.CurveRendering; anchors.horizontalCenter: parent.horizontalCenter; y: 532; text: Qt.formatDate(clock.now,"dddd d MMMM").toUpperCase(); color: Theme.muted; font.family: Theme.mono; font.pixelSize: 21; font.letterSpacing: 4 }
        Text { renderType: Text.CurveRendering; anchors.horizontalCenter: parent.horizontalCenter; y: 630; text: "[ PRESS A KEY TO JACK IN ]"; color: Theme.ink; font.family: Theme.mono; font.pixelSize: 20; font.letterSpacing: 2 }
    }
    Text {
        renderType: Text.CurveRendering
        font.family: Theme.display; font.pixelSize: 165; font.letterSpacing: 5; color: Theme.paper
        text: Qt.formatTime(clock.now,"HH:mm")
        scale: 1-.74545*clock.open
        x: clock.width/2+(clock.width/2-137)*clock.open-width/2
        y: (clock.height/2-14)*(1-clock.open)+74*clock.open-98*Math.sin(Math.PI*clock.open)-height/2
    }
}
