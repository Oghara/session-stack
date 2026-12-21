import QtQuick
import Quickshell
import Quickshell.Wayland

// QuickShell registers the concrete panel at runtime. Its qmltypes list only the interface.
PanelWindow { // qmllint disable uncreatable-type
    id: access
    property var snapshot: null
    property bool farewell: false
    property real revealProgress: 0
    property bool prepared: false
    property bool cancelled: false

    signal ready()
    signal finished()

    visible: false
    color: "transparent"
    focusable: false
    exclusiveZone: 0
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        right: true
        bottom: true
        left: true
    }
    mask: Region { }
    surfaceFormat.opaque: false
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "session-stack-desktop-reveal"

    // Grab the last lock screen frame, in memory only. The desktop underneath
    // is live, not a screenshot.
    function capture(surface) {
        const item = surface && surface.completedArtwork;
        farewell = !!surface && surface.farewell;
        if (!item || !item.grabToImage(result => {
            if (!access || access.cancelled)
                return;
            if (!result || !String(result.url)) {
                access.dismiss();
                return;
            }
            access.snapshot = result;
            access.visible = true;
            Qt.callLater(access.checkReady);
        }))
            dismiss();
    }
    function checkReady() {
        if (cancelled || prepared || !visible || !backingWindowVisible || !doors.ready)
            return;
        prepared = true;
        ready();
    }
    function open() {
        if (prepared && !cancelled)
            motion.start();
        else
            dismiss();
    }
    function dismiss() {
        if (cancelled)
            return;
        cancelled = true;
        visible = false;
        snapshot = null;
        finished();
    }
    onBackingWindowVisibleChanged: checkReady()

    CrimsonDoors {
        id: doors
        anchors.fill: parent
        source: access.snapshot ? access.snapshot.url : ""
        progress: access.revealProgress
        farewell: access.farewell
        onReadyChanged: if (ready) Qt.callLater(access.checkReady)
        onFailedChanged: if (failed) Qt.callLater(access.dismiss)
    }
    NumberAnimation {
        id: motion
        target: access
        property: "revealProgress"
        from: 0
        to: 1
        duration: 760
        onFinished: access.dismiss()
    }
}
