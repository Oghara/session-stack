pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonDeck.js" as Art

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
            return Art.span(frame.t, start, start + 0.33);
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

    readonly property color bodyColor: active
        ? Art.tint(tone.base, accentHex, 0.10)
        : (hovered ? Art.tint(tone.base, accentHex, 0.05) : tone.base)
    readonly property color rimColor: active || flash > 0.35
        ? accent
        : (hovered ? Art.tint(tone.rule, accentHex, 0.55) : tone.rule)
    readonly property real rimWidth: active ? 2.8 : (hovered ? 2.0 : 1.6)

    readonly property int liveBots: relayState.bots.live

    // Personality activity inputs
    readonly property bool spriteAlert: Boolean(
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
    readonly property string frostSvg: buildFrostPath()

    function buildFrostPath() {
        const segments = [
            [[0, 0], [0, -26]],
            [[-8, -21], [0, -13], [8, -21]],
            [[-4, -9], [0, -5], [4, -9]]
        ];
        let d = "";
        for (let arm = 0; arm < 6; arm++) {
            const rad = arm * Math.PI / 3;
            const c = Math.cos(rad);
            const s = Math.sin(rad);
            for (let k = 0; k < segments.length; k++) {
                const pts = segments[k];
                for (let p = 0; p < pts.length; p++) {
                    const rx = pts[p][0] * c - pts[p][1] * s;
                    const ry = pts[p][0] * s + pts[p][1] * c;
                    d += (p === 0 ? "M" : "L") + rx.toFixed(2) + " " + ry.toFixed(2);
                }
            }
        }
        return d;
    }

    Accessible.role: Accessible.Button
    Accessible.name: "Follow " + Art.programNames[safeBranch]
    Accessible.checked: active

    component CardText: Text {
        renderType: Text.CurveRendering
        textFormat: Text.PlainText
        font.family: Art.mono
        color: root.tone.text
    }

    Item {
        id: cardFrame
        x: root.tremor + root.slideX
        y: 0
        width: parent.width
        height: parent.height
        visible: root.reveal > 0 && root.cardOpacity > 0.001
        opacity: root.cardOpacity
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

            // Drop shadow
            Rectangle {
                x: 5
                y: 5
                width: 310
                height: 120
                color: Art.bg
                border.color: root.tone.rule
                border.width: 1
            }

            // Main card body fill
            Rectangle {
                x: 0
                y: 0
                width: 310
                height: 120
                color: root.bodyColor
                Behavior on color {
                    enabled: root.animate
                    ColorAnimation { duration: 110 }
                }
            }

            // Top header bar
            Rectangle {
                x: 1
                y: 1
                width: 308
                height: 27
                color: root.tone.shade
            }

            // Header angled tab
            SwitchboardPath {
                path: "M0 0H153L167 14L153 28H0Z"
                fill: root.accent
                stroke: "transparent"
            }

            // Tab index ("01", "02", "03") and port heading ("INGRESS", "WATCHDOG", "FLOOD")
            CardText {
                x: 10
                y: 20 - baselineOffset
                font.pixelSize: 16
                color: root.tone.base
                text: "0" + (root.safeBranch + 1)
            }
            CardText {
                x: 40
                y: 20 - baselineOffset
                font.pixelSize: 16
                font.letterSpacing: 1
                color: root.tone.base
                text: Art.ports[root.safeBranch].toUpperCase()
            }

            // Three diagonal accent slashes
            SwitchboardPath {
                path: "M178 8l-6 12M185 8l-6 12M192 8l-6 12"
                stroke: root.accent
                thickness: 2
            }

            // PID readout (right-aligned at x=290 to clear the active corner triangle)
            CardText {
                x: 196
                width: 94
                y: 20 - baselineOffset
                horizontalAlignment: Text.AlignRight
                font.pixelSize: 16
                font.letterSpacing: 1
                color: root.accent
                text: root.worker ? ("PID " + root.worker.pid) : ""
            }

            // Header bottom divider & left accent L-rail
            Rectangle {
                x: 1
                y: 28.5
                width: 308
                height: 1
                color: root.tone.rule
            }
            SwitchboardPath {
                path: "M0 29V120H31"
                stroke: root.accent
                thickness: 2
            }

            // Portrait well + animated sprite
            Rectangle {
                x: 16
                y: 42
                width: 66
                height: 64
                color: root.tone.shade
            }
            CrimsonSprite {
                objectName: "daemonSprite"
                x: 16
                y: 42
                branch: root.safeBranch
                ink: root.accent
                wellColor: root.tone.shade
                animate: root.animate
                dead: root.lost
                retired: root.retired
                active: root.active
                hovered: root.hovered
                alert: root.spriteAlert
                load: root.daemonLoad
                vanish:root.animate && root.safeBranch===0 && root.frame.incident==="glitch"
                fatigue:root.animate && root.safeBranch===2 && root.frame.encore && root.frame.finale!=="crew"
                        ? Art.span(root.frame.t,7.44,8.28) : 0
                jump:root.animate && root.frame.encore && root.frame.finale==="crew"
                        ? Math.abs(Math.sin((root.frame.t-7.35)*8-root.safeBranch*.65))*Art.span(root.frame.t,7.35,7.58) : 0
                pointerX: root.pointerX
                pointerY: root.pointerY
            }
            SwitchboardPath {
                path: "M16 53V42H27M70 106H82V94"
                stroke: root.accent
                thickness: 2
            }
            SwitchboardPath {
                visible: root.lost
                path: "M22 48L78 100M22 100L78 48"
                stroke: Art.err
                thickness: 2.4
            }

            // Daemon name
            CardText {
                x: 96
                y: 58 - baselineOffset
                font.family: Art.pixel
                font.pixelSize: 19
                color: root.accent
                text: Art.programNames[root.safeBranch]
            }

            // Live bot count (hidden when lost or retired)
            CardText {
                visible: !root.lost && !root.retired
                x: 210
                width: 88
                y: 57 - baselineOffset
                horizontalAlignment: Text.AlignRight
                font.pixelSize: 17
                color: root.relayState.chip ? Art.err : root.tone.text
                text: root.liveBots + "/32"
            }

            // Current task / story detail
            CardText {
                x: 96
                width: 202
                y: 82 - baselineOffset
                font.pixelSize: root.lost ? 19 : 18
                color: root.tone.text
                elide: Text.ElideRight
                text: root.taskInfo.detail
            }

            // Bottom link status: 8 link bars, or SIGNAL LOST, or RELEASED
            Repeater {
                model: !root.lost && !root.retired ? 8 : 0
                Rectangle {
                    required property int index
                    x: 96 + 25.5 * index
                    y: 94
                    width: 22
                    height: 9
                    color: index < root.relayState.connected ? root.accent : root.tone.shade
                }
            }
            CardText {
                visible: root.retired
                x: 96
                y: 105 - baselineOffset
                font.pixelSize: 16
                font.letterSpacing: 2
                color: root.accent
                text: "✓  RELEASED"
            }
            CardText {
                visible: root.lost
                x: 95
                y: 105 - baselineOffset
                font.pixelSize: 17
                font.letterSpacing: 1.8
                color: Art.err
                text: "×  SIGNAL LOST"
            }

            // ICE frost crystal on signal loss
            Item {
                visible: root.lost && opacity > 0.001
                x: 277
                y: 75
                scale: 27 / 26
                opacity: root.lost ? 0.83 * Art.span(root.relayState.since, 0, 0.3) : 0
                SwitchboardPath {
                    path: root.frostSvg
                    stroke: Art.iceBlue()
                    thickness: 1.9
                }
            }

            // Active watched corner indicator
            SwitchboardPath {
                visible: root.active
                path: "M295 0h15v15Z"
                fill: root.accent
                stroke: "transparent"
            }

            // State-transition flash overlay
            Rectangle {
                visible: root.flash > 0.001
                x: 1
                y: 29
                width: 308
                height: 90
                color: root.accent
                opacity: root.flash * 0.16
            }

            // Card rim border on top so header and flash stay cleanly inset
            Rectangle {
                x: 0
                y: 0
                width: 310
                height: 120
                color: "transparent"
                border.color: root.rimColor
                border.width: root.rimWidth
                Behavior on border.color {
                    enabled: root.animate
                    ColorAnimation { duration: 110 }
                }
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
