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
    readonly property real flash: animate ? relayState.flash : 0
    readonly property real destruction: worker ? worker.destruction : 0

    readonly property real reveal: {
        if (!worker || !frame) return 0;
        if (frame.state === 1) {
            const start = Art.launchTime(safeBranch);
            return Timeline.span(frame.t, start, start + 0.33);
        }
        return animate ? worker.reveal : 1;
    }
    readonly property real tremor: worker && frame && animate
        ? Math.sin(frame.t * 99) * destruction * (1 - destruction) * 43
        : 0
    readonly property real slideX: reveal >= 1 ? 0 : (safeBranch === 1 ? 1 : -1) * 19 * (1 - reveal)
    readonly property real entranceScale: reveal >= 1 ? 1 : 0.86 + 0.14 * reveal
    readonly property real cardOpacity: worker ? reveal * worker.opacity * (1 - destruction * 0.10) : 0
    readonly property real glitchOpacity: animate && worker && worker.dead
        ? 0.75 * Math.sin(destruction * Math.PI)
        : 0

    readonly property color bodyColor: Art.tint(tone.base, accentHex, active ? .12 : .018)
    readonly property color rimColor: targeted ? Art.err : active || casting || flash > .35 ? accent : Art.tint(tone.base, accentHex, lost ? .62 : .46)
    readonly property color portColor: lost ? Art.err : frame.probe===branch ? Theme.warning : accent
    readonly property string outline: "M0 0H295L310 15V120H14L0 106Z"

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
        if (safeBranch===2 && frame.incident==="swarm") return .7;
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
        x: root.tremor + root.slideX
        y: 0
        width: parent.width
        height: parent.height
        visible: root.reveal > 0 && root.cardOpacity > 0.001
        property real emphasis: root.active || root.targeted || root.casting || notice.visible || root.frame.target < 0 ? 1 : .73
        Behavior on emphasis { enabled: root.animate; NumberAnimation { duration: 180 } }
        opacity: root.cardOpacity * emphasis
        scale: root.entranceScale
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
                x:4; y:5; path:root.outline; fill:Art.bg; stroke:root.rimColor; opacity:.53
            }
            SwitchboardPath {
                path:root.outline; fill:root.bodyColor; stroke:root.rimColor
                thickness:root.active ? 2.5 : 1.4
                Behavior on fill { enabled:root.animate; ColorAnimation { duration:145 } }
                Behavior on stroke { enabled:root.animate; ColorAnimation { duration:145 } }
            }

            // The portrait sits across the full height of the case.
            SwitchboardPath {
                path:"M1 1H105V96L94 107V119H15L1 105Z"
                fill:Art.tint(root.tone.base,root.accentHex,root.active ? .23 : .12)
                stroke:"transparent"
            }
            SwitchboardPath {
                path:"M105 0V96L94 107V120M1 84V106L14 119H37"
                stroke:root.rimColor; thickness:1.4
            }
            Repeater {
                model:8
                Rectangle {
                    required property int index
                    x:6; y:17+index*12; width:92; height:1
                    color:root.accent; opacity:.082
                }
            }
            SwitchboardPath {
                path:"M9 33V24H18M86 10H95V19M8 92V101H17M78 109H86V101"
                stroke:root.accent; opacity:root.active ? 1 : .6; thickness:1.65
            }
            CrimsonSprite {
                objectName:"daemonSprite"
                x:8; y:19; width:90
                branch:root.safeBranch; ink:root.accent
                animate:root.animate; dead:root.lost; retired:root.retired
                repairs:root.frame.repairs
                active:root.active || root.casting; alert:root.spriteAlert; load:root.daemonLoad
                opacity:root.lost ? .52 : root.retired ? .78 : 1
                scale: root.targeted || root.casting ? 1.1 : root.active ? 1.06 : 1
                Behavior on scale { enabled:root.animate; NumberAnimation { duration:190; easing.type:Easing.OutCubic } }
                vanish:root.animate && root.safeBranch===0 && root.frame.incident==="glitch"
                fatigue:root.animate && root.safeBranch===2 && root.frame.encore && root.frame.finale!=="crew"
                        ? Timeline.span(root.frame.t,Timeline.relayBreached+.09,Timeline.relayBreached+.93) : 0
                jump:root.animate && root.frame.encore && root.frame.finale==="crew"
                        ? Math.abs(Math.sin((root.frame.t-Timeline.relayBreached)*8-root.safeBranch*.65))*Timeline.span(root.frame.t,Timeline.relayBreached,Timeline.relayBreached+.23) : 0
                pointerX:root.pointerX+102*root.cardScale
                pointerY:root.pointerY-4*root.cardScale
            }
            // Numbered corner tab and case markings stay visible during ICE.
            SwitchboardPath {
                path:"M0 0H41L32 18H0Z"; fill:root.accent; stroke:"transparent"
            }
            DeckText {
                x:7; y:0; height:18; text:"0"+(root.safeBranch+1)
                font.pixelSize:16; font.letterSpacing:1; color:root.tone.base
            }
            SwitchboardPath {
                path:"M45 1l-8 16M51 1l-8 16M57 1l-8 16"
                stroke:root.accent; thickness:2
            }
            SwitchboardPath {
                visible:root.lost
                path:"M5 38L29 62L19 74M29 62L44 65L52 76L72 77L91 96M52 76L47 91L57 106L53 118M72 77L63 59L73 44L69 33L78 15M73 44L91 39L104 24"
                stroke:"#b7eaff"; thickness:1.5
                opacity:root.lost ? .94*Timeline.span(root.relayState.since,0,.26) : 0
            }

            // Small copper stitches remain for each repaired image after quarantine.
            Repeater {
                model:root.lost ? 0 : Math.min(3,root.frame.repairs + Number(root.worker.replacement))
                SwitchboardPath {
                    required property int index
                    x: 8 + index * 12; y: 112
                    path:"M0 5L5 -2M5 5L10 -2"; stroke:"#ffc180"; thickness:2
                }
            }

            // Compact title rail, with a bright edge on the selected branch.
            SwitchboardPath {
                path:"M105 0H295L310 15V30H105Z"
                fill:Qt.alpha(root.accent,.085); stroke:"transparent"
            }
            SwitchboardPath {
                path:"M106 1H196M277 1H295L309 15V24"
                stroke:root.accent; thickness:root.active ? 3 : 1.55
            }
            // A card owns its PID change for the full cue, including simultaneous rebuilds.
            Item {
                id: notice
                objectName: "daemonNotice" + root.branch
                x: 105; width: 205; height: 30
                readonly property real since: root.relayState.since
                visible: root.frame.fighting && !root.frame.portOpen && (root.lost || root.worker.replacement)
                         && since >= 0 && since < .78
                opacity: .75 + .25 * (1 - Timeline.span(since,.49,.78))
                SwitchboardPath {
                    path:"M0 0H190L205 15V30H0Z"; fill:root.accent; stroke:"transparent"
                }
                DeckText {
                    anchors.centerIn: parent
                    color: root.tone.base
                    text: root.lost ? "PID " + root.worker.pid + " LOST" : "NEW PID " + root.worker.pid
                    font.pixelSize: 19; font.letterSpacing: 1.1
                }
            }
            DeckText {
                visible: !notice.visible
                x:118; height:30; text:Art.ports[root.safeBranch].toUpperCase()
                font.pixelSize:16; font.letterSpacing:1.45; color:root.accent
            }
            DeckText {
                visible: !notice.visible
                x:214; width:80; height:30; horizontalAlignment:Text.AlignRight
                font.pixelSize:15; color:root.tone.dim
                text:"PID "+root.worker.pid
            }
            DeckText {
                x:115; y:30; height:36; font.family:Art.pixel; font.pixelSize:26
                text:Art.programNames[root.safeBranch]; color:root.lost ? root.accent : "#edf8ff"
            }
            SwitchboardPath {
                x:285; y:48
                path:root.lost ? "M-6 -6L6 6M6 -6L-6 6" : root.retired ? "M-7 0l5 5l9 -10" :
                     root.active ? "M-9 0H9M0 -9V9M-6 -6H6V6H-6Z" : "M-7 0L0 -7L7 0L0 7Z"
                fill:root.active || root.lost || root.retired ? "transparent" : Qt.alpha(root.portColor,.2)
                stroke:root.portColor; thickness:2
            }
            Rectangle {
                x:283; y:46; width:4; height:4; color:root.portColor
                visible:!root.lost && !root.retired
            }
            DeckText {
                x:118; y:64; height:22; width:183; font.pixelSize:18
                color:root.lost ? "#ffd2c9" : root.tone.text; text:root.taskInfo.detail
            }

            Repeater {
                model:!root.lost && !root.retired ? 8 : 0
                SwitchboardPath {
                    required property int index
                    x:117+15*index; y:95
                    path:"M3 0H15L12 10H0Z"; stroke:"transparent"
                    fill:index<root.relayState.connected ? root.accent : root.tone.rule
                }
            }
            DeckText {
                visible:!root.lost && !root.retired
                x:237; width:59; y:88; height:24; horizontalAlignment:Text.AlignRight
                color:root.relayState.chip ? Art.err : root.accent; font.pixelSize:17
                text:root.liveBots+"/32"
            }
            DeckText {
                visible:root.lost || root.retired
                x:118; y:88; height:24; color:root.accent; font.pixelSize:17; font.letterSpacing:2
                text:root.lost ? "SIGNAL LOST" : "RELEASED"
            }
            SwitchboardPath {
                visible:root.flash>.001
                path:root.outline; stroke:"transparent"; fill:root.accent; opacity:root.flash*.16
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
        anchors.fill: parent
        enabled: root.reveal > 0
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.picked(root.branch)
    }
}
