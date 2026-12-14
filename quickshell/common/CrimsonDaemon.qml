pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Art
import "Timeline.js" as Timeline

Item {
    id: root
    required property var frame
    required property int branch
    required property int watched
    required property bool animate
    property bool cinematic: animate
    required property real pointerX
    required property real pointerY

    readonly property bool hovered: hitArea.containsMouse && reveal > 0
    signal picked(int branch)

    implicitWidth: 282
    implicitHeight: 110
    width: 282
    height: 110

    readonly property int safeBranch: Math.max(0, Math.min(2, branch))
    readonly property var worker: frame && frame.workers ? frame.workers[safeBranch] : null
    readonly property var tone: Art.tones()
    readonly property var relayState: frame.links[safeBranch]
    readonly property var taskInfo: frame.tasks[safeBranch]

    readonly property bool active: watched === safeBranch
    readonly property bool targeted: frame.target === branch
    readonly property bool casting: frame.assist === branch
    readonly property bool lost: relayState.lost
    readonly property bool retired: relayState.retired
    readonly property string accentHex: relayState.color
    readonly property color accent: accentHex
    readonly property real flash: cinematic ? relayState.flash : 0
    readonly property real destruction: worker ? worker.destruction : 0
    readonly property real damageLevel: lost ? 1 : (worker && worker.attacked && !worker.replacement ? 1 - worker.health : 0)
    readonly property real rebuildLevel: worker && worker.replacement ? worker.rebuild : 1

    // Pure sampleable kill impact from frame.t and frame.loss (never falsely triggers on surviving branches).
    readonly property real lossAge: frame && frame.loss && (!frame.accepted || safeBranch === frame.outer)
        ? frame.t - frame.loss[safeBranch]
        : -1
    readonly property real cardHit: lossAge >= 0 && lossAge < .48
        ? Timeline.span(lossAge, 0, .05) * (1 - Timeline.span(lossAge, .05, .48))
        : 0
    readonly property real recoilX: cardHit * (safeBranch === 1 ? 8 : -8)
    readonly property real recoilY: cardHit * (safeBranch === 2 ? 4 : -3)
    readonly property int markCount: lost ? 0 : Math.min(3, frame.repairs + Number(worker ? worker.replacement : false))

    readonly property real reveal: {
        if (!worker || !frame) return 0;
        if (frame.state === 1) {
            const start = Art.launchTime(safeBranch);
            return Timeline.span(frame.t, start, start + 0.33);
        }
        return cinematic ? worker.reveal : 1;
    }
    readonly property real tremor: worker && frame && cinematic
        ? Math.sin(frame.t * 99) * destruction * (1 - destruction) * 43
        : 0
    readonly property real slideX: reveal >= 1 ? 0 : (safeBranch === 1 ? 1 : -1) * 19 * (1 - reveal)
    readonly property real entranceScale: reveal >= 1 ? 1 : 0.86 + 0.14 * reveal
    readonly property real cardOpacity: worker ? reveal * worker.opacity * (1 - destruction * 0.10) : 0
    readonly property real glitchOpacity: cinematic && worker && worker.dead
        ? 0.75 * Math.sin(destruction * Math.PI)
        : 0

    readonly property color bodyColor: Art.tint(tone.base, accentHex, active ? .12 : .018)
    readonly property color rimColor: cardHit > .15 ? Theme.paper
        : targeted ? Art.err
        : active || casting || flash > .35 ? accent
        : Art.tint(tone.base, accentHex, lost ? .62 : .46)
    readonly property string outline: "M16 7H310V113H16Z"

    // Character-specific glass fracture overlays on quarantine (Wraith shear, Ghost radial lens, Leech surge).
    readonly property string fracturePath: safeBranch === 0
        ? "M6 26L42 42L24 58L68 62L98 48M18 76L54 74L79 92L101 86M42 42L51 20M68 62L61 108"
        : safeBranch === 1
        ? "M53 62L14 34M53 62L88 26M53 62L98 66M53 62L84 102M53 62L22 96M53 62L10 68M35 49L46 39L66 44L74 62L63 80L41 78Z"
        : "M8 44L30 56L22 72L47 78L62 66L89 80L102 68M47 78L42 98L58 114M62 66L74 44L68 24M30 56L37 32L25 18"

    readonly property int liveBots: relayState.bots.live

    // Personality activity inputs
    readonly property bool spriteAlert: !lost && !retired && Boolean(
        frame.probe === safeBranch || relayState.chip
        || (frame && ((safeBranch === 1 && (frame.tracing || frame.jamming || frame.scrubbing))
            || (safeBranch === 2 && frame.breaching && frame.iceIntegrity > 0)
            || (worker && worker.attacked && !worker.replacement)))
    )
    readonly property real daemonLoad: {
        if (!frame || !worker || lost || retired || frame.encore) return 0;
        if (safeBranch === 2 && frame.incident === "swarm") return .7;
        const cpuLoad = Math.max(0, Math.min(1, (100 - frame.free) / 60));
        const breachLoad = safeBranch === 2 && frame.breaching && frame.iceIntegrity > 0
            ? 0.65 + 0.35 * (1 - frame.iceIntegrity)
            : 0;
        const combatLoad = worker.attacked && !worker.replacement
            ? 0.48 + 0.52 * (1 - worker.health)
            : 0;
        const spoolLoad = worker.loading ? 0.45 : 0;
        const attentionLoad = hovered ? 0.32 : (active ? 0.16 : 0);
        return Math.min(1, Math.max(cpuLoad, breachLoad, combatLoad, spoolLoad, attentionLoad));
    }

    readonly property real cardScale: Math.min(width / 310, height / 120)
    Accessible.role: Accessible.Button
    Accessible.name: "Follow " + Art.programNames[safeBranch]
    Accessible.checked: active

    Item {
        id: cardFrame
        x: root.tremor + root.slideX + root.recoilX
        y: root.recoilY
        width: parent.width
        height: parent.height
        visible: root.reveal > 0 && root.cardOpacity > 0.001
        property real emphasis: root.active || root.targeted || root.casting || notice.visible || root.frame.target < 0 ? 1 : .73
        Behavior on emphasis { enabled: root.animate; NumberAnimation { duration: 180 } }
        opacity: root.cardOpacity * emphasis
        scale: root.entranceScale * (1 + .022 * root.cardHit)
        transformOrigin: Item.Center

        // 310x120 design-space card scaled to fit 282x110 (0.9097x, matching original 0.91x).
        Item {
            id: designCard
            x: (parent.width - 310 * root.cardScale) * 0.5
            y: (parent.height - 120 * root.cardScale) * 0.5
            width: 310
            height: 120
            scale: root.cardScale
            transformOrigin: Item.TopLeft

            SwitchboardPath {
                path: root.outline; fill: root.bodyColor; stroke: "transparent"
            }
            SwitchboardPath {
                path: "M76 7H310V113H80"
                stroke: root.rimColor; thickness: root.active || root.cardHit > .15 ? 3 : 1.6
                Behavior on stroke { enabled: root.animate; ColorAnimation { duration: 145 } }
            }
            SwitchboardPath {
                path: "M119 7H162M289 7H310V26"
                stroke: root.accent; thickness: 4
            }
            Item {
                x: 45; y: root.active ? 55 : 60
                rotation: [-7,5,-4][root.safeBranch]
                scale: root.casting || root.targeted ? 1.08 : 1
                Behavior on y { enabled: root.animate; NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
                Behavior on scale { enabled: root.animate; NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                CrimsonSticker {
                    branch: root.safeBranch; ink: root.accent; lost: root.lost
                }
                CrimsonSprite {
                    objectName: "daemonSprite"
                    x: -50; y: -50; width: 100
                    branch: root.safeBranch; ink: root.accent
                    animate: root.animate; dead: root.lost; retired: root.retired
                    repairs: root.frame.repairs
                    active: root.active || root.casting; alert: root.spriteAlert; load: root.daemonLoad
                    damage: root.damageLevel
                    hit: root.cardHit
                    rebuild: root.rebuildLevel
                    targeted: root.targeted
                    casting: root.casting
                    replaced: Boolean(root.worker && root.worker.replacement)
                    challenge: root.cinematic && root.frame.incident === "counterfeit" ? root.frame.phase : -1
                    opacity: root.lost ? .56 : root.retired ? .78 : 1
                    scale: root.active ? 1.04 : 1
                    Behavior on scale { enabled: root.animate; NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                    vanish: root.cinematic && root.safeBranch === 0 && root.frame.incident === "glitch"
                    fatigue: root.cinematic && root.safeBranch === 2 && root.frame.encore && root.frame.finale !== "crew"
                            ? Timeline.span(root.frame.t, Timeline.relayBreached + .09, Timeline.relayBreached + .93) : 0
                    jump: root.cinematic && root.frame.encore && root.frame.finale === "crew"
                            ? Math.abs(Math.sin((root.frame.t - Timeline.relayBreached) * 8 - root.safeBranch * .65)) * Timeline.span(root.frame.t, Timeline.relayBreached, Timeline.relayBreached + .23) : 0
                    pointerX: root.pointerX + 102 * root.cardScale
                    pointerY: root.pointerY - 4 * root.cardScale
                }
                // Portrait bay reconstruction sweep during replacement PID mount.
                Item {
                    visible: root.rebuildLevel < .99 && !root.lost
                    x: -47; y: -44 + 88 * (1 - root.rebuildLevel)
                    width: 94; height: 14
                    opacity: Math.sin(Math.PI * root.rebuildLevel)
                    Rectangle {
                        width: parent.width; height: 2; color: Theme.paper
                    }
                    Rectangle {
                        y: 2; width: parent.width; height: 12
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.alpha(root.accent, .28) }
                            GradientStop { position: 1; color: "transparent" }
                        }
                    }
                }
                // Character-specific quarantine fracture glass.
                SwitchboardPath {
                    visible: root.lost
                    x: -53; y: -62; path: root.fracturePath
                    stroke: root.safeBranch === 2 ? "#ffd0c2" : "#b7eaff"
                    thickness: 1.5
                    opacity: root.lost ? .94 * Timeline.span(root.relayState.since, 0, .26) : 0
                }

                Repeater {
                    model: root.markCount
                    SwitchboardPath {
                        required property int index
                        x: -55 + index * 6; y: -28 + index * 7
                        path: "M-4 4L5 -5M-1 10L8 1"; stroke: "#ffc180"; thickness: 3.5
                    }
                }
            }

            // Keep individual signatures out of the way of the PID change cue.
            DeckText {
                visible: !notice.visible && !root.lost
                x: 124; y: 7; height: 54
                font.family: Theme.marker; font.pixelSize: 38
                rotation: root.safeBranch === 1 ? 1 : -2
                text: Art.programNames[root.safeBranch]
                style: Text.Raised; styleColor: root.accent
                color: root.active ? "#ffffff" : "#dfdeff"
            }
            DeckText {
                visible: !notice.visible && root.lost
                x: 116; y: 17; width: 188; height: 38; rotation: -4
                color: Theme.background; text: "QUARANTINED"; horizontalAlignment: Text.AlignHCenter
                font.family: Theme.display; font.pixelSize: 21; font.letterSpacing: 1
                Rectangle { z: -1; anchors.fill: parent; color: Theme.danger }
            }
            // A card owns its PID change for the full cue, including simultaneous rebuilds.
            Item {
                id: notice
                objectName: "daemonNotice" + root.branch
                x: 105; y: 20; width: 205; height: 30
                readonly property real since: root.relayState.since
                visible: root.frame.fighting && !root.frame.portOpen && (root.lost || root.worker.replacement)
                         && since >= 0 && since < .78
                opacity: .75 + .25 * (1 - Timeline.span(since, .49, .78))
                SwitchboardPath {
                    path: "M0 0H197V8H205V30H0Z"; fill: root.accent; stroke: "transparent"
                }
                DeckText {
                    anchors.centerIn: parent
                    color: root.tone.base
                    text: root.lost ? "PID " + root.worker.pid + " LOST" : "NEW PID " + root.worker.pid
                    font.pixelSize: 19; font.letterSpacing: 1.1
                }
            }
            DeckText {
                x: 125; y: 59; height: 24; width: 181; font.pixelSize: 19
                color: root.lost ? "#ffd2c9" : root.tone.text; text: root.taskInfo.detail
            }

            Repeater {
                model: !root.lost && !root.retired ? 8 : 0
                SwitchboardPath {
                    required property int index
                    x: 125 + 14 * index; y: 92
                    path: "M0 0H11V8H0Z"; stroke: "transparent"
                    fill: index < root.relayState.connected ? root.accent : root.tone.rule
                }
            }
            DeckText {
                visible: !root.lost && !root.retired
                x: 241; width: 59; y: 84; height: 24; horizontalAlignment: Text.AlignRight
                color: root.relayState.chip ? Art.err : root.accent; font.pixelSize: 17
                text: root.liveBots + "/32"
            }
            DeckText {
                visible: root.lost || root.retired
                x: 125; y: 84; height: 24; color: root.accent; font.pixelSize: 17; font.letterSpacing: 2
                text: root.lost ? "SIGNAL LOST" : "RELEASED"
            }
            // Sampleable impact / link flash wash across the card face.
            SwitchboardPath {
                visible: root.flash > .001 || root.cardHit > .01
                path: root.outline; stroke: "transparent"
                fill: root.cardHit > .01 ? Art.err : root.accent
                opacity: Math.max(root.flash * .16, root.cardHit * .28)
            }
        }

        // Death glitch scan bars (matches worker() destruction pulse)
        Repeater {
            model: root.glitchOpacity > 0.001 ? 5 : 0
            Rectangle {
                required property int index
                x: -15 + (index % 2 ? 1 : -1) * root.destruction * 42
                y: 28 + 12 * index
                width: 290
                height: 2 + (index % 3)
                color: index % 2 ? Art.white : root.accent
                opacity: root.glitchOpacity
            }
        }
    }

    MouseArea {
        id: hitArea
        anchors.fill: parent; anchors.leftMargin: -26
        enabled: root.reveal > 0
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.picked(root.branch)
    }
}
