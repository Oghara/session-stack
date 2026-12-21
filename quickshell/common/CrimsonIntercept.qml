pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck
import "Timeline.js" as Timeline

// The box above the sockets, used for decoys and the rare incidents. A decoy's
// six-bit signature shows up again when ICE recognises it in the next ambush.
Item {
    id: channel

    required property var frame
    required property var layout

    readonly property bool portrait: !!layout.portrait
    readonly property bool returning: frame.tier === 2
    readonly property bool authorRight: frame.cover === Deck.GHOST
    readonly property real reach: portrait ? 289 : 480 + layout.spread
    readonly property real phase: frame.cover >= 0
        ? Timeline.span(frame.t, Timeline.traceStarted, Timeline.firstProxyLost)
        : frame.phase
    readonly property bool copy: frame.incident === "counterfeit"
    readonly property bool echo: frame.incident === "echo"
    readonly property bool courier: frame.incident === "courier"
    readonly property real side: (authorRight || copy || echo) ? 1 : -1

    readonly property color ink: {
        if (frame.cover >= 0)
            return returning ? Theme.host : Theme.daemonColors[frame.cover];
        if (copy && phase < 0.5)
            return Theme.danger;
        return courier ? Theme.violet : Theme.ink;
    }

    x: 800
    y: portrait ? 191 : 158
    opacity: Timeline.span(phase, 0, 0.1) * (1 - Timeline.span(phase, 0.88, 1))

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
                readonly property real progress: (channel.phase * 1.8 + index / 6) % 1
                readonly property real travel: channel.returning ? progress : 1 - progress
                x: 144 + travel * (channel.reach - 293)
                y: -21
                width: 7
                height: 6
                color: channel.ink
                opacity: Math.sin(progress * Math.PI)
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
                daemonIndex: Deck.GHOST
                width: 46
                ink: channel.ink
                opacity: 1 - Timeline.span(channel.phase, 0.47, 0.62)
                transform: Scale {
                    origin.y: 23
                    yScale: 1 - Timeline.span(channel.phase, 0.47, 0.62)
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
            text: {
                if (channel.frame.cover >= 0) {
                    const tag = channel.returning ? "MATCH" : "DECOY";
                    return tag + "   //   " + String(channel.frame.signature).padStart(2, "0");
                }
                if (channel.copy)
                    return channel.phase < 0.5 ? "GHOST   /   02" : "COPY PURGED";
                if (channel.echo && channel.frame.history.length >= 3)
                    return channel.frame.history[2].id + "   /   ECHO";
                return channel.phase < 0.5 ? "B73   /   MISSING" : "B73   /   HOME";
            }
        }
    }
}
