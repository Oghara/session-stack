pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "DaemonArt.js" as Art

// One portrait definition for the card, the header stunts and the victory crew.
Item {
    id: sprite
    required property int branch
    required property color ink
    property bool animate: false
    property bool dead: false
    property bool retired: false
    property int repairs: 0
    property bool active: false
    property bool alert: false
    property real load: 0
    property real jump: 0
    property real fatigue: 0
    property bool vanish: false
    property real pointerX: -9999
    property real pointerY: -9999
    // Optional encounter-driven cues; external callers (encore/skull/extraction) omit these.
    property real damage: 0
    property real hit: 0
    property real rebuild: 1
    property bool targeted: false
    property bool casting: false
    property bool replaced: false
    property real challenge: -1
    width: 88; height: width

    readonly property bool live: animate && visible && !dead && !retired
    readonly property int safeBranch: Math.max(0, Math.min(2, branch))
    readonly property color black: "#030913"
    readonly property color light: dead ? "#ffc2ab" : safeBranch === 2 ? "#f8eaff" : "#e4fcff"
    readonly property color middle: dead ? "#a94342" : ["#237097", "#5a54aa", "#ac398d"][safeBranch]
    readonly property color shade: dead ? "#582639" : ["#13516c", "#234890", "#4d2e8c"][safeBranch]
    readonly property color copper: "#ffb978"
    readonly property color copperBright: "#ffe2bd"
    readonly property color warnInk: "#ffb44b"
    readonly property color dangerInk: "#ff6b6b"
    readonly property var colors: [black, shade, middle, ink, light]
    readonly property var layers: Art.portraits[safeBranch]
    readonly property var scarSet: Art.scars[safeBranch]
    readonly property bool tracking: pointerX > -5000 && !alert && !targeted
    readonly property real gazeX: tracking ? pointerX / Math.hypot(pointerX, pointerY, 95)
        : targeted ? (safeBranch === 1 ? -0.65 : 0.65)
        : Math.sin(clock * (alert ? 4 : 1.5))
    readonly property real gazeY: tracking ? pointerY / Math.hypot(pointerX, pointerY, 95)
        : targeted ? -0.25
        : .24 * Math.cos(clock * 1.4)
    property real clock: 0
    property real beat: 0
    property real energy: 0
    property real flicker: 0

    readonly property real dmg: dead ? 1 : Math.max(0, Math.min(1, damage))
    readonly property real impact: Math.max(0, Math.min(1, hit))
    readonly property real mounting: Math.max(0, Math.min(1, 1 - rebuild))
    readonly property int markLevel: dead ? 0 : Math.min(3, repairs + (replaced ? 1 : 0))
    // Effective load works even when animate is false (static/sampled snapshots).
    readonly property real effectiveEnergy: live ? energy : Math.max(0, Math.min(1, load))

    // Wraith's phase split activates on ambient cycle, casting, damage, hit, or rebuild.
    readonly property real ambientPhase: live && safeBranch === 0
        ? Math.max(flicker, Math.sin(Math.PI * Math.min(1, (clock % 5.2) / .58)))
        : 0
    readonly property real phase: safeBranch === 0
        ? Math.max(ambientPhase, casting && !dead ? .42 : 0, dmg * .78, impact, mounting * .85)
        : 0
    // A twice-repaired image occasionally loses a single scan band while live.
    readonly property real dropout: live && repairs >= 2 && !alert && !targeted
        ? Math.sin(Math.PI * Math.min(1, ((clock + 3.3 * safeBranch + 5.2) % 11) / .23)) : 0
    readonly property real breath: live ? Math.sin(clock * 2.7 + safeBranch) : 0

    // Sampleable character-specific hit flinch (no high-frequency tremor when !animate).
    readonly property real flinchX: impact * (safeBranch === 0 ? -1.4 : safeBranch === 1 ? 1.1 : -0.9)
    readonly property real flinchY: impact * (safeBranch === 1 ? 1.0 : safeBranch === 2 ? -0.9 : 0.4)
    readonly property real flinchRot: impact * (safeBranch === 0 ? -7 : safeBranch === 1 ? 5 : -10)
        + (dead ? (safeBranch === 0 ? -4 : safeBranch === 1 ? 3 : -6) : 0)

    onActiveChanged: if (active && live && safeBranch === 0) flicker = 1
    FrameAnimation {
        running: sprite.live
        onTriggered: {
            const dt = Math.min(.05, frameTime);
            sprite.clock += dt;
            if (sprite.safeBranch === 0) sprite.flicker = Math.max(0, sprite.flicker - dt * 1.85);
            if (sprite.safeBranch === 2) {
                sprite.energy += (sprite.load - sprite.energy) * Math.min(1, dt * 7);
                sprite.beat += dt * (3.7 + 11 * sprite.energy + (sprite.casting ? 4 : 0));
            }
        }
    }

    // CurveRenderer leaves dark seams between adjacent rows of pixel art.
    component PixelPath: SwitchboardPath {
        preferredRendererType: Shape.GeometryRenderer
        stroke: "transparent"
        thickness: 0
    }

    Item {
        id: character
        width: 24; height: 24
        x: (sprite.width - 24) / 2 + sprite.width * (sprite.flinchX / 24)
        y: (sprite.height - 24) / 2 + sprite.height * (.019 * sprite.breath - .095 * sprite.jump + .09 * sprite.fatigue + sprite.flinchY / 24)
        scale: Math.min(sprite.width, sprite.height) / 24
        rotation: 8 * sprite.fatigue + (sprite.safeBranch === 0 ? -7 : 7) * sprite.jump + sprite.flinchRot
        opacity: sprite.vanish ? 0 : (1 - .32 * sprite.mounting)
        Behavior on opacity { enabled: sprite.live; NumberAnimation { duration: 90 } }

        // Wraith: phase-shift hologram ghosts (cyan/white when phasing/casting, crimson desync under fire/hit).
        Repeater {
            model: sprite.safeBranch === 0 ? 2 : 0
            PixelPath {
                required property int index
                visible: sprite.phase > .01 || sprite.dead
                readonly property real spread: sprite.dead ? 1.15 : (1.7 + 1.8 * sprite.mounting + 1.1 * sprite.impact) * sprite.phase
                x: (index ? 1 : -1) * spread
                y: sprite.dead ? (index ? .5 : -.5) : 0
                path: sprite.layers[3]
                fill: (sprite.dmg > .2 || sprite.impact > .1 || sprite.dead)
                    ? (index ? sprite.dangerInk : sprite.light)
                    : (index ? sprite.middle : sprite.light)
                opacity: sprite.dead ? .30 : .55 * sprite.phase
            }
        }

        // Leech: packets stream into the jaw while working, flooding or covering crew.
        Repeater {
            model: sprite.safeBranch === 2 && sprite.live ? 3 : 0
            Rectangle {
                required property int index
                readonly property real rise: (sprite.beat * .18 + index / 3) % 1
                width: 1; height: 1 + sprite.effectiveEnergy * 1.2
                x: 8.5 + 3 * index; y: 23 - 5.5 * rise
                color: sprite.targeted ? sprite.dangerInk : (index === 1 ? sprite.light : sprite.ink)
                opacity: Math.sin(Math.PI * rise) * Math.max(sprite.effectiveEnergy, sprite.casting ? .75 : 0)
            }
        }

        // Leech: articulated wings with damage crimp, asymmetric broken death droop, and copper strut splice.
        Repeater {
            model: sprite.safeBranch === 2 ? 2 : 0
            Item {
                id: wing
                required property int index
                x: index ? 18 : 6; y: 13
                transform: Scale { xScale: wing.index ? -1 : 1 }
                Item {
                    readonly property real beatAngle: sprite.live
                        ? Math.sin(sprite.beat) * (9 + 15 * sprite.effectiveEnergy + (sprite.casting ? 5 : 0))
                        : (sprite.casting ? 12 : 0)
                    readonly property real damageCrimp: !sprite.dead && sprite.dmg > 0
                        ? (wing.index ? -26 * sprite.dmg : 12 * sprite.dmg)
                        : 0
                    rotation: sprite.dead
                        ? (wing.index ? -38 : -17)
                        : sprite.retired ? -22
                        : sprite.mounting > 0 ? -44 * sprite.mounting
                        : -21 * sprite.fatigue + beatAngle + damageCrimp - sprite.impact * (wing.index ? 18 : -10)
                    PixelPath {
                        path: "M0 -3H-1V-4H-3V-5H-5V3H-4V2H-2V3H-1V4H1V-3Z"
                        fill: sprite.middle
                    }
                    PixelPath {
                        path: "M0 -2H-2V-3H-4V1H-3V0H-1V1H0Z"
                        fill: sprite.shade
                    }
                    PixelPath {
                        path: "M0 -3H-1V-4H-3V-5H-5V-2H-4V-4H-3V-3H-1V-2H0Z"
                        fill: sprite.ink
                    }
                    // Persistent copper wing-strut splice on left wing after recovery.
                    PixelPath {
                        visible: wing.index === 0 && sprite.markLevel >= 1 && !sprite.dead
                        path: "M-4 -3h1v4h-1ZM-3 -1h2v1h-2Z"
                        fill: sprite.copper
                    }
                    // Overclocked wingtip nodes at veteran repair tier.
                    PixelPath {
                        visible: sprite.markLevel >= 3 && !sprite.dead
                        path: "M-5 -5h1v2h-1Z"
                        fill: sprite.copperBright
                    }
                    // Overload crackle on right wingtip under fire.
                    PixelPath {
                        visible: wing.index === 1 && !sprite.dead && (sprite.dmg > .2 || sprite.impact > .1)
                        path: "M-5 -4h1v2h-1ZM-3 1h1v2h-1Z"
                        fill: sprite.dangerInk
                        opacity: Math.max(sprite.dmg, sprite.impact)
                    }
                }
            }
        }

        // Core 5-layer vector pixel portrait.
        Item {
            id: face
            x: sprite.safeBranch === 0
                ? (sprite.live ? sprite.phase * Math.sin(sprite.clock * 44) * .9 : sprite.impact * -1.2)
                : 0
            opacity: sprite.safeBranch === 0 ? 1 - .22 * sprite.phase : 1
            Repeater {
                model: 5
                PixelPath {
                    required property int index
                    path: sprite.layers[index]
                    fill: sprite.colors[index]
                }
            }
        }

        // Persistent character-specific repair scars & veteran marks (when alive).
        Item {
            visible: sprite.markLevel > 0 && !sprite.dead
            PixelPath {
                visible: sprite.markLevel >= 1
                path: sprite.scarSet.patch
                fill: sprite.copper
            }
            PixelPath {
                visible: sprite.markLevel >= 2
                path: sprite.scarSet.seam
                fill: sprite.copperBright
                opacity: .92
            }
            PixelPath {
                visible: sprite.markLevel >= 3
                path: sprite.scarSet.veteran
                fill: sprite.copperBright
                opacity: .85
            }
        }

        // Twice-repaired dropout scanline (gated by live).
        PixelPath {
            visible: sprite.dropout > .01
            x: sprite.dropout * 1.5
            opacity: sprite.dropout
            path: "M2 9H24V10H2ZM4 12H20V13H4Z"
            fill: sprite.shade
        }

        // Wraith: expressive fox eyes, dead visor cross-slits, and horizontal signal-shear tears.
        Item {
            visible: sprite.safeBranch === 0
            // Alert / casting / targeted eye flare.
            PixelPath {
                visible: !sprite.dead && (sprite.alert || sprite.casting || sprite.targeted || sprite.active)
                path: "M6 12h2v1H6ZM8 13h2v1H8ZM16 12h2v1h-2ZM14 13h2v1h-2Z"
                fill: sprite.targeted ? sprite.dangerInk : sprite.casting ? sprite.light : sprite.ink
                opacity: sprite.targeted || sprite.casting ? .95 : .65
            }
            // Dead blanked X-slit visor fracture.
            PixelPath {
                visible: sprite.dead
                path: "M6 11h1v1H6ZM8 13h1v1H8ZM8 11h1v1H8ZM6 13h1v1H6ZM15 11h1v1h-1ZM17 13h1v1h-1ZM17 11h1v1h-1ZM15 13h1v1h-1Z"
                fill: sprite.black
            }
            // Displaced interference mask bands on phase, damage, or hit.
            Item {
                visible: sprite.phase > .01 || sprite.dmg > .15
                opacity: Math.max(sprite.phase, sprite.dmg * .85)
                PixelPath {
                    x: sprite.live ? Math.sin(sprite.clock * 37) : (sprite.dmg > .15 ? -1.1 * sprite.dmg : .8)
                    path: "M0 10h8v1H0ZM14 14h10v1H14ZM4 18h6v1H4Z"
                    fill: sprite.dmg > .2 || sprite.dead ? sprite.dangerInk : sprite.ink
                }
                PixelPath {
                    x: sprite.dmg > .15 ? 1.2 * sprite.dmg : 0
                    path: "M12 9h11v.6H12ZM1 15h13v.7H1Z"
                    fill: sprite.black
                }
            }
        }

        // Ghost: optical iris with targeting reticle, focus dilation, shattered dead lens, and rebuild shutter.
        Item {
            id: iris
            visible: sprite.safeBranch === 1
            // The real Ghost answers Wraith with two blinks. The duplicate
            // has no challenge signal and simply stares back.
            readonly property real blink: sprite.challenge >= 0
                ? (Math.abs(sprite.challenge-.1)<.05 || Math.abs(sprite.challenge-.3)<.05 ? .12 : 1)
                : sprite.live && !sprite.alert && !sprite.targeted
                ? 1 - .95 * Math.sin(Math.PI * Math.min(1, ((sprite.clock + 1.1) % 4.7) / .16))
                : 1
            readonly property real shutterY: sprite.dead ? .62
                : sprite.mounting > 0 ? .18 + .82 * (1 - sprite.mounting)
                : blink
            readonly property real focusScale: sprite.targeted || sprite.alert ? .78 : sprite.casting ? 1.1 : 1
            transform: Scale { origin.y: 11.5; yScale: iris.shutterY }
            // Outer optical bezel.
            PixelPath {
                path: "M9 8H15V9H16V10H17V13H16V14H15V15H9V14H8V13H7V10H8V9H9Z"
                fill: sprite.dead ? "#4c1b28"
                    : sprite.targeted ? sprite.dangerInk
                    : sprite.alert ? sprite.warnInk
                    : sprite.ink
            }
            // Sclera / optical lens dome.
            PixelPath {
                path: "M9 9H15V10H16V13H15V14H9V13H8V10H9Z"
                fill: sprite.dead ? "#261019" : sprite.light
            }
            // Moving pupil assembly.
            Item {
                visible: !sprite.dead
                x: sprite.live ? sprite.gazeX * 1.65 : (sprite.targeted ? sprite.gazeX * 1.3 : 0)
                y: sprite.live ? sprite.gazeY * .85 : (sprite.targeted ? sprite.gazeY * .7 : 0)
                Behavior on x { enabled: sprite.live; SmoothedAnimation { velocity: 15 } }
                Behavior on y { enabled: sprite.live; SmoothedAnimation { velocity: 10 } }
                Item {
                    x: 12; y: 11.5
                    scale: iris.focusScale
                    PixelPath { path: "M-2 -2h4v4h-4Z"; fill: sprite.targeted ? sprite.dangerInk : sprite.middle }
                    PixelPath { path: "M-1.5 -1.5h3v3h-3Z"; fill: sprite.black }
                    PixelPath { path: "M0 -1.5h1.5v1.5H0Z"; fill: sprite.light }
                }
            }
            // Dead collapsed optical core + dim ember.
            PixelPath {
                visible: sprite.dead
                path: "M10.5 10h3v3h-3Z"
                fill: sprite.black
            }
            PixelPath {
                visible: sprite.dead
                path: "M11.5 11h1v1h-1Z"
                fill: sprite.dangerInk
                opacity: .85
            }
            // Targeting reticle ticks around the lens during alert / targeted / casting.
            SwitchboardPath {
                visible: !sprite.dead && (sprite.alert || sprite.targeted || sprite.casting)
                path: "M6.5 9.5H5.2M17.5 9.5H18.8M6.5 13.5H5.2M17.5 13.5H18.8M12 7.2V5.8M12 15.8V17.2"
                stroke: sprite.targeted ? sprite.dangerInk : sprite.alert ? sprite.warnInk : sprite.light
                thickness: .7
                opacity: sprite.targeted ? 1 : .85
            }
            // Radial lens shatter cracks (hairline starts above 45% damage, full spiderweb on death).
            SwitchboardPath {
                visible: sprite.dead || sprite.dmg > .45
                path: sprite.dead
                    ? "M12 11.5L7.5 9M12 11.5L16.5 9.2M12 11.5L15.8 14.5M12 11.5L8.2 14.4M12 11.5L12.5 8"
                    : "M12 11.5L8.5 9.5M12 11.5L15.4 13.8"
                stroke: sprite.dead ? "#ffc4b8" : sprite.dangerInk
                thickness: .65
                opacity: sprite.dead ? .92 : (sprite.dmg - .45) * 1.5
            }
        }

        // Leech: eyes, hinged jaw, fangs, defiant damage flare, and burnt-out dead sockets.
        Item {
            visible: sprite.safeBranch === 2
            readonly property real pulse: sprite.live ? .5 + .5 * Math.sin(sprite.beat) : (sprite.casting ? .8 : 0)
            readonly property real jawDrop: sprite.dead ? 1.5
                : sprite.dmg > .2 ? .8 + 1.3 * sprite.dmg
                : pulse * (.45 + 1.3 * sprite.effectiveEnergy + (sprite.casting ? .65 : 0))
            // Eyes (bright normal, crimson flare under fire, dim burnt sockets when dead).
            PixelPath {
                path: "M7.5 10.75H9.5V12H11V13H8V12H7.5ZM16.5 10.75H14.5V12H13V13H16V12H16.5Z"
                fill: sprite.dead ? "#3d1624" : sprite.targeted ? sprite.dangerInk : sprite.light
                opacity: sprite.dead ? .9 : sprite.fatigue > .55 ? .32 : 1
            }
            PixelPath {
                visible: sprite.dead
                path: "M8.5 11.5h1v.75h-1ZM14.5 11.5h1v.75h-1Z"
                fill: sprite.dangerInk
                opacity: .55
            }
            // Hinged lower jaw.
            PixelPath {
                y: parent.jawDrop
                path: "M7 17H9V18H15V17H17V19H15V20H9V19H7Z"
                fill: sprite.middle
            }
            // Fangs.
            PixelPath {
                path: "M8 15H10V19H9V18H8ZM16 15H14V19H15V18H16Z"
                fill: sprite.dead ? "#9a5c64" : sprite.light
            }
            // Inner mouth siphon core.
            PixelPath {
                visible: !sprite.dead
                path: "M11 16h2v1h-2Z"
                fill: sprite.targeted ? sprite.dangerInk : sprite.casting ? "#ffd0ff" : "#ff83c5"
                opacity: .4 + .6 * Math.max(parent.pulse, sprite.dmg)
            }
        }

        // Reconstruction scan sweep across the 24x24 portrait during PID reload.
        Rectangle {
            visible: sprite.mounting > .02 && !sprite.dead
            x: 1; y: 2 + 20 * (1 - sprite.mounting)
            width: 22; height: 1.2
            color: sprite.light
            opacity: .85 * Math.sin(Math.PI * sprite.mounting)
        }
    }
}
