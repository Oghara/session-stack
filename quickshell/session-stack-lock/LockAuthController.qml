import QtQuick

Item {
    id: controller

    enum Result {
        NoResult,
        Checking,
        Accepted,
        Rejected,
        InfrastructureError
    }

    required property string requestedMode
    required property bool passwordEnabled
    required property bool biometricsEnabled
    required property bool realLock
    required property bool sessionSecure
    required property bool faceEnabled
    required property bool fingerprintEnabled
    required property var passwordChannel
    required property var faceChannel
    required property var fingerprintChannel
    required property var lidMonitor
    property bool lifecycleManaged: false
    property bool surfaceActive: !lifecycleManaged
    property bool systemSleepPending: false
    property int securityTimeout: 4000
    property bool securityConfirmed: false
    property bool quarantined: false
    property bool shuttingDown: false
    property var activeSurfaceTokens: []

    property int result: LockAuthController.NoResult
    property bool passwordBusy: false
    property bool passwordResponseSent: false
    property bool awaitingResponse: false
    property bool responseSecret: true
    property bool accepted: false
    property string authenticationMethod: ""
    property bool lidStateKnown: false
    property bool lidClosed: true
    property int clearGeneration: 0
    // Epochs reject late PAM callbacks from aborted attempts.
    property int passwordGeneration: 0
    property int passwordAttempt: -1
    property string pendingSecret: ""
    property string passwordStatus: passwordEnabled ? "Password ready" : "Password inactive"
    readonly property string faceStatus: face.status
    readonly property string fingerprintStatus: fingerprint.status
    readonly property bool faceWorking: face.working
    readonly property bool fingerprintWorking: fingerprint.working

    readonly property bool workersActive: passwordChannel.active
        || faceChannel.active || fingerprintChannel.active
    // The fingerprint scan runs whenever the terminal is awake and restarts
    // with it, so only attempts the user started may hold the terminal awake.
    readonly property bool idleBlocked: passwordChannel.active || faceChannel.active
    // An accepted conversation is revocable until the compositor is released.
    readonly property bool releaseAuthorized: realLock && accepted && sessionSecure
        && !systemSleepPending && !shuttingDown
    // A stopped monitor counts as an unreadable lid while it should be running.
    readonly property bool lidMonitorShouldRun: biometricsEnabled && surfaceActive
        && !systemSleepPending && !accepted && !shuttingDown
    readonly property bool rejected: result === LockAuthController.Rejected
    readonly property bool infrastructureError:
        result === LockAuthController.InfrastructureError
    readonly property string quarantineNotice:
        "Black ICE quarantine. Jack in the ICEbreaker to try again."

    signal authenticationAccepted(string method)
    signal lockUnconfirmed()

    visible: false
    width: 0
    height: 0

    readonly property string biometricBlock: {
        if (systemSleepPending)
            return "Biometrics paused for system sleep";
        if (accepted || shuttingDown || !biometricsEnabled)
            return "Biometrics inactive";
        if (quarantined)
            return quarantineNotice;
        if (!surfaceActive)
            return "Waiting for terminal activation";
        if (requestedMode !== "auth-check" && !(realLock && sessionSecure))
            return "Waiting for secure start";
        if (!lidStateKnown)
            return "Waiting for lid state";
        if (lidClosed)
            return "Biometrics disabled while lid is closed";
        return "";
    }

    BiometricWorker {
        id: face
        channel: controller.faceChannel
        label: "Face"
        startingMessage: "Starting camera…"
        enabled: controller.faceEnabled
        blockedReason: controller.biometricBlock
        retryInterval: 5000
        onMatched: controller.commitAuthentication(label)
    }
    BiometricWorker {
        id: fingerprint
        channel: controller.fingerprintChannel
        label: "Fingerprint"
        startingMessage: "Starting reader…"
        enabled: controller.fingerprintEnabled
        blockedReason: controller.biometricBlock
        automatic: true
        retryInterval: 3000
        onMatched: controller.commitAuthentication(label)
    }

    function clearPendingPassword() {
        pendingSecret = "";
        passwordBusy = false;
        passwordResponseSent = false;
        awaitingResponse = false;
        responseSecret = true;
    }

    function invalidatePasswordAttempt() {
        passwordGeneration += 1;
        clearPendingPassword();
    }

    function setPasswordInfrastructureError(message) {
        const firstReport = result !== LockAuthController.InfrastructureError;
        clearPendingPassword();
        result = LockAuthController.InfrastructureError;
        passwordStatus = message;
        if (firstReport)
            clearGeneration += 1;
    }

    function setSurfaceActive(surfaceToken, active) {
        if (!lifecycleManaged || surfaceToken === null
                || surfaceToken === undefined)
            return;

        const nextTokens = activeSurfaceTokens.slice();
        const tokenIndex = nextTokens.indexOf(surfaceToken);
        if (active && tokenIndex < 0)
            nextTokens.push(surfaceToken);
        else if (!active && tokenIndex >= 0)
            nextTokens.splice(tokenIndex, 1);
        else
            return;

        activeSurfaceTokens = nextTokens;
        applySurfaceActivity(nextTokens.length > 0);
    }

    function unregisterSurface(surfaceToken) {
        setSurfaceActive(surfaceToken, false);
    }

    function applySurfaceActivity(active) {
        if (surfaceActive === active)
            return;

        surfaceActive = active;
        if (!active) {
            stopBiometricWorkers();
            face.failures = 0;
            fingerprint.failures = 0;
            lidStateKnown = false;
            lidClosed = true;
        }
    }

    function handleSessionSecurityChanged(secure) {
        if (!realLock || shuttingDown)
            return;

        if (!secure) {
            if (securityConfirmed || accepted) {
                shutdownAuthentication();
                lockUnconfirmed();
            }
            return;
        }

        securityConfirmed = true;
        if (systemSleepPending || accepted)
            return;

        fingerprint.start();
    }

    function handleLidState(state) {
        if (systemSleepPending || accepted || shuttingDown || !surfaceActive)
            return;
        const wasOpen = lidStateKnown && !lidClosed;
        lidStateKnown = state === "open" || state === "closed";
        lidClosed = state !== "open";
        if (lidClosed)
            stopBiometricWorkers();
        else if (!wasOpen)
            fingerprint.start();
    }

    function submit(secret) {
        if (passwordBusy || accepted || shuttingDown)
            return;

        if ((realLock && !sessionSecure) || systemSleepPending) {
            clearGeneration += 1;
            return;
        }

        if (quarantined)
            return;

        if (!passwordEnabled) {
            clearGeneration += 1;
            return;
        }

        if (secret.length === 0) {
            passwordStatus = "Enter the account password";
            return;
        }

        if (awaitingResponse) {
            if (!passwordChannel.active)
                return;
            awaitingResponse = false;
            passwordBusy = true;
            passwordChannel.respond(secret);
            return;
        }

        // A cancelled PAM context can still be unwinding on resume. Never
        // assign it the generation of a new attempt.
        if (passwordChannel.active) {
            passwordStatus = "Previous attempt stopping. Try again.";
            clearGeneration += 1;
            return;
        }

        result = LockAuthController.Checking;
        passwordBusy = true;
        passwordResponseSent = false;
        pendingSecret = secret;
        passwordStatus = "Checking…";
        passwordAttempt = passwordGeneration;

        if (!passwordChannel.start()) {
            passwordAttempt = -1;
            setPasswordInfrastructureError("PAM could not start");
        }
    }

    function requestFaceAuthentication() {
        return face.request();
    }

    function requestFingerprintAuthentication() {
        return fingerprint.request();
    }

    function stopBiometricWorkers() {
        face.stop();
        fingerprint.stop();
    }

    function handleSleepEvent(state) {
        if (state === "sleep")
            pauseForSleep();
        else if (state === "resume")
            resumeFromSleep();
    }

    function pauseForSleep() {
        // The launcher polls while PAM and the lid monitor wind down.
        // Revoke the grant and clear the shared draft once per sleep.
        if (!systemSleepPending) {
            systemSleepPending = true;
            accepted = false;
            authenticationMethod = "";
            quarantined = false;
            result = LockAuthController.NoResult;
            clearGeneration += 1;
            passwordStatus = passwordEnabled ? "Password ready" : "Password inactive";
            lidStateKnown = false;
            lidClosed = true;
            stopAuthenticationWorkers();
        }
        return !workersActive && !lidMonitor.running;
    }

    function enterQuarantine() {
        quarantined = true;
        stopBiometricWorkers();
    }

    function leaveQuarantine() {
        quarantined = false;
        result = LockAuthController.NoResult;
        passwordStatus = passwordEnabled ? "Password ready" : "Password inactive";
        // Keep retry limits and never reopen the camera without a new request.
        fingerprint.start();
    }

    function resumeFromSleep() {
        if (shuttingDown)
            return false;
        systemSleepPending = false;
        // Only a new open-lid reading may restart the reader.
        return true;
    }

    function shutdownAuthentication() {
        shuttingDown = true;
        stopAuthenticationWorkers();
    }

    function stopAuthenticationWorkers() {
        invalidatePasswordAttempt();
        if (passwordChannel.active)
            passwordChannel.abort();
        stopBiometricWorkers();
    }

    function commitAuthentication(method) {
        if (accepted || quarantined)
            return;

        if (systemSleepPending || shuttingDown || (realLock && !sessionSecure)) {
            result = LockAuthController.NoResult;
            return;
        }

        authenticationMethod = method.toLowerCase();
        accepted = true;
        result = LockAuthController.Accepted;
        stopAuthenticationWorkers();
        authenticationAccepted(method);
    }

    Connections {
        target: controller.lidMonitor

        function onStateRead(state) {
            controller.handleLidState(state);
        }

        function onStopped() {
            if (controller.lidMonitorShouldRun)
                controller.handleLidState("unknown");
        }
    }

    Connections {
        target: controller.passwordChannel

        function onPrompt(text, responseRequired, responseVisible) {
            if (controller.passwordAttempt !== controller.passwordGeneration) {
                controller.passwordChannel.abort();
                return;
            }

            if (!responseRequired) {
                if (text !== "")
                    controller.passwordStatus = text;
                return;
            }

            if (controller.passwordResponseSent) {
                controller.passwordStatus = text || "Additional response required";
                controller.responseSecret = !responseVisible;
                controller.passwordBusy = false;
                controller.awaitingResponse = true;
                controller.clearGeneration += 1;
                return;
            }

            controller.passwordResponseSent = true;
            controller.passwordChannel.respond(controller.pendingSecret);
            controller.pendingSecret = "";
        }

        function onCompleted(success) {
            if (controller.passwordAttempt !== controller.passwordGeneration
                    || controller.systemSleepPending || controller.shuttingDown)
                return;
            controller.passwordAttempt = -1;
            controller.clearPendingPassword();
            controller.clearGeneration += 1;

            if (success) {
                controller.passwordStatus = "Password accepted";
                controller.commitAuthentication("Password");
            } else if (!controller.accepted) {
                controller.result = LockAuthController.Rejected;
                controller.passwordStatus = "Password rejected — retry available";
            }
        }

        function onFailed(reason) {
            if (controller.passwordAttempt !== controller.passwordGeneration
                    || controller.systemSleepPending || controller.shuttingDown)
                return;
            controller.passwordAttempt = -1;
            controller.setPasswordInfrastructureError("PAM error: " + reason);
        }
    }

    // The compositor decides when the session is secure. That can happen
    // without drawing a frame, for example with no display connected.
    Timer {
        interval: controller.securityTimeout
        running: controller.realLock && !controller.sessionSecure && !controller.shuttingDown
        onTriggered: {
            controller.shutdownAuthentication();
            controller.lockUnconfirmed();
        }
    }
}
