pragma ComponentBehavior: Bound
import QtQuick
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
    width: 88; height: width

    readonly property bool live: animate && visible && !dead && !retired
    readonly property color black: "#030913"
    readonly property color light: dead ? "#ffc2ab" : branch===2 ? "#f8eaff" : "#e4fcff"
    readonly property color middle: dead ? "#a94342" : ["#2392ae","#427de0","#8e56df"][branch]
    readonly property color shade: dead ? "#582639" : ["#13516c","#234890","#4d2e8c"][branch]
    readonly property var colors: [black, shade, middle, ink, light]
    readonly property var layers: Art.portraits[branch]
    readonly property bool tracking: pointerX > -5000 && !alert
    readonly property real gazeX: tracking ? pointerX / Math.hypot(pointerX,pointerY,95) : Math.sin(clock*(alert ? 4 : 1.5))
    readonly property real gazeY: tracking ? pointerY / Math.hypot(pointerX,pointerY,95) : .24*Math.cos(clock*1.4)
    property real clock: 0
    property real beat: 0
    property real energy: 0
    property real flicker: 0
    readonly property real phase: live && branch===0 ? Math.max(flicker,
        Math.sin(Math.PI*Math.min(1,(clock%5.2)/.58))) : 0
    // A twice-repaired image occasionally loses a single scan band.
    readonly property real dropout: live && repairs >= 2 && !alert
        ? Math.sin(Math.PI * Math.min(1, ((clock + 3.3 * branch + 5.2) % 11) / .23)) : 0
    readonly property real breath: live ? Math.sin(clock*2.7+branch) : 0

    onActiveChanged: if (active && live && branch===0) flicker=1
    FrameAnimation {
        running: sprite.live
        onTriggered: {
            const dt=Math.min(.05,frameTime);
            sprite.clock+=dt;
            if (sprite.branch===0) sprite.flicker=Math.max(0,sprite.flicker-dt*1.85);
            if (sprite.branch===2) {
                sprite.energy+=(sprite.load-sprite.energy)*Math.min(1,dt*7);
                sprite.beat+=dt*(3.7+11*sprite.energy);
            }
        }
    }

    component PixelPath: SwitchboardPath { stroke:"transparent"; thickness:0 }

    Item {
        id: character
        width:24; height:24
        x:(sprite.width-24)/2
        y:(sprite.height-24)/2 + sprite.height*(.019*sprite.breath-.095*sprite.jump+.09*sprite.fatigue)
        scale:Math.min(sprite.width,sprite.height)/24
        rotation:8*sprite.fatigue+(sprite.branch===0 ? -7 : 7)*sprite.jump
        opacity:sprite.vanish ? 0 : 1
        Behavior on opacity { enabled:sprite.live; NumberAnimation { duration:90 } }

        // Two short, offset afterimages leave the ears and cheek tufts readable.
        Repeater {
            model:sprite.branch===0 ? 2 : 0
            PixelPath {
                required property int index
                visible:sprite.phase>.01
                x:(index ? 1 : -1)*2*sprite.phase
                path:sprite.layers[3]
                fill:index ? sprite.middle : sprite.light
                opacity:.55*sprite.phase
            }
        }
        // Packets stream into the jaw while Leech is working.
        Repeater {
            model:sprite.branch===2 && sprite.live ? 3 : 0
            Rectangle {
                required property int index
                readonly property real rise: (sprite.beat*.18+index/3)%1
                width:1; height:1+sprite.energy
                x:8.5+3*index; y:23-5*rise
                color:index===1 ? sprite.light : sprite.ink
                opacity:Math.sin(Math.PI*rise)*sprite.energy
            }
        }
        // Each wing is hinged at its root. The beat follows swarm load.
        Repeater {
            model:sprite.branch===2 ? 2 : 0
            Item {
                id: wing
                required property int index
                x:index ? 18 : 6; y:13
                transform: Scale { xScale:wing.index ? -1 : 1 }
                Item {
                    rotation:sprite.dead || sprite.retired ? -22 :
                             -21*sprite.fatigue+(sprite.live ? Math.sin(sprite.beat)*(9+15*sprite.energy) : 0)
                    PixelPath {
                        path:"M0 -3H-1V-4H-3V-5H-5V3H-4V2H-2V3H-1V4H1V-3Z"
                        fill:sprite.middle
                    }
                    PixelPath {
                        path:"M0 -2H-2V-3H-4V1H-3V0H-1V1H0Z"
                        fill:sprite.shade
                    }
                    PixelPath {
                        path:"M0 -3H-1V-4H-3V-5H-5V-2H-4V-4H-3V-3H-1V-2H0Z"
                        fill:sprite.ink
                    }
                }
            }
        }
        Item {
            id: face
            x:sprite.phase*Math.sin(sprite.clock*44)*.9
            opacity:1-.26*sprite.phase
            Repeater {
                model:5
                PixelPath {
                    required property int index
                    path:sprite.layers[index]
                    fill:sprite.colors[index]
                }
            }
        }

        PixelPath {
            visible: sprite.dropout > .01
            x: sprite.dropout * 1.5
            opacity: sprite.dropout
            path:"M2 9H24V10H2ZM4 12H20V13H4Z"
            fill: sprite.shade
        }
        // Wraith's mask breaks into displaced bands for a split second.
        Item {
            visible:sprite.branch===0 && sprite.phase>.01
            opacity:sprite.phase
            PixelPath {
                x:Math.sin(sprite.clock*37)
                path:"M0 10h8v1H0ZM14 14h10v1H14ZM4 18h6v1H4Z"
                fill:sprite.ink
            }
            PixelPath { path:"M12 9h11v.6H12ZM1 15h13v.7H1Z"; fill:sprite.black }
        }
        // Ghost's iris moves independently of the hood.
        Item {
            id: iris
            visible:sprite.branch===1
            readonly property real blink: sprite.live && !sprite.alert ?
                1-.95*Math.sin(Math.PI*Math.min(1,((sprite.clock+1.1)%4.7)/.16)) : 1
            transform: Scale { origin.y:11.5; yScale:iris.blink }
            PixelPath {
                path:"M9 8H15V9H16V10H17V13H16V14H15V15H9V14H8V13H7V10H8V9H9Z"
                fill:sprite.alert ? "#ffb44b" : sprite.ink
            }
            PixelPath { path:"M9 9H15V10H16V13H15V14H9V13H8V10H9Z"; fill:sprite.light }
            Item {
                x:sprite.live ? sprite.gazeX*1.65 : 0
                y:sprite.live ? sprite.gazeY*.85 : 0
                Behavior on x { enabled:sprite.live; SmoothedAnimation { velocity:15 } }
                Behavior on y { enabled:sprite.live; SmoothedAnimation { velocity:10 } }
                PixelPath { path:"M10 9.5h4v4h-4Z"; fill:sprite.middle }
                PixelPath { path:"M10.5 10h3v3h-3Z"; fill:sprite.black }
                PixelPath { path:"M12 10h1.5v1.5H12Z"; fill:sprite.light }
            }
        }
        Item {
            visible:sprite.branch===2
            readonly property real pulse: sprite.live ? .5+.5*Math.sin(sprite.beat) : 0
            PixelPath {
                path:"M7.5 10.75H9.5V12H11V13H8V12H7.5ZM16.5 10.75H14.5V12H13V13H16V12H16.5Z"
                fill:sprite.light
                opacity:sprite.fatigue>.55 ? .32 : 1
            }
            PixelPath {
                y:parent.pulse*(.45+1.3*sprite.energy)
                path:"M7 17H9V18H15V17H17V19H15V20H9V19H7Z"
                fill:sprite.middle
            }
            PixelPath { path:"M8 15H10V19H9V18H8ZM16 15H14V19H15V18H16Z"; fill:sprite.light }
            PixelPath {
                path:"M11 16h2v1h-2Z"; fill:"#ff83c5"
                opacity:.4+.6*parent.pulse
            }
        }
    }
}
