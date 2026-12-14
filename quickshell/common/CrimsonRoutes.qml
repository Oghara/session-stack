pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "CrimsonDeck.js" as Art
import "Timeline.js" as Timeline

Item {
    id: routes
    required property var layout
    required property var frame
    required property bool animate
    property bool cinematic: animate
    required property int watched
    readonly property real rail: layout.rail
    readonly property var deck: layout.deck
    required property bool inspecting
    readonly property var network: frame.route
    readonly property color ink: inspecting ? Theme.terminal.text : Theme.ink
    readonly property real t: frame.t
    readonly property real on: frame.state===1 ? Timeline.span(t,.02,.4) : 1

    // The local rail stays powered even with the external link severed.
    Item {
        id:localRail
        opacity:routes.on
        x:800; y:routes.rail
        readonly property real reach:650+routes.layout.spread
        Repeater {
            model:2
            Item {
                id:side
                required property int index
                transform: Scale { xScale:side.index===0 ? -1 : 1 }
                Rectangle { x:136; y:-1; width:localRail.reach-136; height:2; color:routes.ink; opacity:.72 }
                SwitchboardPath {
                    x:142; path:"M0 5l5 -10M8 5l5 -10M16 5l5 -10"
                    stroke:routes.ink; thickness:2.4
                }
            }
        }
        SwitchboardPath {
            path:"M-136 -5l8 -8H136V5l-8 8H-136Z"
            fill:Theme.terminal.base; stroke:routes.ink; thickness:routes.inspecting ? 2.4 : 1.4
        }
        DeckText {
            anchors.centerIn:parent; color:routes.ink; font.pixelSize:15; font.letterSpacing:1.2
            text:"DECK  //  "+(routes.frame.held?"RELEASED":routes.network.sealed?"LOCAL ONLY":
                 routes.network.patch>0 && routes.network.uplink<1?"AUX BRIDGE":
                 routes.network.traced?"TRACE  "+routes.frame.hops+"/3":
                 routes.network.uplink<1?"LINKING":routes.frame.hops+" HOPS  "+routes.network.ms+" ms")
        }
    }

    // One uplink on each side of the chassis, both on the same route.
    // The two left cards share a trunk. The separate right socket is the
    // emergency bridge, which only connects after the operator deploys it.
    Repeater {
        model:3
        Item {
            id: cable
            required property int index
            readonly property bool spare:index===2
            readonly property int dir:index===0 ? 1 : -1
            readonly property int slot:spare ? 3 : index
            readonly property real lane:[94,1506,1474][index]-dir*routes.layout.margin
            readonly property real sx:routes.layout.cards[slot]+[-4,280,275][index]-(spare && routes.cinematic ? 9*routes.network.patch : 0)
            readonly property real sy:routes.layout.boardY+routes.layout.boardScale*(routes.layout.rows[spare?1:0]+40)
            readonly property real split:routes.layout.boardY+routes.layout.boardScale*(routes.layout.rows[1]+40)
            readonly property real dx:[150,1450,1391][index]-dir*routes.layout.spread
            readonly property bool hot:spare ? routes.network.patch>0 : routes.inspecting ||
                routes.watched===index || (index===0 && routes.watched===2)
            readonly property color pen:spare ? Theme.ink : routes.network.traced ? Theme.danger : routes.ink
            readonly property real extent:spare ? Math.min(1,routes.network.patch*1.7) : routes.network.uplink
            readonly property string line:"M"+dx+" "+routes.rail+(spare?"l12 -12":"")+
                "H"+(lane+dir*11)+"l"+(-dir*11)+" -11V"+(sy+16)+"l"+(dir*16)+" -16H"+sx
            Rectangle {
                x:cable.dx-4; y:routes.rail-4; width:8; height:8; color:Theme.terminal.base
                border.color:cable.extent>0 ? cable.pen : Theme.ink; border.width:1.6
                opacity:routes.on
            }
            Item {
                // Retract to the deck, leaving a gap at the daemon sockets.
                clip:true
                x:Math.min(cable.lane,cable.sx,cable.dx)-18
                width:Math.max(cable.lane,cable.sx,cable.dx)-x+18
                height:(routes.rail-cable.sy+32)*cable.extent
                y:routes.rail+12-height
                visible:cable.extent>0
                CrimsonLink {
                    x:-parent.x; y:-parent.y; route:cable.line
                    ink:cable.pen; hot:cable.hot; strength:cable.hot ? 1 : .68
                    animate:routes.animate; period:cable.spare ? 690 : 1580
                    hostile: !cable.spare && routes.network.traced; reverse: hostile
                }
                Item {
                    visible:cable.index===0 && parent.y<=cable.split
                    x:-parent.x; y:-parent.y
                    CrimsonLink {
                        route:"M"+cable.lane+" "+cable.split+"H"+(routes.layout.cards[2]-4)
                        ink:cable.pen; hot:cable.hot; strength:.8
                        animate:routes.animate; period:850; reverse:routes.network.traced; hostile: routes.network.traced
                    }
                    Rectangle { x:cable.lane-4; y:cable.split-4; width:8; height:8; color:cable.pen }
                }
            }
            Rectangle {
                x:cable.sx-3; y:cable.sy-4; width:6; height:8; color:cable.pen
                visible:cable.extent===1
            }
        }
    }
    Item {
        y:routes.layout.boardY
        transform: Scale { yScale: routes.layout.boardScale }
        Repeater {
            model: 4
            Item {
                id: wire
                required property int index
                readonly property bool spare: index===3
                readonly property bool focused: routes.frame.threats.includes(index) || routes.frame.assist === index
                readonly property bool hot: spare ? patching : focused || routes.watched===index || routes.frame.probe===index
                readonly property int dir: index%2 ? -1 : 1
                readonly property real joint: routes.layout.ports[index%2]
                readonly property real bend: joint+dir*(60+routes.layout.spread*.24)
                readonly property real sy: routes.layout.rows[index>>1]+40
                readonly property real ey: index>1 ? 399 : 282
                readonly property real sx: routes.layout.cards[index]+(dir===1 ? 275 : 0)-(spare && routes.cinematic ? 9*routes.network.patch : 0)
                readonly property var task: spare ? null : routes.frame.tasks[index]
                readonly property bool patching: routes.network.patch>0
                readonly property real bridge: Timeline.span(routes.network.patch,.55,1)
                readonly property bool hostile: !spare && (task.danger || routes.frame.threats.includes(index) || routes.frame.probe===index)
                readonly property color pen: spare ? (patching ? Theme.ink : Theme.host)
                    : routes.frame.probe===index ? Theme.warning : hostile ? Theme.danger :
                    routes.frame.held ? Theme.terminal.dim : routes.frame.links[index].connected ? Art.branchInk(index) : Theme.host
                readonly property string status: spare ? routes.frame.recovering ? routes.network.patch>0 ? "PATCHING" : "SEALED" :
                    routes.frame.denied ? "ISOLATED" : routes.frame.patching ? "OFFLINE" : "SEALED"
                    : routes.frame.held ? "RELEASED" : routes.frame.workers[index].dead ? "HOST CTRL" : task.label
                property real emphasis: hot || spare ? 1 : routes.watched >= 0 ? .38 : routes.frame.target >= 0 ? .62 : 1
                Behavior on emphasis { enabled: routes.animate; NumberAnimation { duration: 180 } }
                opacity: (routes.frame.state===1 ? Timeline.span(routes.t,.33+index*.15,.78+index*.15) : 1)*
                        emphasis
                CrimsonLink {
                    visible:!wire.spare || wire.bridge>0
                    route: "M"+wire.sx+" "+wire.sy+"H"+wire.bend+"L"+
                        (wire.bend+Math.abs(wire.sy-wire.ey)*wire.dir)+" "+wire.ey+"H"+(800-wire.dir*37)
                    ink:wire.pen; hot:wire.hot; reverse:wire.hostile; hostile:wire.hostile
                    strength:wire.spare ? wire.bridge : wire.task.danger && !routes.frame.workers[wire.index].running ? .24 : 1
                    dashed:!wire.spare && routes.frame.workers[wire.index].dead
                    animate: routes.animate && !routes.frame.held && (wire.spare ? wire.patching : routes.frame.workers[wire.index].running)
                    period: wire.hostile ? 730 : 1460+wire.index*147
                    stream: wire.spare ? wire.patching : routes.frame.assist === wire.index
                }
                Item {
                    x:wire.joint; y:wire.sy
                    Rectangle {
                        x:-13; y:-13; width:26; height:26
                        color:Theme.background; border.color:wire.pen; border.width:1.6
                        Rectangle { anchors.centerIn:parent; width:10; height:10; rotation:45; color:wire.pen }
                    }
                    CrimsonProtocol {
                        branch: wire.index; frame: routes.frame; animate: routes.cinematic
                    }
                    DeckText {
                        width:224; x:-112+wire.dir*9; y:-55; horizontalAlignment:Text.AlignHCenter
                        text: wire.spare ? routes.frame.recovering ? "BACKDOOR" : "EJECTION BUS" : wire.task.target
                        font.pixelSize:15; font.letterSpacing:1; color:Theme.paper
                    }
                    DeckText {
                        x:-110; width:220; y:24; horizontalAlignment:Text.AlignHCenter
                        text:wire.status; color:wire.pen; font.pixelSize:14; font.letterSpacing:1.3
                    }
                    Rectangle {
                        readonly property real pulse: wire.spare || !routes.cinematic ? 0 : routes.frame.links[wire.index].flash
                        visible: pulse>0
                        anchors.centerIn: parent; width:32+45*(1-pulse); height:width; radius:width/2
                        border.color:wire.pen; color:"transparent"; opacity:pulse; border.width:2
                    }
                }
            }
        }
        CrimsonLink {
            visible: routes.frame.recovering && routes.network.patch>0
            // Bend around both socket labels before dropping to the recovery rail.
            route: "M" + (routes.layout.ports[1]-11) + " " + (routes.layout.rows[1]+50)
                + "l-9 9h-33l-10 10V526l-11 11H" + (routes.layout.ports[0]+74)
                + "l-11 -11V" + (routes.layout.rows[1]+69) + "l-10 -10h-33l-9 -9"
            ink:Theme.ink; strength: Timeline.span(routes.t,Timeline.bridgeReady,Timeline.bridgeReady+.68)*routes.network.patch
            animate:routes.animate
        }
        Item {
            id: port
            opacity: routes.frame.state===1 ? Timeline.span(routes.t,.18,.55) : 1
            readonly property bool sealed: routes.frame.alarm && routes.t>=Timeline.lastProxyLost
            readonly property bool assault: routes.frame.breaching && routes.frame.iceIntegrity>0
            readonly property color pen: routes.frame.portOpen ? Theme.ink : sealed ? Theme.danger : assault ? Theme.violet :
                routes.frame.fighting && !routes.frame.breaching && !routes.frame.recovering || routes.t<2.56 ? Theme.host : Theme.ink
            CrimsonLink {
                route:"M800 432V"+((routes.layout.accessY-routes.layout.boardY)/routes.layout.boardScale+1)
                ink:port.pen; animate:routes.animate && routes.frame.fighting && !routes.frame.held && !routes.network.sealed
                hostile: routes.network.traced; reverse:!routes.frame.breaching && !routes.frame.recovering; period:port.assault ? 330 : 980
            }
            Rectangle {
                x:788; y:496; width:24; height:24; color:Theme.background; border.color:port.pen; border.width:2
                Rectangle { anchors.centerIn:parent; width:12; height:12; color:port.pen }
                Rectangle {
                    anchors.centerIn:parent; width:39; height:39; radius:20; color:"transparent"
                    visible:routes.frame.fighting; opacity:routes.frame.iceIntegrity
                    border.color:Theme.danger; border.width:2
                    SwitchboardPath { x:19; y:19; path:"M-19 -14h-6v28h6M19 -14h6v28h-6"; stroke:Theme.danger; thickness:3 }
                }
            }
            DeckText { x:545; width:210; y:495; horizontalAlignment:Text.AlignRight; text:"CREDENTIAL PORT"; color:Theme.muted; font.pixelSize:16; font.letterSpacing:1.1 }
            DeckText {
                x:845; y:495; font.pixelSize:16; font.letterSpacing:1.1; color:port.pen
                text:routes.frame.portOpen ? "OPEN" : port.assault ? "BREACHING" : routes.frame.breaching ? "OPENING"
                     : port.sealed ? "SEALED" : routes.frame.recovering ? "RESTORING" :
                     routes.frame.fighting ? "CONTESTED" : routes.t<2.56 ? "SEALED" : "READY"
            }
        }
    }
}
