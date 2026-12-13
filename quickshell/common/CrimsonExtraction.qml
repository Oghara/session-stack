pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline
import "CrimsonDeck.js" as Art

// The winning program signs the top plate. Only the current ending allocates
// fragments, and all positions can be reproduced by seeking the scene.
Item {
    id: effect
    required property var frame
    required property bool animate
    readonly property string kind: frame.payoff
    readonly property real age: frame.t - Timeline.relayBreached
    readonly property real phase: animate ? Timeline.span(age, 0, Timeline.sessionReady - Timeline.relayBreached) : 1
    readonly property int hero: ["spoof", "hijack", "swarm"].indexOf(kind)
    readonly property color ink: hero < 0 ? Theme.ink : Art.branchInk(hero)
    visible: frame.encore

    CrimsonSprite {
        visible: effect.hero >= 0
        branch: Math.max(0, effect.hero)
        ink: effect.ink; width: 76
        x: -38; y: -37 - 13 * Math.sin(Math.PI * effect.phase)
        scale: .65 + .35 * Timeline.span(effect.phase, 0, .35)
    }
    SwitchboardPath {
        visible: effect.hero < 0
        path: "M-32 -19L0 -37L32 -19V19L0 37L-32 19ZM-16 0L-4 12L17 -11"
        stroke: effect.ink; fill: Theme.terminal.base; thickness: 4
        scale: .65 + .35 * Timeline.span(effect.phase, 0, .35)
    }
    SwitchboardPath {
        visible: effect.kind === "spoof"
        x: 17 + 65 * (1 - effect.phase); y: -32 - effect.phase * 21
        rotation: 28 * effect.phase
        scale: .6
        path: "M0 0H66V50H52V20L36 50H30L14 20V50H0ZM21 9L33 29L45 9Z"
        fill: Theme.host; stroke: Theme.background; thickness: 3
    }
    Repeater {
        model: effect.animate && effect.phase < 1 ? (effect.kind === "swarm" ? 36 :
            effect.kind === "shatter" ? 20 : 6) : 0
        Rectangle {
            required property int index
            readonly property real wave: Timeline.span(effect.age, index % 6 * .07, 1.32)
            readonly property real angle: index * 2.4 + (effect.kind === "swarm" ? wave * 4 : 0)
            readonly property real reach: effect.kind === "swarm" ? 160 - 125 * wave : 38 + 125 * wave
            x: Math.cos(angle) * reach
            y: Math.sin(angle) * reach * .64
            rotation: angle * 57.3 + wave * 80
            color: effect.kind === "shatter" ? Theme.danger : effect.ink
            opacity: Math.sin(wave * Math.PI)
            width: effect.kind === "swarm" ? 6 : 12; height: 4
        }
    }
    DeckText {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 39; height: 30
        Rectangle {
            z: -1; color: Theme.terminal.base; border.color: effect.ink
            anchors.fill: parent; anchors.leftMargin: -10; anchors.rightMargin: -10
        }
        font.pixelSize: 20; font.family: Theme.pixel
        color: effect.ink
        opacity: Timeline.span(effect.phase, .14, .52)
        text: ({clean:"CLEAN EXIT", rescue:"CREW SAFE", shatter:"ICE BROKEN",
                spoof:"ID CLONED", hijack:"GHOST OS", swarm:"RELAY DOWN"})[effect.kind] || ""
    }
}
