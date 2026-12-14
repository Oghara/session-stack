// Only the managed launcher should set
// the acknowledgement and marker that enable WlSessionLock.
import QtQuick
import QtQuick.Window
import "common" as Common
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    readonly property string requestedMode: Quickshell.env("SESSION_STACK_LOCK_MODE") || "preview"
    readonly property string lockAcknowledgement: Quickshell.env("SESSION_STACK_LOCK_ACK") || ""
    readonly property string unlockMarkerPath: Quickshell.env("SESSION_STACK_UNLOCK_MARKER") || ""
    readonly property string localPamDirectory: Quickshell.env("SESSION_STACK_TEST_PAM_DIR") || ""
    readonly property bool localAuthCheck: requestedMode === "local-auth-check"
    readonly property bool motionSurfaceRequested:
        Quickshell.env("SESSION_STACK_LOCK_MOTION_PREVIEW") === "1"
    readonly property bool motionPreview: requestedMode === "preview"
        && motionSurfaceRequested
    readonly property bool motionAuthCheck: requestedMode === "auth-check"
        && motionSurfaceRequested
    readonly property bool motionPreviewAutoUnlock:
        Quickshell.env("SESSION_STACK_LOCK_MOTION_AUTO_UNLOCK") !== "0"
    readonly property bool motionPreviewDanger:
        Quickshell.env("SESSION_STACK_LOCK_MOTION_DANGER") === "1"
    readonly property bool lockGuardValid: lockAcknowledgement === "I_HAVE_TTY_RECOVERY"
        && unlockMarkerPath !== ""
    readonly property bool realLock: requestedMode === "lock" && lockGuardValid
        && enabledMethods.includes("password")
    readonly property bool authenticatingMode: requestedMode === "pam-check"
        || requestedMode === "auth-check" || localAuthCheck || realLock
    readonly property var enabledMethods: (Quickshell.env("SESSION_STACK_ENABLED_METHODS") || "password").split(",")
    readonly property bool passwordEnabled: authenticatingMode && enabledMethods.includes("password")
    readonly property bool faceEnabled: enabledMethods.includes("face")
    readonly property bool fingerprintEnabled: enabledMethods.includes("fingerprint")
    readonly property bool biometricsEnabled: authenticatingMode && (faceEnabled || fingerprintEnabled)
    readonly property var availableMethods: {
        const methods = [];
        if (enabledMethods.includes("password")) methods.push(0);
        if (faceEnabled) methods.push(1);
        if (fingerprintEnabled) methods.push(2);
        return methods;
    }
    readonly property string initialStatusText: requestedMode === "lock" && !realLock
        ? "Lock guard refused."
        : requestedMode === "auth-check" || localAuthCheck
            ? "Authentication test. Your session is not locked."
            : requestedMode === "pam-check"
                ? "Password test. Your session is not locked."
                : requestedMode === "preview"
                    ? "Preview. No authentication or screen locking."
                    : "Requesting the compositor session lock…"
    readonly property string statusText: auth.statusText
    readonly property string passwordStatus: auth.passwordStatus
    readonly property string faceStatus: auth.faceStatus
    readonly property string fingerprintStatus: auth.fingerprintStatus
    readonly property bool faceRequested: auth.faceRequested
    readonly property bool faceWorking: auth.faceWorking
    readonly property bool fingerprintWorking: auth.fingerprintWorking
    readonly property bool unlockCommitted: auth.accepted
    readonly property string authenticationMethod: auth.authenticationMethod
    readonly property int clearGeneration: auth.clearGeneration
    readonly property bool passwordBusy: auth.passwordBusy
    property int workerCleanupChecks: 0
    property bool cleanupComplete: false

    Common.CredentialState { id: credentialState }
    Common.DisplayState { id: displays; screens: Quickshell.screens }
    Connections {
        target: auth
        function onClearGenerationChanged() { credentialState.clear(); }
        function onAcceptedChanged() { if (auth.accepted) credentialState.clear(); }
        function onSystemSleepPendingChanged() {
            if (!auth.systemSleepPending || unlockHandoff.releaseStarted) return;
            prepareDeadline.stop();
            for (const overlay of openings.instances) overlay.dismiss();
        }
    }

    function tryOpening() {
        if (!realLock || !sceneFlow.handoffSent || unlockHandoff.releaseStarted) return;
        for (const overlay of openings.instances) {
            if (!overlay.prepared && !overlay.cancelled) return;
        }
        unlockHandoff.complete();
    }

    // Rendering must never be necessary to release an authenticated lock.
    Timer {
        id: prepareDeadline
        interval: 250
        onTriggered: unlockHandoff.complete()
    }
    Timer {
        id: revealLifetime
        interval: 950
        onTriggered: {
            for (const overlay of openings.instances) overlay.dismiss();
            if (root.cleanupComplete) Qt.quit();
        }
    }

    function finishUnlock(method) {
        auth.statusText = method + " accepted. Unlocking…";
        prepareDeadline.stop();
        auth.shutdownAuthentication();
        sessionLock.locked = false;
        workerCleanupChecks = 0;
        unlockCleanupTimer.restart();
        for (const overlay of openings.instances) {
            if (overlay.prepared && !overlay.cancelled) revealLifetime.restart();
            overlay.open();
        }
    }

    // Inject service objects so the controller remains testable with fakes.
    readonly property string pamDirectory: root.localAuthCheck
        ? root.localPamDirectory : "/etc/pam.d"

    LockPamChannel {
        id: passwordPamChannel
        config: "session-stack-lock-password"
        configDirectory: root.pamDirectory
    }

    LockPamChannel {
        id: facePamChannel
        config: "session-stack-lock-face"
        configDirectory: root.pamDirectory
    }

    LockPamChannel {
        id: fingerprintPamChannel
        config: "session-stack-lock-fingerprint"
        configDirectory: root.pamDirectory
    }

    // The controller consumes readings; the shell only controls process lifetime.
    LockLidMonitor {
        id: lidStateMonitor
        shouldRun: auth.lidMonitorShouldRun
    }

    LockSleepMonitor {
        id: sleepMonitor
        shouldRun: root.realLock && !unlockHandoff.releaseStarted
        onStateRead: state => auth.handleSleepEvent(state)
        onFailed: {
            if (shouldRun) {
                auth.shutdownAuthentication();
                console.error("Sleep monitor unavailable; handing the lock to Hyprlock recovery");
                Qt.exit(1);
            }
        }
    }

    LockAuthController {
        id: auth
        requestedMode: root.requestedMode
        passwordEnabled: root.passwordEnabled
        biometricsEnabled: root.biometricsEnabled
        realLock: root.realLock
        sessionSecure: sessionLock.secure
        localAuthCheck: root.localAuthCheck
        faceEnabled: root.faceEnabled
        fingerprintEnabled: root.fingerprintEnabled
        initialStatusText: root.initialStatusText
        passwordChannel: passwordPamChannel
        faceChannel: facePamChannel
        fingerprintChannel: fingerprintPamChannel
        lidMonitor: lidStateMonitor
        lifecycleManaged: root.authenticatingMode

        onAuthenticationAccepted: method => unlockHandoff.queue(method)
        onLockUnconfirmed: {
            // No unlock marker. The managed launcher takes over with Hyprlock.
            console.error("Compositor lock unconfirmed; requesting Hyprlock recovery");
            Qt.exit(1);
        }
    }

    Common.SwitchboardFlow {
        id: sceneFlow
        accepted: root.unlockCommitted
        rejected: auth.rejected
        failed: auth.infrastructureError
        busy: root.passwordBusy
        awaitingResponse: auth.awaitingResponse
        idleBlocked: auth.workersActive
        preview: root.requestedMode === "preview"
        sleepPending: auth.systemSleepPending
        reducedMotion: ["1","true","yes"].includes(
            (Quickshell.env("SESSION_STACK_LOCK_REDUCED_MOTION") || "").toLowerCase())
        onQuarantineRequested: auth.enterQuarantine()
        onRecovered: auth.leaveQuarantine(false)
        onCompleted: {
            // Acceptance queues the handoff later in the same signal delivery.
            if (root.realLock) {
                if (reducedMotion) Qt.callLater(unlockHandoff.complete);
                else {
                    prepareDeadline.start();
                    Qt.callLater(root.tryOpening);
                }
            } else if (reducedMotion) {
                Qt.quit();
            } else {
                previewDeadline.start();
                desktopAccess.capture(previewLoader.item);
            }
        }
    }

    LockUnlockHandoff {
        id: unlockHandoff
        enabled: auth.releaseAuthorized
        onReleaseRequested: method => root.finishUnlock(method)
    }

    Component.onCompleted: {
        // Never replace a live ext-session-lock client through hot reload.
        Quickshell.watchFiles = false;

        if (requestedMode === "lock" && !realLock) {
            console.error("Real lock requires the managed launcher and a password fallback");
            Qt.callLater(function() { Qt.exit(1); });
        } else if (requestedMode === "auth-check" || localAuthCheck) {
            Qt.callLater(auth.beginBiometricWorkers);
        }
    }

    Timer {
        id: unlockCleanupTimer
        interval: 100
        repeat: true
        onTriggered: {
            root.workerCleanupChecks += 1;

            if (!auth.workersActive) {
                stop();
                unlockMarkerWriter.running = true;
            } else if (root.workerCleanupChecks >= 50) {
                console.warn("Timed out waiting for PAM worker cleanup after unlock");
                stop();
                unlockMarkerWriter.running = true;
            }
        }
    }

    Process {
        id: unlockMarkerWriter
        command: ["/usr/bin/touch", root.unlockMarkerPath]
        onExited: {
            root.cleanupComplete = true;
            if (!revealLifetime.running) Qt.quit();
        }
    }

    IpcHandler {
        target: "lockPrototype"

        function status(): string {
            if (root.requestedMode === "lock" && !root.realLock)
                return "guard-refused";
            if (root.realLock)
                return sessionLock.secure ? "secure" : "requesting-lock";
            return root.requestedMode;
        }

        function authStatus(): string {
            return JSON.stringify({
                password: root.passwordStatus,
                face: root.faceStatus,
                fingerprint: root.fingerprintStatus,
                accepted: root.unlockCommitted,
                sleepPending: auth.systemSleepPending,
                workersActive: auth.workersActive
            });
        }

        function prepareForSleep(): string {
            if (!root.realLock) return "";
            if (!sessionLock.secure || unlockHandoff.releaseStarted)
                return "stopping";
            const paused = auth.pauseForSleep();
            return paused && sleepMonitor.ready ? "paused" : "stopping";
        }

        function retryBiometrics(): string {
            // A preview cannot vouch for a lock or obscure a managed Hyprlock.
            if (!root.realLock) return "";
            if (!sessionLock.secure || unlockHandoff.releaseStarted)
                return "stopping";
            return auth.resumeFromSleep() ? "retrying" : "stopping";
        }

        function previewScene(time: real, outcome: string, recovery: bool): string {
            if (root.requestedMode !== "preview" || !previewLoader.item)
                return "refused";
            return sceneFlow.seek({time, outcome, recovery}) ? "ready" : "invalid";
        }

        function previewReplay(descriptor: string): string {
            if (root.requestedMode !== "preview" || !previewLoader.item) return "refused";
            try {
                const spec = JSON.parse(descriptor);
                if (!sceneFlow.seek(spec)) return "invalid";
                return "ready";
            } catch (error) {
                return "invalid";
            }
        }

        function capturePreview(path: string): string {
            if (root.requestedMode !== "preview" || !previewLoader.item)
                return "refused";
            previewLoader.item.grabToImage(result => result.saveToFile(path));
            return "capturing";
        }

        function closePreview(): string {
            if (root.realLock)
                return "refused: real lock requires successful authentication";

            auth.shutdownAuthentication();
            Qt.quit();
            return "closing";
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: root.realLock

        onSecureChanged: {
            auth.handleSessionSecurityChanged(secure);
        }

        WlSessionLockSurface {
            id: lockSurface
            color: "#11111b"

            Common.SessionSurface {
                id: lockArtwork
                Connections {
                    target: sceneFlow
                    function onCompleted() {
                        if (!root.realLock || !root.unlockCommitted || sceneFlow.reducedMotion
                                || unlockHandoff.releaseStarted) return;
                        for (const overlay of openings.instances) {
                            if (overlay.modelData === lockSurface.screen) overlay.capture(lockArtwork);
                        }
                    }
                }
                flow: sceneFlow
                anchors.fill: parent
                ownsKeyboard: displays.keyboardScreen === displayName
                onFocusRequested: displays.request(displayName)
                Window.onActiveChanged: { if (Window.active) displays.request(displayName); }
                previewMode: false
                authenticationMode: true
                displayName: lockSurface.screen ? lockSurface.screen.name : "display"
                passwordStatus: root.passwordStatus
                faceStatus: root.faceStatus
                fingerprintStatus: root.fingerprintStatus
                availableMethods: root.availableMethods
                busy: root.passwordBusy
                credentials: credentialState
                awaitingResponse: auth.awaitingResponse
                responseSecret: auth.responseSecret
                reducedMotion: sceneFlow.reducedMotion
                userLabel: Quickshell.env("USER")
                faceWorking: auth.faceWorking
                fingerprintWorking: auth.fingerprintWorking
                demoUnlock: false
                demoDanger: false
                onTerminalPhaseChanged: auth.setSurfaceActive(
                    lockSurface, terminalPhase === "active")
                onSubmitted: secret => auth.submit(secret)
                onBiometricRetryRequested: auth.retryBiometricWorkers()
                onFaceAuthenticationRequested: auth.requestFaceAuthentication()
                Component.onDestruction: auth.unregisterSurface(lockSurface)
            }
        }
    }

    // Keep each overlay independent of the WlSessionLockSurface lifetime.
    Variants {
        id: openings
        model: root.realLock && !auth.systemSleepPending && !sceneFlow.reducedMotion
            ? Quickshell.screens : []
        DesktopAccessSequence {
            required property var modelData
            screen: modelData
            onReady: Qt.callLater(root.tryOpening)
        }
    }

    Timer { id: previewDeadline; interval: 2400; onTriggered: Qt.quit() }
    DesktopAccessSequence {
        id: desktopAccess
        screen: previewWindow.screen
        onReady: {
            previewWindow.visible = false;
            open();
        }
        onFinished: if (!root.realLock) Qt.quit()
    }

    FloatingWindow {
        id: previewWindow
        visible: root.requestedMode !== "lock"
        implicitWidth: 960
        implicitHeight: 680
        color: "#11111b"
        title: "Session Stack lock test window"
        onClosed: {
            auth.shutdownAuthentication();
            Qt.quit();
        }

        Loader {
            id: previewLoader
            anchors.fill: parent
            active: root.requestedMode !== "lock"
            sourceComponent: motionSurfaceComponent

            Component {
                id: motionSurfaceComponent

                Common.SessionSurface {
                    flow: sceneFlow
                    previewMode: true
                    authenticationMode: root.requestedMode !== "preview"
                    displayName: root.requestedMode === "preview"
                        ? "preview" : "authentication test"
                    passwordStatus: root.requestedMode === "preview" ? "Preview  /  type demo" : root.passwordStatus
                    faceStatus: root.requestedMode === "preview" ? "Preview  /  F5 pass  F6 fail" : root.faceStatus
                    fingerprintStatus: root.requestedMode === "preview" ? "Preview  /  F5 pass  F6 fail" : root.fingerprintStatus
                    availableMethods: root.availableMethods
                    busy: root.passwordBusy
                    credentials: credentialState
                    awaitingResponse: auth.awaitingResponse
                    responseSecret: auth.responseSecret
                    reducedMotion: sceneFlow.reducedMotion
                    userLabel: Quickshell.env("USER")
                    faceWorking: auth.faceWorking
                    fingerprintWorking: auth.fingerprintWorking
                    demoUnlock: root.motionPreview && root.motionPreviewAutoUnlock
                    demoDanger: root.motionPreview && root.motionPreviewDanger
                    onTerminalPhaseChanged: auth.setSurfaceActive(
                        previewWindow, terminalPhase === "active")
                    onSubmitted: secret => auth.submit(secret)
                    onBiometricRetryRequested: auth.retryBiometricWorkers()
                    onFaceAuthenticationRequested: auth.requestFaceAuthentication()
                }
            }
        }
    }
}
