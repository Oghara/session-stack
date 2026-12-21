import QtQuick
import "CrimsonTheme.js" as Theme
import "PortraitLayout.js" as Portrait
import "Timeline.js" as Timeline
import "CrimsonDeck.js" as Deck

FocusScope {
    id: surface

    required property string passwordStatus
    required property string faceStatus
    required property string fingerprintStatus
    required property var availableMethods
    required property bool busy
    required property CredentialState credentials
    required property SwitchboardFlow flow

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

    // Enter was pressed before the prompt opened. Any edit or change of
    // screen cancels it.
    property bool submitOnWake: false

    readonly property bool portrait: width < height
    readonly property var layout: portrait
        ? Portrait.layout(stage.width, stage.height)
        : Deck.layout(stage.width, stage.height, stage.room)
    readonly property real panelScale: stage.scale * layout.accessScale
    readonly property real sceneTime: flow.sceneTime
    readonly property string terminalPhase: flow.terminalPhase
    readonly property bool cinematic: !reducedMotion && !flow.sleepPending
    readonly property bool animate: cinematic && ownsKeyboard && !flow.paused && !flow.handoffSent
    readonly property bool inputReady: flow.inputReady
    readonly property color accent: Theme.ink
    readonly property var visual: flow.visual
    readonly property Item completedArtwork: picture
    readonly property bool farewell: cinematic && visual.encore && visual.finale === "farewell"
    readonly property bool canQueueWake: ownsKeyboard
        && !menuOpen
        && !busy
        && !queued
        && !awaitingResponse
        && !flow.sleepPending
        && !flow.accepted
        && !flow.recovering
        && credentials.method === CredentialState.Password
        && availableMethods.includes(CredentialState.Password)

    signal closeMenuRequested()
    signal discardQueuedRequested()
    signal focusRequested()
    signal submitted(string secret)
    signal biometricRetryRequested()
    signal faceAuthenticationRequested()

    onVisibleChanged: {
        if (visible && flow)
            flow.syncClock(true);
    }

    onOwnsKeyboardChanged: {
        if (ownsKeyboard)
            Qt.callLater(restoreInput);
        else if (artwork)
            artwork.stopInspection();
    }

    onCredentialsChanged: submitOnWake = false
    onCanQueueWakeChanged: {
        if (!canQueueWake)
            submitOnWake = false;
    }

    onSceneTimeChanged: {
        if (sceneTime === Timeline.credentialReady) {
            focusInput();
            // Let the flow finish this step first. Submitting can move its
            // endpoint or bring up another prompt straight away.
            if (submitOnWake)
                Qt.callLater(finishWake);
        } else if (sceneTime === 0 || sceneTime > Timeline.credentialReady) {
            submitOnWake = false;
        }
    }

    // The popup puts focus back where it was when it closes, so set ours afterwards.
    onMenuOpenChanged: {
        if (!menuOpen)
            Qt.callLater(restoreInput);
    }

    onAwaitingResponseChanged: {
        if (awaitingResponse)
            Qt.callLater(focusInput);
    }

    function restoreInput() {
        if (ownsKeyboard && inputReady && !menuOpen && !flow.sleepPending)
            access.restoreFocus();
    }

    function interact() {
        flow.syncClock();
        focusRequested();
        flow.interact();
    }

    function inspectKey(event) {
        if (!ownsKeyboard || !inputReady || menuOpen || awaitingResponse)
            return false;
        if (!artwork.inspectKey(event.key))
            return false;
        event.accepted = true;
        interact();
        return true;
    }

    function wake() {
        interact();
        access.focusPassword();
    }

    function focusInput() {
        if (sceneTime === Timeline.credentialReady && ownsKeyboard && !menuOpen)
            access.focusPassword();
    }

    function submitPassword(secret) {
        if (!inputReady || busy || queued || !secret.length)
            return;
        if (flow.preview)
            flow.resolve(secret === "demo");
        else
            submitted(secret);
        access.clear();
    }

    function inject() {
        flow.inject();
    }

    function finishWake() {
        if (!submitOnWake)
            return;
        submitOnWake = false;
        if (canQueueWake && inputReady)
            submitPassword(credentials.text);
    }

    Connections {
        target: surface.credentials
        function onTextChanged() {
            surface.submitOnWake = false;
        }
    }

    Connections {
        target: surface.flow
        function onRecovered() {
            access.clear();
            surface.focusInput();
        }
        function onEnteredDormancy() {
            access.clear();
        }
        function onSleepPendingChanged() {
            if (surface.flow.sleepPending)
                access.clear();
            else
                Qt.callLater(surface.restoreInput);
        }
    }

    Component.onCompleted: {
        if (ownsKeyboard) {
            forceActiveFocus();
            if (inputReady)
                Qt.callLater(restoreInput);
        }
    }

    // Moving the pointer anywhere counts as activity, but it must not wake a
    // dark screen or move focus.
    HoverHandler {
        id: activity
        blocking: false
        readonly property point position: point.position
        onPositionChanged: {
            if (surface.inputReady && hovered)
                surface.flow.interact();
        }
    }

    TapHandler {
        onPressedChanged: {
            if (pressed)
                surface.interact();
        }
    }

    Keys.priority: Keys.BeforeItem
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            artwork.reset();
            credentials.clear();
            if (queued)
                discardQueuedRequested();
            closeMenuRequested();
            event.accepted = true;
            return;
        }
        if (inspectKey(event))
            return;
        if (event.key === Qt.Key_F5 && flow.preview) {
            flow.resolve(true);
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_F6 && flow.preview) {
            flow.resolve(false);
            event.accepted = true;
            return;
        }
        if (sceneTime === Timeline.sessionReady && flow.outcome === "failure"
                && [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) {
            inject();
            event.accepted = true;
            return;
        }
        if (flow.sleepPending) {
            event.accepted = true;
            return;
        }
        if (sceneTime < Timeline.credentialReady) {
            interact();
            if (availableMethods.includes(CredentialState.Password)) {
                credentials.method = CredentialState.Password;
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (!event.isAutoRepeat && credentials.text.length && canQueueWake)
                        submitOnWake = true;
                } else if (event.key === Qt.Key_Backspace) {
                    credentials.text = credentials.text.slice(0, -1);
                } else if (event.text
                        && !/[\u0000-\u001f\u007f]/.test(event.text)
                        && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                    credentials.text = (credentials.text + event.text).slice(0, 512);
                }
            }
            event.accepted = true;
            return;
        }
        interact();
    }

    Rectangle {
        id: picture
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0
                color: "#101011"
            }
            GradientStop {
                position: 0.42
                color: "#1c1916"
            }
            GradientStop {
                position: 1
                color: Theme.background
            }
        }

        CrimsonStage {
            id: stage

            CrimsonBreachField {
                frame: surface.visual
                layout: surface.layout
                bleedX: stage.bleedX
                bleedY: stage.bleedY
                visible: surface.sceneTime > 0
            }

            CrimsonFrame {
                now: surface.flow.now
                scene: surface.visual
                takeoverOpacity: encore.takeoverOpacity
                spoofed: encore.glitch
            }

            CrimsonBoard {
                id: artwork
                objectName: "sessionArtwork"
                anchors.fill: parent
                visible: surface.sceneTime > 0
                enabled: !surface.menuOpen && !surface.flow.sleepPending
                frame: surface.visual
                layout: surface.layout
                animate: visible && surface.animate
                cinematic: visible && surface.cinematic
                pending: surface.sceneTime === Timeline.authPending
                    && surface.flow.endpoint === Timeline.authPending
                onDeploy: surface.inject()
                onInspected: surface.interact()
            }

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                y: surface.layout.accessY
                width: access.width
                height: access.height
                scale: surface.layout.accessScale
                transformOrigin: Item.Top

                SwitchboardAccess {
                    id: access
                    anchors.centerIn: parent
                    frame: surface.visual
                    login: !!surface.footerContent
                    userLabel: surface.userLabel
                    animate: surface.cinematic
                    serviceFailed: surface.flow.failed
                    accent: surface.accent
                    credentials: surface.credentials
                    awaitingResponse: surface.awaitingResponse
                    responseSecret: surface.responseSecret
                    queued: surface.queued
                    faceWorking: surface.faceWorking
                    fingerprintWorking: surface.fingerprintWorking
                    inputReady: surface.inputReady
                    busy: surface.busy
                    methods: surface.availableMethods
                    passwordStatus: surface.passwordStatus
                    faceStatus: surface.faceStatus
                    fingerprintStatus: surface.fingerprintStatus
                    opacity: surface.reducedMotion
                        ? (surface.sceneTime > 0 ? 1 : 0)
                        : Timeline.span(surface.sceneTime, 0.45, 0.95)
                    scale: 0.80 + 0.20 * opacity
                    visible: surface.sceneTime > 0
                    onRecoverRequested: surface.inject()
                    onInteracted: surface.interact()
                    onNavigationKey: event => surface.inspectKey(event)
                    onSubmitted: secret => surface.submitPassword(secret)
                    onFaceRequested: surface.faceAuthenticationRequested()
                    onFingerprintRequested: surface.biometricRetryRequested()
                }

                Loader {
                    x: 257
                    y: 7
                    width: 617
                    height: 33
                    z: 5
                    visible: surface.inputReady
                    sourceComponent: surface.footerContent
                }
            }

            CrimsonEncore {
                id: encore
                frame: surface.visual
                animate: surface.cinematic
            }

            CrimsonClock {
                now: surface.flow.now
                time: surface.sceneTime
                MouseArea {
                    anchors.fill: parent
                    onClicked: surface.wake()
                }
            }
        }
    }

    CrimsonFarewell {
        visible: surface.farewell
        t: surface.sceneTime
    }
}
