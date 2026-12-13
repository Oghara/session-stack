import QtQuick
import "CrimsonDeck.js" as Art
import "SwitchboardModel.js" as Model

FocusScope {
    id: surface
    required property bool previewMode
    required property string displayName
    required property string passwordStatus
    required property string faceStatus
    required property string fingerprintStatus
    required property var availableMethods
    required property bool busy
    required property CredentialState credentials
    property bool awaitingResponse: false
    property bool responseSecret: true
    property bool queued: false
    property bool faceWorking: false
    property bool fingerprintWorking: false
    property bool ownsKeyboard: true
    property bool reducedMotion: false
    property string userLabel: "OPERATOR"
    property Component footerContent: null
    property bool menuOpen: false
    signal closeMenuRequested()
    signal focusRequested()
    signal interacted()
    property bool authenticationMode: false
    property bool demoUnlock: false
    property bool demoDanger: false

    signal submitted(string secret)
    signal biometricRetryRequested()
    signal faceAuthenticationRequested()

    required property SwitchboardFlow flow
    readonly property bool portrait: width < height
    readonly property var layout: Art.layout(stage.width,stage.height,stage.room)
    readonly property real panelScale: stage.scale * layout.accessScale
    readonly property real sceneTime: flow.sceneTime
    readonly property bool recovering: flow.recovering
    readonly property string terminalPhase: flow.terminalPhase
    readonly property bool animate: !reducedMotion && ownsKeyboard
    readonly property bool inputReady: flow.inputReady
    readonly property var frame: flow.frame
    readonly property color accent: '#73d9ff'

    function interact() {
        focusRequested();
        flow.interact();
        interacted();
    }
    function wake() { interact(); access.focusPassword(); }
    function focusInput() {
        if (sceneTime === 2.8 && ownsKeyboard && !menuOpen) access.focusPassword();
    }
    function submitPassword(secret) {
        if (!inputReady || busy || queued || !secret.length) return;
        if (flow.preview) flow.resolve(secret === 'demo');
        else submitted(secret);
        access.clear();
    }
    function inject() { flow.inject(); }
    onSceneTimeChanged: {
        if (sceneTime === 2.8) focusInput();
    }
    // Popup restores its old focus on close; restore credential focus afterward.
    onMenuOpenChanged: { if (!menuOpen) Qt.callLater(focusInput); }
    Connections {
        target: surface.flow
        function onRecovered() { access.clear(); surface.focusInput(); }
        function onEnteredDormancy() { access.clear(); }
        function onSleepPendingChanged() { if (surface.flow.sleepPending) access.clear(); }
    }
    Component.onCompleted: {
        forceActiveFocus();
        if (demoUnlock || demoDanger) wake();
    }
    // Observe movement anywhere, including over the password field and the
    // interactive deck. Hover alone must neither wake the clock nor move focus.
    HoverHandler {
        id: activity
        blocking: false
        readonly property point position: point.position
        onPositionChanged: {
            if (surface.inputReady && hovered) surface.flow.interact();
        }
    }
    TapHandler { onPressedChanged: { if (pressed) surface.interact(); } }
    Keys.priority: Keys.BeforeItem
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            artwork.reset();
            credentials.clear();
            closeMenuRequested();
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_F5 && flow.preview) {
            flow.resolve(true); event.accepted = true; return;
        }
        if (event.key === Qt.Key_F6 && flow.preview) {
            flow.resolve(false); event.accepted = true; return;
        }
        if (sceneTime === 8.8 && flow.outcome === 'failure'
                && [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) {
            inject(); event.accepted = true; return;
        }
        if (sceneTime < 2.8) {
            interact();
            if (availableMethods.includes(0)) {
                credentials.method = 0;
                if (event.key === Qt.Key_Backspace)
                    credentials.text = credentials.text.slice(0, -1);
                else if (event.text && !/[\u0000-\u001f\u007f]/.test(event.text)
                        && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
                    credentials.text = (credentials.text + event.text).slice(0, 512);
            }
            event.accepted = true;
            return;
        }
        interact();
    }
    Timer {
        interval: 3300; running: surface.previewMode && !surface.authenticationMode && (surface.demoUnlock || surface.demoDanger)
        onTriggered: surface.flow.resolve(surface.demoUnlock)
    }

    readonly property var visual: Art.decorate(frame,flow.generation,flow.visualSeed,flow.ambientTime)
    Rectangle { anchors.fill: parent; color: "#110d14" }
    CrimsonStage {
        id: stage
        CrimsonFrame {
            id: chrome
            warning: surface.visual.tracing || surface.visual.alarm
            granted: surface.visual.held
            showClock: surface.sceneTime>=1.08
        }

        CrimsonBoard {
            id: artwork
            objectName: "sessionArtwork"
            anchors.fill: parent
            visible: surface.sceneTime>0
            enabled: !surface.menuOpen && !surface.flow.sleepPending
            frame: surface.visual
            layout: surface.layout
            animate: visible && surface.animate && !surface.flow.sleepPending && !surface.flow.paused
                     && !surface.flow.handoffSent
            onDeploy: surface.inject()
            onInspected: surface.interact()
        }
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            y: surface.layout.accessY
            width: access.width; height: access.height
            scale: surface.layout.accessScale
            transformOrigin: Item.Top
            SwitchboardAccess {
                id: access
                anchors.centerIn: parent
                frame: surface.visual
                login: !!surface.footerContent
                userLabel: surface.userLabel
                animate: surface.animate
                onRecoverRequested: surface.inject()
                serviceFailed: surface.flow.failed
                accent: surface.accent
                credentials: surface.credentials
                awaitingResponse: surface.awaitingResponse
                responseSecret: surface.responseSecret
                queued: surface.queued
                faceWorking: surface.faceWorking
                fingerprintWorking: surface.fingerprintWorking
                onInteracted: surface.interact()
                inputReady: surface.inputReady; busy: surface.busy
                methods: surface.availableMethods
                passwordStatus: surface.passwordStatus
                faceStatus: surface.faceStatus
                fingerprintStatus: surface.fingerprintStatus
                opacity: surface.reducedMotion ? Number(surface.sceneTime>0) : Model.span(surface.sceneTime,.45,.95)
                scale: .80+.20*opacity
                visible: surface.sceneTime>0
                onSubmitted: secret => surface.submitPassword(secret)
                onFaceRequested: surface.faceAuthenticationRequested()
                onFingerprintRequested: surface.biometricRetryRequested()
            }

            Loader {
                x: 257; y: 7; width: 617; height: 33; z: 5
                visible: surface.visual.state===2
                sourceComponent: surface.footerContent
            }
        }
        CrimsonEncore { frame:surface.visual; animate:surface.animate }
        CrimsonClock {
            now: chrome.now
            time: surface.sceneTime
            MouseArea { anchors.fill: parent; onClicked: surface.wake() }
        }
    }
}
