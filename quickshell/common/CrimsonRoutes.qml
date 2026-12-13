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
    readonly property color ink: frame.held ? "#355168" : watched<0 ? "#73d9ff" : Art.branchInk(watched)
    readonly property real t: frame.t
    readonly property real on: frame.state===1 ? Art.span(t,.02,.4) : 1
    Rectangle {
        x: 150-routes.layout.spread; y: routes.rail-1; height: 2; width: 1300+routes.layout.spread*2
        color: routes.ink; opacity: routes.on*.7
    }
    Repeater {
        model: 3
        Item {
            required property int index
            x: routes.deck.x+(Art.paneX[index]+(Art.paneWidth[index]-9)/2)*routes.deck.sx
            y: routes.rail
            opacity: routes.frame.state===1 ? Art.span(routes.t,Art.paneStart(index),Art.paneStart(index)+.29) : 1
            Rectangle { x:-1; width:2; height:routes.deck.y-routes.rail; color:routes.ink }
            Rectangle { x:-5; y:-5; width:10; height:10; color:"#110d14"; border.color:routes.ink; border.width:1.6 }
            Rectangle { x:-6; y:routes.deck.y-routes.rail-4; width:12; height:4; color:routes.ink }
        }
    }
    Repeater {
        model: 4
        Item {
            id: lead
            required property int index
            readonly property bool spare: index===3
            readonly property int dir: index%2 ? -1 : 1
            readonly property bool hot: !spare && routes.watched===index
            readonly property bool arming: routes.frame.patching || routes.frame.denied || routes.frame.recovering ||
                (routes.frame.state===1 && routes.t < Art.launchTime(3)+.85)
            readonly property var link: spare ? null : routes.frame.links[index]
            readonly property real load: spare ? Number(arming) : link.connected/8
            readonly property color pen: spare ? arming ? "#73d9ff" : "#c7a6b0" : link.color
            readonly property real lane: [94,1506,126,1474][index]-dir*routes.layout.margin
            readonly property real sx: routes.layout.cards[index]+[-4,280,-4,275][index]
            readonly property real sy: routes.layout.boardY+routes.layout.boardScale*(routes.layout.rows[index>>1]+40)
            readonly property real dx: [150,1450,209,1391][index]-dir*routes.layout.spread
            readonly property real travel: routes.frame.state===1 ?
                Art.span(routes.t,Art.paneStart(index)+.31,Art.launchTime(index)) : 1
            opacity: travel*(hot ? 1 : routes.watched>=0 && !arming ? .22 : .7)
            Behavior on opacity { enabled:routes.animate; NumberAnimation { duration:100 } }
            CrimsonLink {
                route: "M"+lead.dx+" "+routes.rail+(lead.index<2?"":"l"+(-lead.dir*12)+" -12")+
                       "H"+(lead.lane+lead.dir*11)+"l"+(-lead.dir*11)+" -11V"+(lead.sy+16)+
                       "l"+(lead.dir*16)+" -16H"+lead.sx
                ink: lead.pen; hot:lead.hot; strength:lead.travel<1 ? 1 : Math.max(.18,lead.load)
                dashed: !lead.load; animate:routes.animate && lead.travel>0 && (lead.load>0 || lead.travel<1)
                period: 1850+lead.index*165
                reverse: !lead.spare && lead.link.chip
            }
            Rectangle { x:lead.dx-4; y:routes.rail-4; width:8; height:8; color:lead.pen }
            Rectangle { x:lead.sx-3; y:lead.sy-4; width:6; height:8; color:lead.pen }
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
                readonly property real sx: routes.layout.cards[index]+(dir===1 ? 275 : 0)
                readonly property var task: spare ? null : routes.frame.tasks[index]
                readonly property bool patching: routes.frame.recovering || routes.frame.denied || routes.frame.patching
                readonly property bool hostile: !spare && (task.danger || routes.frame.probe===index)
                readonly property color pen: spare ? (patching ? "#73d9ff" : "#ff5360")
                    : routes.frame.probe===index ? "#ffb44b" : task.danger ? "#ff7864" :
                    routes.frame.held ? "#93afc5" : routes.frame.links[index].connected ? Art.branchInk(index) : "#ff5360"
                readonly property string status: spare ? routes.frame.recovering ? "PATCHING" :
                    routes.frame.denied ? "ARMED" : routes.frame.patching ? "LOADING" : "SEALED"
                    : routes.frame.held ? "RELEASED" : routes.frame.workers[index].dead ? "HOST CTRL" : task.label
                opacity: (routes.frame.state===1 ? Art.span(routes.t,.33+index*.15,.78+index*.15) : 1)*
                        (routes.watched<0 || hot || spare ? 1 : .38)
                CrimsonLink {
                    route: "M"+branch.sx+" "+branch.sy+"H"+branch.bend+"L"+
                        (branch.bend+Math.abs(branch.sy-branch.ey)*branch.dir)+" "+branch.ey+"H"+(800-branch.dir*37)
                    ink:branch.pen; hot:branch.hot; reverse:branch.hostile
                    strength: branch.spare && !branch.patching ? .25 : 1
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
            visible: routes.frame.recovering
            route: "M"+routes.layout.ports[1]+" "+(routes.layout.rows[1]+53)+"V537H"+
                routes.layout.ports[0]+"V"+(routes.layout.rows[1]+53)
            ink:"#73d9ff"; strength: Art.span(routes.t,9,10.38)*(1-routes.frame.departure.unplug)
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
                ink:port.pen; animate:routes.animate && routes.frame.fighting && !routes.frame.held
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
