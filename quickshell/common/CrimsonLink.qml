import QtQuick

// Static vector rail, with a small packet moving independently of the model.
Item {
    id: link
    required property string route
    required property color ink
    required property bool animate
    property bool hot: false
    property bool reverse: false
    property bool dashed: false
    property real strength: 1
    property int period: 1650
    SwitchboardPath {
        path: link.route; thickness: link.hot ? 8 : 3
        stroke: link.hot ? link.ink : "#52303c"
        opacity: link.hot ? .23 : .85
    }
    SwitchboardPath {
        path: link.route; thickness: link.hot ? 2.8 : 1.65
        stroke: link.ink; opacity: link.strength; dashed: link.dashed
    }
    PathInterpolator {
        id: packet
        path: Path { PathSvg { path: link.route } }
        property real phase: 0
        progress: link.reverse ? 1-phase : phase
        NumberAnimation on phase {
            from: 0; to: 1
            running: link.visible && link.animate && link.strength > .1
            duration: link.hot ? link.period*.64 : link.period
            loops: Animation.Infinite
        }
    }
    Rectangle {
        visible: link.animate && link.strength>.1
        x: packet.x-width/2; y: packet.y-height/2
        rotation: packet.angle
        width: link.hot ? 18 : 10; height: link.hot ? 5 : 3
        color: link.reverse ? "#ff7864" : "#e1f4ff"
        opacity: Math.min(1,packet.progress*9,(1-packet.progress)*9)
    }
}
