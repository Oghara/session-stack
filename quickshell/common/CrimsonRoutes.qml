pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonDeck.js" as Art

Item {
    id: routes
    required property var layout
    required property var frame
    required property bool animate
    required property int watched
    readonly property real rail: layout.rail
    readonly property var deck: layout.deck
    required property bool inspecting
    readonly property var network: frame.route
    readonly property color ink: inspecting ? "#e1f4ff" : "#73d9ff"
    readonly property real t: frame.t
    readonly property real on: frame.state===1 ? Art.span(t,.02,.4) : 1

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
            fill:"#08111d"; stroke:routes.ink; thickness:routes.inspecting ? 2.4 : 1.4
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
            readonly property real sx:routes.layout.cards[slot]+[-4,280,275][index]-(spare && routes.animate ? 9*routes.network.patch : 0)
            readonly property real sy:routes.layout.boardY+routes.layout.boardScale*(routes.layout.rows[spare?1:0]+40)
            readonly property real split:routes.layout.boardY+routes.layout.boardScale*(routes.layout.rows[1]+40)
            readonly property real dx:[150,1450,1391][index]-dir*routes.layout.spread
            readonly property bool hot:spare ? routes.network.patch>0 : routes.inspecting ||
                routes.watched===index || (index===0 && routes.watched===2)
            readonly property color pen:spare ? "#73d9ff" : routes.network.traced ? "#ff7864" : routes.ink
            readonly property real extent:spare ? Math.min(1,routes.network.patch*1.7) : routes.network.uplink
            readonly property string line:"M"+dx+" "+routes.rail+(spare?"l12 -12":"")+
                "H"+(lane+dir*11)+"l"+(-dir*11)+" -11V"+(sy+16)+"l"+(dir*16)+" -16H"+sx
            Rectangle {
                x:cable.dx-4; y:routes.rail-4; width:8; height:8; color:"#08111d"
                border.color:cable.extent>0 ? cable.pen : "#73d9ff"; border.width:1.6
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
                    reverse:!cable.spare && routes.network.traced
                }
                Item {
                    visible:cable.index===0 && parent.y<=cable.split
                    x:-parent.x; y:-parent.y
                    CrimsonLink {
                        route:"M"+cable.lane+" "+cable.split+"H"+(routes.layout.cards[2]-4)
                        ink:cable.pen; hot:cable.hot; strength:.8
                        animate:routes.animate; period:850; reverse:routes.network.traced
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
                id: branch
                required property int index
                readonly property bool spare: index===3
                readonly property bool hot: !spare && (routes.watched===index || routes.frame.probe===index)
                readonly property int dir: index%2 ? -1 : 1
                readonly property real joint: routes.layout.ports[index%2]
                readonly property real bend: joint+dir*(60+routes.layout.spread*.24)
                readonly property real sy: routes.layout.rows[index>>1]+40
                readonly property real ey: index>1 ? 399 : 282
                readonly property real sx: routes.layout.cards[index]+(dir===1 ? 275 : 0)-(spare && routes.animate ? 9*routes.network.patch : 0)
                readonly property var task: spare ? null : routes.frame.tasks[index]
                readonly property bool patching: routes.network.patch>0
                readonly property real bridge: Art.span(routes.network.patch,.55,1)
                readonly property bool hostile: !spare && (task.danger || routes.frame.probe===index)
                readonly property color pen: spare ? (patching ? "#73d9ff" : "#ff5360")
                    : routes.frame.probe===index ? "#ffb44b" : task.danger ? "#ff7864" :
                    routes.frame.held ? "#93afc5" : routes.frame.links[index].connected ? Art.branchInk(index) : "#ff5360"
                readonly property string status: spare ? routes.frame.recovering ? routes.network.patch>0 ? "PATCHING" : "SEALED" :
                    routes.frame.denied ? "ISOLATED" : routes.frame.patching ? "OFFLINE" : "SEALED"
                    : routes.frame.held ? "RELEASED" : routes.frame.workers[index].dead ? "HOST CTRL" : task.label
                opacity: (routes.frame.state===1 ? Art.span(routes.t,.33+index*.15,.78+index*.15) : 1)*
                        (routes.watched<0 || hot || spare ? 1 : .38)
                CrimsonLink {
                    visible:!branch.spare || branch.bridge>0
                    route: "M"+branch.sx+" "+branch.sy+"H"+branch.bend+"L"+
                        (branch.bend+Math.abs(branch.sy-branch.ey)*branch.dir)+" "+branch.ey+"H"+(800-branch.dir*37)
                    ink:branch.pen; hot:branch.hot; reverse:branch.hostile
                    strength:branch.spare ? branch.bridge : branch.task.danger && !routes.frame.workers[branch.index].running ? .24 : 1
                    dashed:!branch.spare && routes.frame.workers[branch.index].dead
                    animate: routes.animate && !routes.frame.held && (branch.spare ? branch.patching : routes.frame.workers[branch.index].running)
                    period: branch.hostile ? 730 : 1460+branch.index*147
                }
                Item {
                    x:branch.joint; y:branch.sy
                    Rectangle {
                        x:-13; y:-13; width:26; height:26
                        color:"#110d14"; border.color:branch.pen; border.width:1.6
                        Rectangle { anchors.centerIn:parent; width:10; height:10; rotation:45; color:branch.pen }
                    }
                    DeckText {
                        width:224; x:-112+branch.dir*9; y:-55; horizontalAlignment:Text.AlignHCenter
                        text: branch.spare ? routes.frame.recovering ? "BACKDOOR" : "EJECTION BUS" : Art.targets[branch.index]
                        font.pixelSize:15; font.letterSpacing:1; color:"#ffe9df"
                    }
                    DeckText {
                        x:-110; width:220; y:24; horizontalAlignment:Text.AlignHCenter
                        text:branch.status; color:branch.pen; font.pixelSize:14; font.letterSpacing:1.3
                    }
                    Rectangle {
                        readonly property real pulse: branch.spare || !routes.animate ? 0 : routes.frame.links[branch.index].flash
                        visible: pulse>0
                        anchors.centerIn: parent; width:32+45*(1-pulse); height:width; radius:width/2
                        border.color:branch.pen; color:"transparent"; opacity:pulse; border.width:2
                    }
                }
            }
        }
        CrimsonLink {
            visible: routes.frame.recovering && routes.network.patch>0
            route: "M"+routes.layout.ports[1]+" "+(routes.layout.rows[1]+53)+"V537H"+
                routes.layout.ports[0]+"V"+(routes.layout.rows[1]+53)
            ink:"#73d9ff"; strength: Art.span(routes.t,9.7,10.38)*routes.network.patch
            animate:routes.animate
        }
        Item {
            id: port
            opacity: routes.frame.state===1 ? Art.span(routes.t,.18,.55) : 1
            readonly property bool sealed: routes.frame.alarm && routes.t>=6.55
            readonly property bool assault: routes.frame.breaching && routes.frame.iceIntegrity>0
            readonly property color pen: routes.frame.portOpen ? "#73d9ff" : sealed ? "#ff7864" : assault ? "#c3a0ff" :
                routes.frame.fighting && !routes.frame.breaching && !routes.frame.recovering || routes.t<2.56 ? "#ff5360" : "#73d9ff"
            CrimsonLink {
                route:"M800 432V"+((routes.layout.accessY-routes.layout.boardY)/routes.layout.boardScale+1)
                ink:port.pen; animate:routes.animate && routes.frame.fighting && !routes.frame.held && !routes.network.sealed
                reverse:!routes.frame.breaching && !routes.frame.recovering; period:port.assault ? 330 : 980
            }
            Rectangle {
                x:788; y:496; width:24; height:24; color:"#110d14"; border.color:port.pen; border.width:2
                Rectangle { anchors.centerIn:parent; width:12; height:12; color:port.pen }
                Rectangle {
                    anchors.centerIn:parent; width:39; height:39; radius:20; color:"transparent"
                    visible:routes.frame.fighting; opacity:routes.frame.iceIntegrity
                    border.color:"#ff7864"; border.width:2
                    SwitchboardPath { x:19; y:19; path:"M-19 -14h-6v28h6M19 -14h6v28h-6"; stroke:"#ff7864"; thickness:3 }
                }
            }
            DeckText { x:545; width:210; y:495; horizontalAlignment:Text.AlignRight; text:"CREDENTIAL PORT"; color:"#c7a6b0"; font.pixelSize:16; font.letterSpacing:1.1 }
            DeckText {
                x:845; y:495; font.pixelSize:16; font.letterSpacing:1.1; color:port.pen
                text:routes.frame.portOpen ? "OPEN" : port.assault ? "BREACHING" : routes.frame.breaching ? "OPENING"
                     : port.sealed ? "SEALED" : routes.frame.recovering ? "RESTORING" :
                     routes.frame.fighting ? "CONTESTED" : routes.t<2.56 ? "SEALED" : "READY"
            }
        }
    }
}
