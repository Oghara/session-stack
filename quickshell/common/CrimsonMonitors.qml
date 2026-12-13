pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonDeck.js" as Art

Item {
    id: deck
    required property var frame
    required property int watched
    required property bool animate
    signal picked(int branch)
    signal inspected()
    width: 1440; height: 158
    property int expanded: -1
    property int hovered: -1
    property int overBot: -1
    property int pinnedBot: -1
    property int pane: -1
    readonly property int bot: overBot>=0 ? overBot : pinnedBot
    readonly property int active: watched>=0 ? watched : frame.outer
    readonly property var links: frame.links
    readonly property color ink: "#73d9ff"
    readonly property color danger: "#ff7864"
    readonly property color dim: "#93afc5"
    readonly property color rule: "#355168"
    readonly property color base: "#08111d"
    readonly property color shade: "#101f30"
    readonly property bool chasing: frame.fighting && !frame.recovering && !(frame.accepted && frame.turned)
    readonly property string info: bot>=0 && Math.floor(bot/32)===active ?
        Art.botName(frame,active,bot%32)+"  /  "+Art.botState(links[active].bots,active,bot%32).toUpperCase()+"  /  "+Art.programNames[active]
        : watched>=0 ? Art.callSign(frame,active)+"   "+Art.watchText(frame,active,links[active])
        : expanded>=0 ? "CLICK HEADER TO COLLAPSE" : frame.state===2 ? "CLICK A HEADER TO EXPAND" : frame.held ? "SESSION OPEN" : "ICE LEVEL  "+frame.level
    function reset(){
        expanded=-1; hovered=-1; overBot=-1; pinnedBot=-1; pane=-1
    }
    function inspect(index,cell){
        pinnedBot=cell>=0 && pinnedBot!==cell ? cell : -1;
        picked(index)
    }
    function header(i){
        if(i===0)return frame.held ? "RELEASED" : frame.hops+" / 3 HOPS"
        if(i===1)return frame.fighting ? "ICE "+Math.round(frame.iceIntegrity*100)+"%" : frame.state===1 ? "LINKING" : "ICE DORMANT"
        return Art.botCount(frame,links.reduce((n,l)=>n+l.bots.live,0),links.reduce((n,l)=>n+l.bots.busted,0))
    }
    component RowHit: MouseArea {
        required property int branch
        required property int monitor
        property int cell: -1
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: { deck.pane=monitor; deck.hovered=branch; deck.overBot=cell }
        onCellChanged: if(containsMouse) deck.overBot=cell
        onExited: if(deck.hovered===branch && deck.pane===monitor){deck.hovered=-1;deck.overBot=-1;deck.pane=-1}
        onClicked: deck.inspect(branch,cell)
    }
    Repeater {
        model: 3
        Rectangle {
            id: pane
            required property int index
            objectName: "monitor"+index
            readonly property int normalWidth: Art.paneWidth[index]-9
            readonly property bool big: deck.expanded===index
            readonly property real open: deck.frame.state===1 ?
                Art.span(deck.frame.t,Art.paneStart(index),Art.paneStart(index)+.51) : 1
            readonly property color accent: index===1 && deck.frame.fighting ?
                deck.frame.iceIntegrity>0 ? deck.danger : deck.ink : deck.dim
            z: big ? 3 : 1
            x: big ? 0 : Art.paneX[index]
            width: big ? 1440 : 54+(normalWidth-54)*Art.span(open,0,.78)
            height: 27+98*Art.span(open,.19,.92)
            Behavior on x { enabled:deck.animate; NumberAnimation { duration:260; easing.type:Easing.OutCubic } }
            Behavior on width { enabled:deck.animate && deck.frame.state!==1; NumberAnimation { duration:260; easing.type:Easing.OutCubic } }
            opacity: deck.expanded<0 || big ? 1 : 0
            enabled: deck.expanded<0 || big
            clip: true
            color:deck.base; border.width:1.5; border.color: big || title.containsMouse ? deck.ink : deck.rule
            Rectangle {
                x:1; y:1; height:26; width:parent.width-2
                color: title.containsMouse ? "#1d384b" : deck.shade
                SwitchboardPath {
                    path:"M0 0H43l10 13-10 13H0Z"; fill:pane.big || title.containsMouse ? deck.ink : deck.dim; stroke:"transparent"
                }
                DeckText { x:10; height:26; text:"0"+(pane.index+1); color:deck.base }
                DeckText {
                    x:64; height:26; text:["~/proxy/chain","~/mt/login","~/botnet"][pane.index]
                    font.pixelSize:18; font.letterSpacing:.6
                }
                DeckText {
                    anchors.right:parent.right; anchors.rightMargin:46; height:26
                    text:deck.header(pane.index); color:pane.accent
                }
                Rectangle {
                    visible:pane.index===1 && deck.frame.fighting
                    x:parent.width-240; y:10; height:6; width:105; color:deck.rule
                    Rectangle { height:6; width:105*deck.frame.iceIntegrity; color:pane.accent }
                }
                SwitchboardPath {
                    x:parent.width-26; y:6; stroke:deck.ink; thickness:1.7
                    path:pane.big?"M0 0L14 14M14 0L0 14":"M0 6V0H6M8 14H14V8M1 13L13 1"
                }
                MouseArea {
                    id:title; anchors.fill:parent; hoverEnabled:true; cursorShape:Qt.PointingHandCursor
                    onClicked: {
                        deck.expanded=pane.big ? -1 : pane.index
                        deck.inspected()
                    }
                }
            }
            Loader {
                width:pane.normalWidth; height:125
                sourceComponent: [route,login,swarm][pane.index]
                opacity:Art.span(pane.open,.8,1)
            }
            Loader {
                active:pane.big
                x:pane.normalWidth+18; y:30; width:1420-x; height:92
                sourceComponent: details
            }
        }
    }

    Component {
        id:route
        Item {
            Repeater {
                model:4
                Item {
                    id:hop
                    required property int index
                    x:62+index*97; y:64
                    readonly property bool ok: !deck.frame.held && (index===0 || deck.links[deck.frame.route[index-1]].connected>0)
                        && (index===3 || deck.links[deck.frame.route[index]].connected>0)
                    Rectangle { width:48; height:1.8; color:hop.ok ? deck.ink : deck.rule }
                    SwitchboardPath {
                        path:deck.chasing ? "M4 -5L-2 0L4 5" : "M-4 -5L2 0L-4 5"
                        visible:hop.ok; x:24; stroke:deck.chasing ? deck.danger : deck.ink; thickness:2.5
                        NumberAnimation on x {
                            running:hop.visible && hop.ok && deck.animate; loops:Animation.Infinite
                            from:deck.chasing ? 43 : 6; to:deck.chasing ? 6 : 43; duration:1040
                        }
                    }
                }
            }
            SwitchboardPath {
                x:7; y:48; path:"M0 6L6 0H60V26L54 32H0Z"; fill:deck.shade
                stroke:deck.links[deck.frame.route[0]].connected ? deck.ink : deck.rule
                DeckText { x:14; height:32; text:"YOU"; font.pixelSize:16 }
            }
            SwitchboardPath {
                x:400; y:48; path:"M0 6L6 0H56V26L50 32H0Z"; fill:deck.shade; stroke:"#ff5360"
                DeckText { x:19; height:32; text:"MT"; color:"#ff5360" }
            }
            Repeater {
                model:3
                Item {
                    id:proxy
                    required property int index
                    readonly property int branch:deck.frame.route[index]
                    readonly property var link:deck.links[branch]
                    readonly property color pen:link.lost ? deck.danger : link.connected ? link.color : deck.dim
                    x:135+index*97; y:64
                    SwitchboardPath {
                        path:"M-27 -10L-20 -17H27V10L20 17H-27Z"; stroke:proxy.pen
                        fill:proxy.link.lost ? "#331721" : deck.shade; thickness:1.7
                    }
                    DeckText {
                        anchors.centerIn:parent; text:Art.proxyNumber(deck.frame.workers[proxy.branch],proxy.branch); color:proxy.pen
                    }
                    SwitchboardPath { visible:proxy.link.lost; path:"M-25 16L26 -16"; stroke:deck.danger; thickness:2.5 }
                    SwitchboardPath {
                        visible:deck.watched===proxy.branch || deck.frame.probe===proxy.branch ||
                            (deck.chasing && Art.traceTarget(deck.frame)===proxy.branch)
                        path:"M-33 -12v-11h11M22 -23h11v11M-33 12v11h11M22 23h11v-11"
                        stroke: deck.chasing ? deck.danger : proxy.pen; thickness:2
                    }
                    RowHit { x:-43; y:-29; width:86; height:58; branch:proxy.branch; monitor:0 }
                }
            }
            DeckText {
                x:12; y:91; height:31; width:310; text:"> "+Art.headline(deck.frame)
                color:deck.chasing&&deck.frame.hops>0 ? deck.danger : "#e1f4ff"
            }
            DeckText {
                width:138; x:315; y:91; height:31; horizontalAlignment:Text.AlignRight
                text: deck.frame.held ? "CLEAN" : deck.frame.recovering ? "REROUTING" :
                    !deck.frame.hops && deck.chasing ? "TRACE CUT" : deck.chasing ? "TRACE "+Math.round(deck.frame.trace*100)+"%" : "NO TRACE"
                color:deck.chasing ? deck.danger : deck.dim
            }
        }
    }
    Component {
        id:login
        Item {
            Repeater {
                model:3
                Rectangle {
                    id:task
                    required property int index
                    readonly property var stateInfo:deck.frame.tasks[index]
                    readonly property color pen:stateInfo.danger ? deck.danger : Art.branchInk(index)
                    x:2; y:32+index*30; width:502; height:29
                    color:deck.watched===index ? Qt.alpha(pen,.14) : "transparent"
                    DeckText { x:10; height:29; text:"0"+(task.index+1); color:task.pen; font.pixelSize:16 }
                    DeckText { x:46; height:29; text:Art.programNames[task.index]; color:task.pen; font.pixelSize:18 }
                    SwitchboardPath {
                        x:139; y:14; stroke:task.pen; thickness:2
                        path:deck.links[task.index].lost ? "M-16 0H-7M7 0H16M-4 -5L4 5M-4 5L4 -5" : "M-16 0H13M6 -6L13 0L6 6"
                    }
                    DeckText { x:169; height:29; text:Art.targets[task.index]; font.pixelSize:18 }
                    Rectangle {
                        x:352; y:3; width:139; height:23; color:Qt.alpha(task.pen,.12)
                        DeckText { anchors.centerIn:parent; text:task.stateInfo.label; color:task.pen; font.pixelSize:16; font.letterSpacing:.8 }
                        Rectangle { visible:task.stateInfo.progress!==null; height:2; y:22; width:139*(task.stateInfo.progress || 0); color:task.pen }
                    }
                    RowHit { anchors.fill:parent; branch:task.index; monitor:1 }
                }
            }
        }
    }
    Component {
        id:swarm
        Item {
            Repeater {
                model:3
                Rectangle {
                    id:pool
                    required property int index
                    readonly property var link:deck.links[index]
                    x:2; y:32+index*30; width:281; height:29
                    color:deck.watched===index ? "#193049" : "transparent"
                    DeckText { x:9; height:29; text:"0"+(pool.index+1); font.pixelSize:16; color:pool.link.lost ? deck.danger : deck.dim }
                    Repeater {
                        model:32
                        Rectangle {
                            id:bot
                            required property int index
                            readonly property string status:Art.botState(pool.link.bots,pool.index,index)
                            x:39+10.5*(index%16)+4*Math.floor((index%16)/4)
                            y:4+12*Math.floor(index/16); width:8; height:8
                            color:status==="online" ? deck.ink : status==="busted" ? "transparent" : deck.rule
                            border.color:"#ffe9df"; border.width:deck.bot===pool.index*32+index ? 2 : 0
                            SwitchboardPath { visible:bot.status==="busted"; path:"M0 0L8 8M0 8L8 0"; stroke:deck.danger; thickness:2 }
                        }
                    }
                    DeckText {
                        x:217; width:59; height:29; horizontalAlignment:Text.AlignRight
                        text:Art.poolCount(pool.link); font.pixelSize:16; color:pool.link.lost ? deck.danger : "#e1f4ff"
                    }
                    RowHit {
                        anchors.fill:parent; branch:pool.index; monitor:2
                        cell:mouseX<37 || mouseX>=218 ? -1 : branch*32+(mouseY>=14 ? 16 : 0)+
                             Math.min(15,Math.floor((mouseX-37)/46)*4+Math.min(3,Math.floor((mouseX-37)%46/10.5)))
                    }
                }
            }
            Rectangle { x:287; y:33; width:1; height:84; color:deck.rule }
            Column {
                x:289; y:31; width:150
                DeckText { anchors.horizontalCenter:parent.horizontalCenter; text:"CPU FREE"; font.letterSpacing:2; font.pixelSize:16; color:deck.dim }
                DeckText { anchors.horizontalCenter:parent.horizontalCenter; text:deck.frame.free+"%"; height:49; font.pixelSize:50; color:deck.frame.vitals.color }
                DeckText { anchors.horizontalCenter:parent.horizontalCenter; text:deck.frame.vitals.status; font.pixelSize:15; color:deck.frame.vitals.color }
            }
        }
    }
    Component {
        id:details
        Item {
            Rectangle { height:parent.height; width:1; color:deck.rule }
            Repeater {
                model:3
                Rectangle {
                    id:record
                    required property int index
                    property var link:deck.links[index]
                    property var worker:deck.frame.workers[index]
                    property color pen:link.color
                    x:13; y:index*31; width:parent.width-13; height:29
                    color:deck.active===index ? Qt.alpha(pen,.1) : "transparent"
                    DeckText { x:12; height:29; text:Art.programNames[record.index]+" / "+Art.callSign(deck.frame,record.index); color:record.pen }
                    DeckText {
                        x:218; height:29; color:deck.dim
                        text:deck.expanded===0 ? Art.proxyNumber(record.worker,record.index)+"   "+record.link.status :
                            deck.expanded===1 ? "PID "+record.worker.pid+"   "+Art.targets[record.index] :
                            record.link.bots.live+" LIVE    "+record.link.bots.busted+" LOST    "+(32-record.link.bots.busted-record.link.bots.live)+" IDLE"
                    }
                    DeckText {
                        x:545; width:parent.width-560; height:29
                        text:deck.expanded===0 ? (record.link.connected ? record.link.connected+"/8 CHANNELS    "+(12+record.index*19+Math.round(4*Math.sin(deck.frame.clock)))+" ms" : "NO CARRIER") :
                            deck.expanded===1 ? record.worker.health>0 ? record.link.status+"   /   "+deck.frame.tasks[record.index].detail : deck.frame.tasks[record.index].detail :
                            deck.bot>=0 && Math.floor(deck.bot/32)===record.index ? "BOT "+Art.botName(deck.frame,record.index,deck.bot%32)+"   "+Art.botState(record.link.bots,record.index,deck.bot%32).toUpperCase() : "SELECT A BOT TO FOLLOW"
                    }
                    RowHit { anchors.fill:parent; monitor:3; branch:record.index }
                }
            }
        }
    }
    Rectangle {
        y:130; width:1440; height:28; color:deck.shade
        opacity:deck.frame.state===1 ? Art.span(deck.frame.t,.86,1.18) : 1
        SwitchboardPath { path:"M0 0H182l14 14-14 14H0Z"; fill:deck.ink; stroke:"transparent" }
        DeckText { x:15; height:28; text:"runner@node03"; color:deck.base; font.pixelSize:18 }
        DeckText { x:214; height:28; text:"["+deck.frame.sec.toFixed(2).padStart(5,"0")+"]"; color:deck.dim }
        DeckText { x:310; height:28; width:520; text:Art.eventText(deck.frame); font.pixelSize:18 }
        DeckText { x:835; width:397; height:28; horizontalAlignment:Text.AlignRight; text:deck.info; color:deck.watched<0 ? deck.dim : deck.links[deck.active].color }
        SwitchboardPath {
            x:1254; path:"M12 0H186V28H12L0 14Z"; fill:deck.frame.denied ? deck.base : deck.chasing ? deck.danger : deck.ink; stroke:deck.ink
            DeckText {
                x:12; width:174; height:28; horizontalAlignment:Text.AlignHCenter; color:deck.frame.denied ? deck.ink : deck.base
                text:deck.frame.denied ? "PATCH ARMED" : deck.frame.recovering ? "REBUILD" : deck.frame.held ? "CLEAR" :
                    deck.chasing ? "TRACE" : deck.frame.accepted ? "PUSH" : deck.frame.probe>=0 ? "PROBE" : deck.frame.hops===3 ? "MASKED" : "LINKING"
                font.letterSpacing:1.4
            }
        }
    }
}
