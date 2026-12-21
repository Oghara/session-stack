pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck

// The handwritten note and the sticker on either side of the password panel.
Item {
    id: notes

    required property var frame
    required property var layout
    required property int pinned
    required property bool animate

    readonly property bool tall: !!layout.portrait
    readonly property bool hostile: frame.tracing || frame.alarm || frame.denied
    readonly property bool patched: frame.repairs > 0 || frame.recovering
    readonly property int speaker: pinned >= 0 ? pinned : (patched ? Deck.LEECH : Deck.WRAITH)
    readonly property real claim: frame.nodes.display.claim
    readonly property color ink: hostile ? Theme.danger : Theme.daemonColors[speaker]

    readonly property string line: {
        if (frame.sessionOpen)
            return "we're in.";
        if (frame.denied)
            return "still here.";
        if (hostile)
            return ["hey, hands off!", "eyes on me.", "brb. probably."][speaker];
        if (patched)
            return ["us again.", "miss me?", "good as new."][speaker];
        return ["act natural.", "don't blink.", "free snacks!"][speaker];
    }

    // In portrait they go beside the core instead.
    readonly property real gap: tall ? 242 : width / 2 - 451 * layout.accessScale - 94
    readonly property real mid: tall ? 175 : 94 + gap / 2
    readonly property real row: tall ? layout.boardY + 201 : layout.accessY + 68 * layout.accessScale

    anchors.fill: parent
    visible: opacity > 0
    opacity: hostile ? 1 : claim

    Item {
        x: notes.mid
        y: notes.row
        rotation: -8
        scale: Math.min(1.16, notes.gap / 238)

        Item {
            id: pen
            x: -103
            y: -59
            height: 128
            width: 213
            clip: write.running

            NumberAnimation {
                id: write
                target: pen
                property: "width"
                from: 0
                to: 213
                duration: 400
                easing.type: Easing.OutCubic
            }

            Connections {
                target: notes
                function onLineChanged() {
                    if (notes.animate && notes.visible)
                        write.restart();
                }
                function onAnimateChanged() {
                    if (!notes.animate)
                        write.complete();
                }
            }

            DeckText {
                objectName: "crewComment"
                x: 5
                y: 1
                width: 198
                height: 52
                horizontalAlignment: Text.AlignHCenter
                color: notes.ink
                text: notes.line
                font.family: Theme.marker
                font.pixelSize: 28
                fontSizeMode: Text.Fit
                minimumPixelSize: 18
            }

            SwitchboardPath {
                x: 14
                y: 54
                path: "M0 0Q82 -5 167 3L100 6M105 17Q113 45 183 39L167 28M183 39L164 53"
                stroke: notes.ink
                thickness: 3.4
            }
        }
    }

    Item {
        objectName: "deckHeart"
        x: notes.width - notes.mid
        y: notes.row
        rotation: notes.hostile ? 5 : 10
        scale: Math.min(1.32, notes.gap / 169)

        Item {
            visible: !notes.hostile

            CrimsonFoil {
                id: foil
                start: -44
                end: 42
                path: "M-44 -9Q-41 -58 -16 -37L-2 -25L19 -41Q45 -55 44 -16L41 9L5 49L-43 11Z"
            }

            SwitchboardPath {
                path: foil.path
                transform: Scale {
                    xScale: 0.91
                    yScale: 0.9
                }
                fill: Theme.terminal.base
                stroke: "transparent"
            }

            SwitchboardPath {
                path: "M-27 -12L-11 5M-26 5L-10 -12M10 -12L26 5M10 5L26 -12M-12 15Q0 24 11 15"
                stroke: Theme.daemonColors[Deck.LEECH]
                thickness: 5
            }

            SwitchboardPath {
                path: "M43 -13L47 0L56 4L47 7L43 20L40 7L31 4L40 0Z"
                fill: Theme.ink
                stroke: "transparent"
            }

            Item {
                visible: notes.patched
                x: -35
                y: 14
                rotation: -29

                Rectangle {
                    x: -18
                    y: -7
                    width: 36
                    height: 14
                    radius: 4
                    color: "#ffbf82"
                }

                SwitchboardPath {
                    path: "M-13 0h3M-5 0H5M10 0h3"
                    stroke: Theme.background
                    thickness: 3
                }
            }
        }

        SwitchboardPath {
            visible: notes.hostile
            path: "M-13 43L-53 8Q-71 -26 -45 -38Q-23 -48 -10 -27L-31 2L-10 -1L-30 20L-12 17Z M-1 48L19 12H3L25 -10H6L26 -38Q74 -48 60 -3ZM47 -49L59 -63M33 -51L35 -71M61 -37L80 -42"
            stroke: Theme.danger
            thickness: 4
        }
    }
}
