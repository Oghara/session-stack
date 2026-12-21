pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as T

// The box above the sockets, used for decoys and the rare incidents. A decoy's
// six-bit signature shows up again when ICE recognises it in the next ambush.
Item {
    id: channel
    required property var frame
    required property var layout
    readonly property bool portrait: !!layout.portrait
    readonly property bool returning: frame.tier === 2
    readonly property bool authorRight: frame.cover === 1
    readonly property real reach: portrait ? 289 : 480 + layout.spread
    readonly property real phase: frame.cover >= 0
        ? T.span(frame.t, T.traceStarted, T.firstProxyLost)
        : frame.phase
    readonly property bool copy: frame.incident === "counterfeit"
    readonly property bool echo: frame.incident === "echo"
    readonly property bool courier: frame.incident === "courier"
    readonly property color ink: frame.cover >= 0 ? returning ? Theme.host : Theme.daemonColors[frame.cover]
        : copy && phase < .5 ? Theme.danger : courier ? Theme.violet : Theme.ink
    readonly property real side: (authorRight || copy || echo) ? 1 : -1
    x: 800
    y: portrait ? 191 : 158
    opacity: T.span(phase, 0, .1) * (1 - T.span(phase, .88, 1))
    Item {
        visible: channel.frame.cover >= 0
        readonly property real spanX: channel.reach - 118
        transform: Scale {
            xScale: channel.side
        }
        SwitchboardPath {
            path: "M" + parent.spanX + " 0h-13l-18 -18H144l-10 10h-18"
            stroke: channel.ink
            thickness: 1.6
            dashed: channel.returning
        }
        Repeater {
            model: 6
            Rectangle {
                required property int index
                readonly property real q: (channel.phase * 1.8 + index / 6) % 1
                readonly property real travel: channel.returning ? q : 1 - q
                x: 144 + travel * (channel.reach - 293)
                y: -21
                width: 7
                height: 6
                color: channel.ink
                opacity: Math.sin(q * Math.PI)
            }
        }
    }
    Rectangle {
        x: channel.side * channel.reach - width / 2
        y: -17
        width: 236
        height: 34
        color: Theme.terminal.base
        border.color: channel.ink
        Row {
            x: 9
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            visible: channel.frame.cover >= 0
            Repeater {
                model: 6
                Rectangle {
                    required property int index
                    width: 5
                    height: 16
                    color: (channel.frame.signature >> index) & 1 ? channel.ink : Theme.terminal.rule
                }
            }
        }
        Loader {
            active: channel.copy
            x: 8
            y: -6
            sourceComponent: CrimsonSprite {
                daemonIndex: 1
                width: 46
                ink: channel.ink
                opacity: 1 - T.span(channel.phase, .47, .62)
                transform: Scale {
                    origin.y: 23
                    yScale: 1 - T.span(channel.phase, .47, .62)
                }
            }
        }
        Rectangle {
            visible: channel.echo || channel.courier
            x: 26
            y: 12
            width: 10
            height: 10
            rotation: 45
            color: channel.ink
            transform: Translate {
                x: -18 * Math.sin(channel.phase * Math.PI * 2)
            }
        }
        DeckText {
            x: 61
            height: parent.height
            width: 170
            color: channel.ink
            font.pixelSize: 18
            text: channel.frame.cover >= 0 ? (channel.returning ? "MATCH" : "DECOY") + "   //   "
                    + String(channel.frame.signature).padStart(2, "0")
                : channel.copy ? channel.phase < .5 ? "GHOST   /   02" : "COPY PURGED"
                : channel.echo && channel.frame.history.length >= 3
                ? channel.frame.history[2].id + "   /   ECHO"
                : channel.phase < .5 ? "B73   /   MISSING" : "B73   /   HOME"
        }
    }
}
