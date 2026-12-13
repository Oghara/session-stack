pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "CrimsonDeck.js" as Art

Item {
    id: sprite
    required property int branch
    required property color ink
    required property color wellColor
    required property bool animate
    required property bool dead
    required property bool retired
    required property bool active
    required property bool hovered
    required property bool alert
    required property real load
    required property real pointerX
    required property real pointerY

    width: 66
    height: 64
    clip: true

    readonly property int safeBranch: Math.max(0, Math.min(2, branch))
    readonly property bool liveMotion: animate && visible && !dead && !retired
    readonly property string silhouettePath: buildSpritePath(safeBranch)

    function buildSpritePath(index) {
        const rows = Art.stickers[index];
        if (!rows) return "";
        let d = "";
        for (let j = 0; j < rows.length; j++) {
            const line = rows[j];
            let i = 0;
            while (i < line.length) {
                if (line[i] === "#") {
                    const start = i;
                    while (i < line.length && line[i] === "#") i++;
                    const w = (i - start) * 4;
                    d += "M" + (start * 4) + " " + (j * 4) + "h" + w + "v4h-" + w + "Z";
                } else {
                    i++;
                }
            }
        }
        return d;
    }

    // Continuous phases driven smoothly without jumps when load or state changes.
    property real clock: 0
    property real leechPhase: 0
    property real smoothLoad: 0
    property real smoothGazeX: 0
    property real smoothGazeY: 0
    property real wraithPulse: 0

    onHoveredChanged: {
        if (hovered && safeBranch === 0 && liveMotion)
            wraithPulse = Math.max(wraithPulse, 0.82);
    }
    onActiveChanged: {
        if (active && safeBranch === 0 && liveMotion)
            wraithPulse = Math.max(wraithPulse, 0.72);
    }
    onLiveMotionChanged: {
        if (!liveMotion) {
            wraithPulse = 0;
            smoothGazeX = 0;
            smoothGazeY = 0;
            smoothLoad = 0;
        }
    }

    FrameAnimation {
        running: sprite.liveMotion
        onTriggered: {
            const dt = Math.min(0.05, Math.max(0, frameTime));
            sprite.clock += dt;

            if (sprite.safeBranch === 0) {
                if (sprite.wraithPulse > 0)
                    sprite.wraithPulse = Math.max(0, sprite.wraithPulse - dt * 1.45);
            } else if (sprite.safeBranch === 1) {
                const px = sprite.pointerX;
                const py = sprite.pointerY;
                const dist = Math.hypot(px, py);
                const norm = Math.hypot(px, py, 105);
                const cx = px / norm;
                const cy = py / norm;
                const scanSpeed = sprite.alert ? 2.5 : 1.3;
                const sx = Math.sin(sprite.clock * scanSpeed) * 0.88;
                const sy = Math.sin(sprite.clock * 0.85) * 0.22;
                const cursorBlend = sprite.hovered ? 1.0 : Math.min(1.0, dist / 20.0);
                const targetX = cursorBlend > 0
                    ? Math.max(-1, Math.min(1, cx * (sprite.hovered ? 1.0 : 0.84) + sx * (sprite.hovered ? 0.0 : 0.18)))
                    : sx;
                const targetY = cursorBlend > 0
                    ? Math.max(-1, Math.min(1, cy * (sprite.hovered ? 1.0 : 0.88) + sy * (sprite.hovered ? 0.0 : 0.12)))
                    : sy;
                const alpha = Math.min(1, dt * 11);
                sprite.smoothGazeX += (targetX - sprite.smoothGazeX) * alpha;
                sprite.smoothGazeY += (targetY - sprite.smoothGazeY) * alpha;
            } else {
                const target = Math.max(0, Math.min(1, sprite.load));
                sprite.smoothLoad += (target - sprite.smoothLoad) * Math.min(1, dt * 6);
                sprite.leechPhase += dt * (4.0 + 16.5 * sprite.smoothLoad);
            }
        }
    }

    // --- Wraith (branch 0) phase envelope ---
    readonly property real wraithCyclePeriod: alert ? 2.7 : 4.9
    readonly property real wraithCyclePos: (clock % wraithCyclePeriod) / wraithCyclePeriod
    readonly property real wraithAutoPhase: {
        if (!liveMotion || safeBranch !== 0) return 0;
        const start = 0.76;
        const width = 0.18;
        if (wraithCyclePos < start || wraithCyclePos > start + width) return 0;
        return Math.sin(Math.PI * (wraithCyclePos - start) / width);
    }
    readonly property real wraithPhase: liveMotion && safeBranch === 0
        ? Math.min(1, Math.max(wraithAutoPhase, wraithPulse))
        : 0
    readonly property real wraithJitter: wraithPhase > 0
        ? Math.sin(clock * 31.0) * 3.2 * wraithPhase
        : 0
    readonly property real wraithLeanX: liveMotion && safeBranch === 0
        ? (pointerX / Math.hypot(pointerX, pointerY, 260)) * 1.4
        : 0

    // --- Ghost (branch 1) scanner & blink ---
    readonly property real ghostScanSpeed: alert ? 2.5 : 1.3
    readonly property real ghostScanNorm: 0.5 + 0.5 * Math.sin(clock * ghostScanSpeed)
    readonly property real ghostBlink: {
        if (!liveMotion || safeBranch !== 1 || alert) return 1.0;
        const u = (clock + 1.7) % 5.2;
        if (u > 0.14) return 1.0;
        return Math.max(0.12, 1.0 - Math.sin(Math.PI * u / 0.14));
    }

    // --- Leech (branch 2) load-scaled motion ---
    readonly property real leechPulse: Math.sin(leechPhase)
    readonly property real leechBob: liveMotion && safeBranch === 2
        ? leechPulse * (0.6 + 2.1 * smoothLoad)
        : 0
    readonly property real leechJitterX: liveMotion && safeBranch === 2 && smoothLoad > 0.25
        ? Math.sin(leechPhase * 2.7) * (smoothLoad - 0.25) * 1.5
        : 0
    readonly property real leechScaleX: liveMotion && safeBranch === 2
        ? 1.0 + leechPulse * (0.012 + 0.036 * smoothLoad)
        : 1.0
    readonly property real leechScaleY: liveMotion && safeBranch === 2
        ? 1.0 - leechPulse * (0.012 + 0.036 * smoothLoad)
        : 1.0

    // --- Shared sprite offset ---
    readonly property real spriteOffsetX: !liveMotion ? 0
        : safeBranch === 0 ? wraithLeanX + wraithJitter * 0.26
        : safeBranch === 2 ? leechJitterX
        : 0
    readonly property real spriteOffsetY: !liveMotion ? 0
        : safeBranch === 0 ? Math.sin(clock * 2.1) * 1.25
        : safeBranch === 1 ? Math.sin(clock * 2.3 + 1.1) * 1.05
        : leechBob

    // Ghost background radar sweep beam
    Item {
        visible: sprite.safeBranch === 1 && sprite.liveMotion
        anchors.fill: parent
        readonly property real beamX: 4 + sprite.ghostScanNorm * 56

        Rectangle {
            x: parent.beamX - 8
            y: 3
            width: 16
            height: 58
            opacity: sprite.alert ? 0.30 : (sprite.hovered || sprite.active ? 0.22 : 0.14)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: sprite.ink }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
        Rectangle {
            x: parent.beamX
            y: 4
            width: 1.4
            height: 56
            color: sprite.ink
            opacity: sprite.alert ? 0.62 : (sprite.hovered || sprite.active ? 0.42 : 0.28)
        }
        Rectangle {
            x: parent.beamX - 2
            y: 2
            width: 5.4
            height: 1.5
            color: sprite.ink
            opacity: sprite.alert || sprite.hovered || sprite.active ? 0.65 : 0.35
        }
        Rectangle {
            x: parent.beamX - 2
            y: 60.5
            width: 5.4
            height: 1.5
            color: sprite.ink
            opacity: sprite.alert || sprite.hovered || sprite.active ? 0.65 : 0.35
        }
    }

    // Leech load aura & rising energy siphon ticks beneath its 4 fangs
    Item {
        visible: sprite.safeBranch === 2 && sprite.liveMotion
        anchors.fill: parent

        Rectangle {
            anchors.centerIn: parent
            width: 54 + 6 * sprite.smoothLoad
            height: 46 + 8 * sprite.smoothLoad
            radius: 14
            color: sprite.ink
            opacity: (0.04 + 0.16 * sprite.smoothLoad) * (0.65 + 0.35 * sprite.leechPulse)
        }

        Repeater {
            model: 4
            Rectangle {
                required property int index
                readonly property real u: ((sprite.leechPhase * 0.22 + index * 0.27) % 1 + 1) % 1
                x: 19 + index * 8 + 0.5
                y: 61 - u * 16
                width: 3
                height: 3 + 2.5 * sprite.smoothLoad
                color: index % 2 === 0 ? sprite.ink : "#ffe9df"
                opacity: (0.14 + 0.72 * sprite.smoothLoad) * Math.sin(u * Math.PI)
            }
        }
    }

    // Wraith spectral phase echoes (left & right split silhouettes)
    Shape {
        visible: sprite.safeBranch === 0 && sprite.wraithPhase > 0.01
        x: 3 + sprite.wraithLeanX - (2.2 + 3.8 * sprite.wraithPhase) + sprite.wraithJitter * 0.55
        y: 10 + sprite.spriteOffsetY - 0.6 * sprite.wraithPhase
        opacity: 0.36 * sprite.wraithPhase
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillColor: "#e1f4ff"
            PathSvg { path: sprite.silhouettePath }
        }
    }
    Shape {
        visible: sprite.safeBranch === 0 && sprite.wraithPhase > 0.01
        x: 3 + sprite.wraithLeanX + (2.2 + 3.8 * sprite.wraithPhase) - sprite.wraithJitter * 0.48
        y: 10 + sprite.spriteOffsetY + 0.6 * sprite.wraithPhase
        opacity: 0.30 * sprite.wraithPhase
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillColor: sprite.ink
            PathSvg { path: sprite.silhouettePath }
        }
    }

    // Main pixel-art daemon silhouette
    Item {
        id: body
        x: 3 + sprite.spriteOffsetX
        y: 10 + sprite.spriteOffsetY
        width: 60
        height: sprite.safeBranch === 2 ? 40 : 44
        opacity: sprite.safeBranch === 0 ? (1.0 - 0.42 * sprite.wraithPhase) : 1.0

        transform: Scale {
            origin.x: 30
            origin.y: body.height * 0.5
            xScale: sprite.leechScaleX
            yScale: sprite.leechScaleY
        }

        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillColor: sprite.ink
                PathSvg { path: sprite.silhouettePath }
            }
        }

        // Ghost (branch 1): cursor-tracking & scanning pupils inside the two 8x8 eye sockets
        Repeater {
            model: sprite.safeBranch === 1 && !sprite.dead ? 2 : 0
            Item {
                required property int index
                x: index === 0 ? 16 : 36
                y: 16
                width: 8
                height: 8
                clip: true

                Rectangle {
                    width: 3.6
                    height: 3.6 * sprite.ghostBlink
                    x: 2.2 + sprite.smoothGazeX * 1.95
                    y: (8 - height) * 0.5 + sprite.smoothGazeY * 1.95
                    color: sprite.alert ? "#ffe9df" : "#e1f4ff"
                    opacity: sprite.liveMotion ? 0.94 : (sprite.retired ? 0.0 : 0.48)
                }

                // Upper eyelid during quick blink
                Rectangle {
                    visible: sprite.ghostBlink < 0.98
                    width: 8
                    height: 8 * (1 - sprite.ghostBlink)
                    color: sprite.ink
                }
            }
        }

        // Leech (branch 2): glowing eyes that intensify with load
        Repeater {
            model: sprite.safeBranch === 2 && sprite.liveMotion ? 2 : 0
            Rectangle {
                required property int index
                x: index === 0 ? 18 : 38
                y: 16
                width: 4
                height: 4
                color: "#ffe9df"
                opacity: (0.12 + 0.78 * sprite.smoothLoad) * (0.65 + 0.35 * sprite.leechPulse)
            }
        }
    }

    // Wraith phase-slice scan slivers across the portrait well
    Repeater {
        model: sprite.safeBranch === 0 && sprite.wraithPhase > 0.05 ? 2 : 0
        Rectangle {
            required property int index
            x: 2
            y: 10 + (((sprite.clock * (index === 0 ? 38 : -29) + index * 24) % 44) + 44) % 44
            width: 62
            height: index === 0 ? 1.5 : 2
            color: index === 0 ? "#e1f4ff" : sprite.ink
            opacity: 0.48 * sprite.wraithPhase
        }
    }
}
