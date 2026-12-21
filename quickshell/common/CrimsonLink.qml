pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme

// A cable with a packet running along it.
Item {
    id: link

    required property string route
    required property color ink
    required property bool animate

    property bool hot: false
    property bool stream: false
    property bool reverse: false
    property bool hostile: false
    property bool dashed: false
    property real strength: 1
    property int period: 1650

    SwitchboardPath {
        path: link.route
        thickness: link.hot ? 8 : 3
        stroke: link.hot ? link.ink : Theme.edge
        opacity: link.hot ? 0.23 : 0.85
    }

    SwitchboardPath {
        path: link.route
        thickness: link.hot ? 2.8 : 1.65
        stroke: link.ink
        opacity: link.strength
        dashed: link.dashed
    }

    PathInterpolator {
        id: packet
        property real phase: 0

        path: Path {
            PathSvg {
                path: link.route
            }
        }
        progress: link.reverse ? 1 - phase : phase

        NumberAnimation on phase {
            from: 0
            to: 1
            running: link.visible && link.animate && link.strength > 0.1
            duration: link.hot ? link.period * 0.64 : link.period
            loops: Animation.Infinite
        }
    }

    Repeater {
        model: link.stream && link.animate && link.strength > 0.1 ? 9 : 0
        Rectangle {
            id: bit
            required property int index

            PathInterpolator {
                id: relay
                path: packet.path
                progress: (packet.progress * 2 + bit.index / 9) % 1
            }

            x: relay.x - width / 2
            y: relay.y - height / 2 + ((index % 3) - 1) * 6
            width: index % 3 ? 5 : 8
            height: 4
            rotation: relay.angle
            color: index % 4 ? link.ink : "#f2fbff"
            opacity: link.strength * Math.min(1, relay.progress * 10, (1 - relay.progress) * 10)
        }
    }

    Rectangle {
        visible: link.animate && link.strength > 0.1
        x: packet.x - width / 2
        y: packet.y - height / 2
        rotation: packet.angle
        width: link.hot ? 18 : 10
        height: link.hot ? 5 : 3
        color: link.hostile ? Theme.danger : Theme.terminal.text
        opacity: Math.min(1, packet.progress * 9, (1 - packet.progress) * 9)
    }
}
