pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonDeck.js" as Art

Item {
    id: board
    required property var frame
    required property var layout
    required property bool animate
    signal deploy()
    signal inspected()
    property int pinned: -1
    readonly property int watched: monitors.hovered>=0 ? monitors.hovered :
        core.hoveredBranch>=0 ? core.hoveredBranch : hoveredCard>=0 ? hoveredCard : pinned
    readonly property int hoveredCard: {
        for(let i=0;i<cards.count;i++){
            const item=cards.itemAt(i) as CrimsonDaemon
            if(item && item.hovered) return i
        }
        return -1
    }
    readonly property real mouseX: pointer.hovered ? pointer.point.position.x-layout.margin : -9999
    readonly property real mouseY: pointer.hovered ? (pointer.point.position.y-layout.boardY)/layout.boardScale : -9999
    function pin(index){
        monitors.pinnedHop=-1
        if(monitors.pinnedBot<0 && pinned===index) pinned=-1
        else pinned=index
        if(monitors.pinnedBot>=0 && Math.floor(monitors.pinnedBot/32)!==index) monitors.pinnedBot=-1
        inspected()
    }
    function reset(){
        monitors.reset()
        pinned=-1
    }
    onVisibleChanged: if(!visible) reset()
    HoverHandler { id:pointer; blocking:false }
    Item {
        x:board.layout.margin
        CrimsonRoutes {
            layout:board.layout; frame:board.frame
            animate:board.animate; watched:board.watched; inspecting:monitors.hop>=0
        }
        Item {
            id: field
            y:board.layout.boardY
            transform: Scale { yScale:board.layout.boardScale }
            Repeater {
                model:6
                SwitchboardPath {
                    required property int index
                    x:index%2 ? 1524+board.layout.margin : 76-board.layout.margin
                    y:166+175*Math.floor(index/2)
                    path:"M-6 0H6M0 -6V6"; stroke:"#c7a6b0"; thickness:1.5
                }
            }
            Repeater {
                id:cards
                model:3
                CrimsonDaemon {
                    id: card
                    required property int index
                    objectName:"daemon"+index
                    branch:index; frame:board.frame; watched:board.watched
                    animate:board.animate
                    x:board.layout.cards[index]-(index===1?2:4)
                    y:board.layout.rows[index>>1]-21
                    pointerX:board.mouseX-x-width/2
                    pointerY:board.mouseY-y-height/2
                    onPicked: branch => board.pin(branch)
                }
            }
            CrimsonBreaker {
                objectName:"breaker"
                frame:board.frame; animate:board.animate
                x:board.layout.cards[3]; y:board.layout.rows[1]
                onDeploy:board.deploy()
            }
            CrimsonCore {
                id:core
                objectName:"sessionCore"
                x:800; y:332
                frame:board.frame; watched:board.watched
                animate:board.animate
                pointerX:board.mouseX-x; pointerY:board.mouseY-y
                onPicked: branch => board.pin(branch)
            }
            CrimsonSkull { frame:board.frame; animate:board.animate }
            Repeater {
                model:3
                Item {
                    id:notice
                    required property int index
                    readonly property var worker:board.frame.workers[index]
                    readonly property real since:board.frame.links[index].since
                    readonly property color ink:board.frame.links[index].color
                    x:667; y:307
                    visible:board.frame.fighting && !board.frame.portOpen && (worker.dead || worker.replacement)
                            && since>=0 && since<.78
                    opacity:Art.span(since,0,.07)*(1-Art.span(since,.49,.78))
                    SwitchboardPath { path:"M0 8L8 0H266V36L258 44H0Z"; fill:"#110d14"; stroke:notice.ink; thickness:2 }
                    DeckText {
                        width:266; height:44; horizontalAlignment:Text.AlignHCenter; color:notice.ink
                        text:Art.programNames[notice.index]+(notice.worker.dead?"  //  LOST":"  //  NEW PID "+notice.worker.pid)
                        font.pixelSize:18; font.letterSpacing:1
                    }
                }
            }
        }
        CrimsonMonitors {
            id:monitors
            objectName:"monitors"
            x:board.layout.deck.x; y:board.layout.deck.y
            transform:Scale { xScale:board.layout.deck.sx; yScale:board.layout.deck.sy }
            frame:board.frame; watched:board.watched; animate:board.animate
            onPicked:branch => board.pin(branch)
            onRoutePicked:board.pinned=-1
            onInspected:board.inspected()
        }
    }
    Item {
        id:alarm
        visible:board.frame.alarm || board.frame.tracing
        x:board.width/2; y:76
        readonly property color ink:board.frame.alarm ? "#ff7864" : "#ffb44b"
        SwitchboardPath {
            path:"M-183 -11L-173 -21H183V11L173 21H-183Z"
            stroke:alarm.ink; fill:board.frame.alarm ? "#2e1a20" : "#241b17"; thickness:1.6
        }
        SwitchboardPath {
            x:-151
            path:board.frame.alarm ? "M0 -15L16 13H-16ZM0 -6V4M0 7V10" :
                "M-10 0a10 10 0 1 1 20 0a10 10 0 1 1 -20 0M0 -16V-6M0 6V16M-16 0H-6M6 0H16"
            stroke:alarm.ink; thickness:2.4
        }
        DeckText {
            anchors.centerIn: parent; anchors.horizontalCenterOffset:18
            color:alarm.ink; text:board.frame.alarm?"SECURITY ALARM":"TRACE DETECTED"
            font.family:"Chakra Petch"; font.pixelSize:23; font.letterSpacing:2.8
        }
        Repeater {
            model:2
            Item {
                id:side
                required property int index
                visible:board.frame.alarm
                opacity: .78
                transform: Scale { xScale:side.index ? -1 : 1 }
                SequentialAnimation on opacity {
                    running:side.visible && board.animate
                    loops:Animation.Infinite
                    NumberAnimation { from:.94; to:.38; duration:790-90*board.frame.level }
                    NumberAnimation { to:.94; duration:790-90*board.frame.level }
                }
                Repeater {
                    model:5+board.frame.level*2
                    SwitchboardPath {
                        required property int index
                        x:-220-index*12; y:-10; path:"M0 0l-10 21"; stroke:alarm.ink; thickness:5
                    }
                }
                SwitchboardPath {
                    x:47-board.width/2; y:board.height/2-246
                    path:"M0 0v55l8 8v218l-8 8v55"; stroke:alarm.ink; thickness:2.6
                }
            }
        }
    }
}
