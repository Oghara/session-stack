pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Deck
import "Timeline.js" as Timeline

Item {
    id: root

    required property var frame
    required property int daemonIndex
    required property int watched
    required property bool animate
    required property bool pointerActive
    required property real pointerX
    required property real pointerY

    property bool cinematic: animate

    readonly property bool hovered: hitArea.containsMouse && reveal > 0
    readonly property var daemon: frame.daemons[daemonIndex]
    readonly property var relayState: frame.links[daemonIndex]
    readonly property var taskInfo: frame.tasks[daemonIndex]
    readonly property var tone: Theme.terminal
    readonly property bool active: watched === daemonIndex
    readonly property bool targeted: frame.target === daemonIndex
    readonly property bool casting: frame.assist === daemonIndex
    readonly property bool lost: daemon.dead
    readonly property bool retired: frame.sessionOpen
    readonly property color accent: relayState.color
    readonly property real flash: cinematic ? relayState.flash : 0
    readonly property real destruction: daemon.destruction
    readonly property real damageLevel: lost ? 1 : (daemon.attacked ? 1 - daemon.health : 0)
    readonly property real rebuildLevel: daemon.replacement ? daemon.rebuild : 1
    readonly property real cardHit: Timeline.pulse(daemon.lossAge, 0.05, 0.48)
    readonly property real recoilX: cardHit * (daemonIndex === Deck.GHOST ? 8 : -8)
    readonly property real recoilY: cardHit * (daemonIndex === Deck.LEECH ? 4 : -3)
    readonly property int markCount: lost ? 0 : Math.min(3, frame.repairs + (daemon.replacement ? 1 : 0))

    readonly property real reveal: {
        if (frame.booting) {
            const start = daemon.start;
            return Timeline.span(frame.t, start, start + 0.33);
        }
        return cinematic ? daemon.reveal : 1;
    }
    readonly property real tremor: cinematic
        ? Math.sin(frame.t * 99) * destruction * (1 - destruction) * 43
        : 0
    readonly property real slideX: reveal >= 1
        ? 0
        : (daemonIndex === Deck.GHOST ? 1 : -1) * 19 * (1 - reveal)
    readonly property real entranceScale: reveal >= 1 ? 1 : 0.86 + 0.14 * reveal
    readonly property real cardOpacity: reveal * daemon.opacity * (1 - destruction * 0.10)
    readonly property real glitchOpacity: cinematic && lost
        ? 0.75 * Math.sin(destruction * Math.PI)
        : 0

    readonly property color bodyColor: Theme.tint(tone.base, relayState.color, active ? 0.12 : 0.018)
    readonly property color rimColor: {
        if (cardHit > 0.15)
            return Theme.paper;
        if (targeted)
            return Theme.danger;
        if (active || casting || flash > 0.35)
            return accent;
        return Theme.tint(tone.base, relayState.color, lost ? 0.62 : 0.46);
    }

    readonly property string outline: "M16 7H310V113H16Z"
    readonly property string fracturePath: {
        if (daemonIndex === Deck.WRAITH)
            return "M6 26L42 42L24 58L68 62L98 48M18 76L54 74L79 92L101 86M42 42L51 20M68 62L61 108";
        if (daemonIndex === Deck.GHOST)
            return "M53 62L14 34M53 62L88 26M53 62L98 66M53 62L84 102M53 62L22 96M53 62L10 68M35 49L46 39L66 44L74 62L63 80L41 78Z";
        return "M8 44L30 56L22 72L47 78L62 66L89 80L102 68M47 78L42 98L58 114M62 66L74 44L68 24M30 56L37 32L25 18";
    }

    readonly property int liveBots: relayState.bots.live

    readonly property bool spriteAlert: {
        if (lost || retired)
            return false;
        if (frame.probe === daemonIndex || daemon.attacked)
            return true;
        if (daemonIndex === Deck.GHOST)
            return frame.tracing || frame.jamming || frame.scrubbing;
        return daemonIndex === Deck.LEECH && frame.breaching && frame.iceIntegrity > 0;
    }

    readonly property real daemonLoad: {
        if (lost || retired || frame.encore)
            return 0;
        if (daemonIndex === Deck.LEECH && frame.incident === "swarm")
            return 0.7;
        const cpuLoad = Math.max(0, Math.min(1, (100 - frame.free) / 60));
        const breachLoad = daemonIndex === Deck.LEECH && frame.breaching && frame.iceIntegrity > 0
            ? 0.65 + 0.35 * (1 - frame.iceIntegrity)
            : 0;
        const combatLoad = daemon.attacked
            ? 0.48 + 0.52 * (1 - daemon.health)
            : 0;
        const spoolLoad = daemon.loading ? 0.45 : 0;
        const attentionLoad = hovered ? 0.32 : (active ? 0.16 : 0);
        return Math.min(1, Math.max(cpuLoad, breachLoad, combatLoad, spoolLoad, attentionLoad));
    }

    readonly property real cardScale: Math.min(width / 310, height / 120)

    signal picked(int daemonIndex)

    implicitWidth: 282
    implicitHeight: 110
    width: 282
    height: 110

    Accessible.role: Accessible.Button
    Accessible.name: "Follow " + Deck.daemonNames[daemonIndex]
    Accessible.checked: active

    Item {
        id: cardFrame
        x: root.tremor + root.slideX + root.recoilX
        y: root.recoilY
        width: parent.width
        height: parent.height
        visible: root.reveal > 0 && root.cardOpacity > 0.001

        property real emphasis: root.active || root.targeted || root.casting || notice.visible
            || root.frame.target < 0
            ? 1
            : 0.73

        Behavior on emphasis {
            enabled: root.animate
            NumberAnimation {
                duration: 180
            }
        }

        opacity: root.cardOpacity * emphasis
        scale: root.entranceScale * (1 + 0.022 * root.cardHit)
        transformOrigin: Item.Center

        // 310x120 design-space card scaled to fit 282x110.
        Item {
            id: designCard
            x: (parent.width - 310 * root.cardScale) * 0.5
            y: (parent.height - 120 * root.cardScale) * 0.5
            width: 310
            height: 120
            scale: root.cardScale
            transformOrigin: Item.TopLeft

            SwitchboardPath {
                path: root.outline
                fill: root.bodyColor
                stroke: "transparent"
            }

            SwitchboardPath {
                path: "M76 7H310V113H80"
                stroke: root.rimColor
                thickness: root.active || root.cardHit > 0.15 ? 3 : 1.6
                Behavior on stroke {
                    enabled: root.animate
                    ColorAnimation {
                        duration: 145
                    }
                }
            }

            SwitchboardPath {
                path: "M119 7H162M289 7H310V26"
                stroke: root.accent
                thickness: 4
            }

            Item {
                x: 45
                y: root.active ? 55 : 60
                rotation: [-7, 5, -4][root.daemonIndex]
                scale: root.casting || root.targeted ? 1.08 : 1

                Behavior on y {
                    enabled: root.animate
                    NumberAnimation {
                        duration: 240
                        easing.type: Easing.OutBack
                    }
                }
                Behavior on scale {
                    enabled: root.animate
                    NumberAnimation {
                        duration: 190
                        easing.type: Easing.OutCubic
                    }
                }

                CrimsonSticker {
                    daemonIndex: root.daemonIndex
                    ink: root.accent
                    lost: root.lost
                }

                CrimsonSprite {
                    objectName: "daemonSprite"
                    x: -50
                    y: -50
                    width: 100
                    daemonIndex: root.daemonIndex
                    ink: root.accent
                    animate: root.animate
                    dead: root.lost
                    retired: root.retired
                    repairs: root.frame.repairs
                    active: root.active || root.casting
                    alert: root.spriteAlert
                    load: root.daemonLoad
                    damage: root.damageLevel
                    hit: root.cardHit
                    rebuild: root.rebuildLevel
                    targeted: root.targeted
                    casting: root.casting
                    replaced: root.daemon.replacement
                    challenge: root.cinematic && root.frame.incident === "counterfeit" ? root.frame.phase : -1
                    opacity: root.lost ? 0.56 : (root.retired ? 0.78 : 1)
                    scale: root.active ? 1.04 : 1

                    Behavior on scale {
                        enabled: root.animate
                        NumberAnimation {
                            duration: 190
                            easing.type: Easing.OutCubic
                        }
                    }

                    vanish: root.cinematic && root.daemonIndex === Deck.WRAITH && root.frame.incident === "glitch"
                    fatigue: root.cinematic && root.daemonIndex === Deck.LEECH && root.frame.encore
                        && root.frame.finale !== "crew"
                        ? Timeline.span(root.frame.t, Timeline.relayBreached + 0.09,
                            Timeline.relayBreached + 0.93)
                        : 0
                    jump: root.cinematic && root.frame.encore && root.frame.finale === "crew"
                        ? Math.abs(Math.sin((root.frame.t - Timeline.relayBreached) * 8
                            - root.daemonIndex * 0.65))
                            * Timeline.span(root.frame.t, Timeline.relayBreached,
                                Timeline.relayBreached + 0.23)
                        : 0
                    pointerActive: root.pointerActive
                    pointerX: root.pointerX + 102 * root.cardScale
                    pointerY: root.pointerY - 4 * root.cardScale
                }

                Item {
                    visible: root.rebuildLevel < 0.99 && !root.lost
                    x: -47
                    y: -44 + 88 * (1 - root.rebuildLevel)
                    width: 94
                    height: 14
                    opacity: Math.sin(Math.PI * root.rebuildLevel)

                    Rectangle {
                        width: parent.width
                        height: 2
                        color: Theme.paper
                    }
                    Rectangle {
                        y: 2
                        width: parent.width
                        height: 12
                        gradient: Gradient {
                            GradientStop {
                                position: 0
                                color: Qt.alpha(root.accent, 0.28)
                            }
                            GradientStop {
                                position: 1
                                color: "transparent"
                            }
                        }
                    }
                }

                SwitchboardPath {
                    visible: root.lost
                    x: -53
                    y: -62
                    path: root.fracturePath
                    stroke: root.daemonIndex === Deck.LEECH ? "#ffd0c2" : "#b7eaff"
                    thickness: 1.5
                    opacity: root.lost ? 0.94 * Timeline.span(root.relayState.since, 0, 0.26) : 0
                }

                Repeater {
                    model: root.markCount
                    SwitchboardPath {
                        required property int index
                        x: -55 + index * 6
                        y: -28 + index * 7
                        path: "M-4 4L5 -5M-1 10L8 1"
                        stroke: "#ffc180"
                        thickness: 3.5
                    }
                }
            }

            // Hide the name while the PID notice is showing.
            DeckText {
                visible: !notice.visible && !root.lost
                x: 124
                y: 7
                height: 54
                font.family: Theme.marker
                font.pixelSize: 38
                rotation: root.daemonIndex === Deck.GHOST ? 1 : -2
                text: Deck.daemonNames[root.daemonIndex]
                style: Text.Raised
                styleColor: root.accent
                color: root.active ? "#ffffff" : "#dfdeff"
            }

            DeckText {
                visible: !notice.visible && root.lost
                x: 116
                y: 17
                width: 188
                height: 38
                rotation: -4
                color: Theme.background
                text: "QUARANTINED"
                horizontalAlignment: Text.AlignHCenter
                font.family: Theme.display
                font.pixelSize: 21
                font.letterSpacing: 1
                Rectangle {
                    z: -1
                    anchors.fill: parent
                    color: Theme.danger
                }
            }

            // Each card has its own PID notice because several daemons can reload at once.
            Item {
                id: notice
                objectName: "daemonNotice" + root.daemonIndex
                x: 105
                y: 20
                width: 205
                height: 30

                readonly property real since: root.relayState.since
                visible: root.frame.fighting && !root.frame.sessionOpen
                    && (root.lost || root.daemon.replacement)
                    && since >= 0 && since < 0.78
                opacity: 0.75 + 0.25 * (1 - Timeline.span(since, 0.49, 0.78))

                SwitchboardPath {
                    path: "M0 0H197V8H205V30H0Z"
                    fill: root.accent
                    stroke: "transparent"
                }
                DeckText {
                    anchors.centerIn: parent
                    color: root.tone.base
                    text: root.lost ? "PID " + root.daemon.pid + " LOST" : "NEW PID " + root.daemon.pid
                    font.pixelSize: 19
                    font.letterSpacing: 1.1
                }
            }

            DeckText {
                x: 125
                y: 59
                height: 24
                width: 181
                font.pixelSize: 19
                color: root.lost ? "#ffd2c9" : root.tone.text
                text: root.taskInfo.detail
            }

            Repeater {
                model: !root.lost && !root.retired ? 8 : 0
                SwitchboardPath {
                    required property int index
                    x: 125 + 14 * index
                    y: 92
                    path: "M0 0H11V8H0Z"
                    stroke: "transparent"
                    fill: index < root.relayState.connected ? root.accent : root.tone.rule
                }
            }

            DeckText {
                visible: !root.lost && !root.retired
                x: 241
                width: 59
                y: 84
                height: 24
                horizontalAlignment: Text.AlignRight
                color: root.relayState.chip ? Theme.danger : root.accent
                font.pixelSize: 17
                text: root.liveBots + "/32"
            }

            DeckText {
                visible: root.lost || root.retired
                x: 125
                y: 84
                height: 24
                color: root.accent
                font.pixelSize: 17
                font.letterSpacing: 2
                text: root.lost ? "SIGNAL LOST" : "RELEASED"
            }

            SwitchboardPath {
                visible: root.flash > 0.001 || root.cardHit > 0.01
                path: root.outline
                stroke: "transparent"
                fill: root.cardHit > 0.01 ? Theme.danger : root.accent
                opacity: Math.max(root.flash * 0.16, root.cardHit * 0.28)
            }
        }

        Repeater {
            model: root.glitchOpacity > 0.001 ? 5 : 0
            Rectangle {
                required property int index
                x: -15 + (index % 2 ? 1 : -1) * root.destruction * 42
                y: 28 + 12 * index
                width: 290
                height: 2 + (index % 3)
                color: index % 2 ? Theme.paper : root.accent
                opacity: root.glitchOpacity
            }
        }
    }

    MouseArea {
        id: hitArea
        anchors.fill: parent
        anchors.leftMargin: -26
        enabled: root.reveal > 0
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.picked(root.daemonIndex)
    }
}
