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
    property bool biometricRetryPending: false
    property int biometricRetryChecks: 0
    property var activeSurfaceTokens: []

    property int result: LockAuthController.NoResult
    property bool passwordBusy: false
    property bool passwordResponseSent: false
    property bool awaitingResponse: false
    property bool responseSecret: true
    property bool accepted: false
    property string authenticationMethod: ""
    property bool biometricWorkersStarted: false
    property bool faceRequested: false
    property bool lidStateKnown: false
    property bool lidClosed: true
    property bool biometricPauseFromLid: false
    property bool facePaused: false
    property bool fingerprintPaused: false
    property bool faceWorking: false
    property bool fingerprintWorking: false
    property int faceFailures: 0
    property int fingerprintFailures: 0
    property string faceFailureReason: ""
    property string fingerprintFailureReason: ""
    property int clearGeneration: 0
    // Epochs reject late PAM callbacks from aborted attempts.
    property int passwordGeneration: 0
    property int biometricGeneration: 0
    property int passwordAttempt: -1
    property int faceAttempt: -1
    property int fingerprintAttempt: -1
    property string pendingSecret: ""
    property string passwordStatus: passwordEnabled ? "Password ready" : "Password inactive"
    property string faceStatus: biometricsEnabled ? (lifecycleManaged
        ? "Waiting for terminal activation" : "Waiting for secure start")
        : "Face inactive"
    property string fingerprintStatus: biometricsEnabled ? (lifecycleManaged
        ? "Waiting for terminal activation" : "Waiting for secure start")
        : "Fingerprint inactive"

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
    readonly property int maxBiometricFailures: 3
    readonly property string quarantineNotice:
        "Black ICE quarantine. Jack in the ICEbreaker to try again."

    signal authenticationAccepted(string method)
    signal lockUnconfirmed()

    visible: false
    width: 0
    height: 0

    function biometricWorkersShouldRun() {
        return biometricsEnabled && !accepted && !shuttingDown && surfaceActive
            && !systemSleepPending && lidStateKnown && !lidClosed
            && (requestedMode === "auth-check" || (realLock && sessionSecure));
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

    function invalidateBiometricAttempts() {
        biometricGeneration += 1;
        faceFailureReason = "";
        fingerprintFailureReason = "";
    }

    function resetBiometricFailureState() {
        faceFailures = 0;
        fingerprintFailures = 0;
        facePaused = false;
        fingerprintPaused = false;
        faceFailureReason = "";
        fingerprintFailureReason = "";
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
        faceWorking = false;
        fingerprintWorking = false;
        if (!active) {
            stopBiometricWorkers();
            resetBiometricFailureState();
            faceRequested = false;
            lidStateKnown = false;
            lidClosed = true;
            biometricPauseFromLid = false;
            if (!accepted) {
                faceStatus = "Waiting for terminal activation";
                fingerprintStatus = "Waiting for terminal activation";
            }
            return;
        }

        if (accepted || quarantined)
            return;

        faceStatus = "Waiting for lid state";
        fingerprintStatus = "Waiting for lid state";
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

        if (biometricWorkersStarted)
            retryBiometricWorkers();
        else
            beginBiometricWorkers();
    }

    function handleLidState(state) {
        if (systemSleepPending || accepted || shuttingDown)
            return;
        if (state !== "open" && state !== "closed") {
            lidStateKnown = false;
            lidClosed = true;
            biometricPauseFromLid = true;
            pauseBiometricWorkers("Biometrics disabled because lid state is unavailable");
            return;
        }

        const wasKnown = lidStateKnown;
        const wasClosed = lidClosed;
        lidStateKnown = true;
        lidClosed = state === "closed";

        if (lidClosed) {
            biometricPauseFromLid = true;
            pauseBiometricWorkers("Biometrics disabled while lid is closed");
            return;
        }

        if (!wasKnown || wasClosed || biometricPauseFromLid) {
            biometricPauseFromLid = false;
            retryBiometricWorkers(true);
        }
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
            if (!passwordChannel.active) return;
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

    function beginBiometricWorkers() {
        if (!biometricWorkersShouldRun() || biometricWorkersStarted)
            return;

        biometricWorkersStarted = true;
        startFaceWorker();
        startFingerprintWorker();
    }

    function biometricChannel(kind) {
        return kind === "face" ? faceChannel : fingerprintChannel;
    }

    function biometricRetryTimer(kind) {
        return kind === "face" ? faceRetryTimer : fingerprintRetryTimer;
    }

    function biometricLabel(kind) {
        return kind === "face" ? "Face" : "Fingerprint";
    }

    function startBiometricWorker(kind, startingStatus) {
        if (!biometricWorkersShouldRun() || controller[kind + "Paused"])
            return;
        // Wait for an aborted PAM context to unwind before replacing it.
        if (biometricChannel(kind).active) {
            biometricRetryTimer(kind).restart();
            return;
        }

        controller[kind + "Status"] = startingStatus;
        controller[kind + "Working"] = true;
        controller[kind + "Attempt"] = biometricGeneration;
        if (!biometricChannel(kind).start()) {
            controller[kind + "Attempt"] = -1;
            handleBiometricFailure(kind, biometricLabel(kind) + " PAM could not start");
        }
    }

    function startFaceWorker() {
        if (!faceEnabled) {
            faceWorking = false;
            faceStatus = "Face disabled";
        } else if (!faceRequested) {
            faceWorking = false;
            faceStatus = "Face ID ready. Select to scan.";
        } else {
            startBiometricWorker("face", "Starting camera…");
        }
    }

    function startFingerprintWorker() {
        if (!fingerprintEnabled) {
            fingerprintWorking = false;
            fingerprintStatus = "Fingerprint disabled";
        } else {
            startBiometricWorker("fingerprint", "Starting reader…");
        }
    }

    function requestFaceAuthentication() {
        if (!faceEnabled || accepted || shuttingDown || systemSleepPending
                || quarantined || !biometricWorkersShouldRun() || faceChannel.active)
            return false;

        faceRequested = true;
        faceFailures = 0;
        facePaused = false;
        faceFailureReason = "";
        faceStatus = "Face ID requested";
        startFaceWorker();
        return true;
    }

    function handleBiometricFailure(kind, message) {
        if (controller[kind + "Paused"] || !biometricWorkersShouldRun())
            return;

        controller[kind + "Failures"] += 1;
        if (controller[kind + "Failures"] >= maxBiometricFailures) {
            controller[kind + "Paused"] = true;
            controller[kind + "Working"] = false;
            controller[kind + "Status"] = message + "; paused";
            biometricRetryTimer(kind).stop();
        } else {
            controller[kind + "Working"] = true;
            controller[kind + "Status"] = message + "; retrying…";
            biometricRetryTimer(kind).restart();
        }
    }

    function handleBiometricPrompt(kind, text, responseRequired) {
        const channel = biometricChannel(kind);
        if (controller[kind + "Attempt"] !== biometricGeneration) {
            channel.abort();
            return;
        }

        if (responseRequired) {
            const failure = "Unexpected " + kind + " PAM prompt; worker aborted";
            controller[kind + "FailureReason"] = failure;
            controller[kind + "Status"] = failure;
            controller[kind + "Working"] = false;
            channel.abort();
        } else if (text !== "") {
            controller[kind + "Status"] = text;
            controller[kind + "Working"] = true;
        }
    }

    function handleBiometricCompleted(kind, success) {
        if (controller[kind + "Attempt"] !== biometricGeneration) {
            Qt.callLater(completePendingBiometricRetry);
            return;
        }
        controller[kind + "Attempt"] = -1;
        const label = biometricLabel(kind);
        const reason = controller[kind + "FailureReason"];
        if (success && !reason) {
            controller[kind + "Status"] = label + " accepted";
            controller[kind + "Working"] = false;
            commitAuthentication(label);
        } else {
            controller[kind + "FailureReason"] = "";
            handleBiometricFailure(kind, reason !== "" ? reason : label + " not matched");
        }
    }

    function handleBiometricFailed(kind, reason) {
        if (controller[kind + "Attempt"] !== biometricGeneration)
            return;
        controller[kind + "FailureReason"] = biometricLabel(kind) + " PAM error: " + reason;
        controller[kind + "Status"] = controller[kind + "FailureReason"];
        controller[kind + "Working"] = false;
    }

    function abortBiometricChannels() {
        if (faceChannel.active)
            faceChannel.abort();
        if (fingerprintChannel.active)
            fingerprintChannel.abort();
    }

    function pauseBiometricWorkers(reason) {
        invalidateBiometricAttempts();
        biometricRetryPending = false;
        biometricRetryChecks = 0;
        faceRequested = false;
        facePaused = true;
        fingerprintPaused = true;
        faceRetryTimer.stop();
        fingerprintRetryTimer.stop();
        manualBiometricRetryTimer.stop();
        abortBiometricChannels();

        faceStatus = reason;
        fingerprintStatus = reason;
        faceWorking = false;
        fingerprintWorking = false;
    }

    function handleSleepEvent(state) {
        if (state === "sleep") pauseForSleep();
        else if (state === "resume") resumeFromSleep();
    }

    function pauseForSleep() {
        systemSleepPending = true;
        // Revoke even an accepted attempt during victory or overlay capture.
        // Clear the shared draft even if the last output was just unplugged.
        accepted = false;
        authenticationMethod = "";
        quarantined = false;
        result = LockAuthController.NoResult;
        clearGeneration += 1;
        invalidatePasswordAttempt();
        passwordStatus = passwordEnabled ? "Password ready" : "Password inactive";
        if (passwordChannel.active)
            passwordChannel.abort();
        // Require a fresh lid reading after sleep.
        lidStateKnown = false;
        lidClosed = true;
        pauseBiometricWorkers("Biometrics paused for system sleep");
        return !passwordChannel.active && !faceChannel.active
            && !fingerprintChannel.active && !lidMonitor.running;
    }

    function enterQuarantine() {
        quarantined = true;
        pauseBiometricWorkers(quarantineNotice);
    }

    function leaveQuarantine(retryWorkers) {
        quarantined = false;
        if (retryWorkers)
            retryBiometricWorkers();
    }

    function retryBiometricWorkers(preserveFailureState) {
        if (quarantined || !biometricWorkersShouldRun())
            return;

        biometricWorkersStarted = true;
        if (!preserveFailureState && (faceChannel.active || fingerprintChannel.active)) {
            biometricRetryPending = true;
            biometricRetryChecks = 0;
            invalidateBiometricAttempts();
            abortBiometricChannels();
            manualBiometricRetryTimer.restart();
            return;
        }

        biometricRetryPending = false;
        biometricRetryChecks = 0;
        manualBiometricRetryTimer.stop();
        if (preserveFailureState) {
            facePaused = faceFailures >= maxBiometricFailures;
            fingerprintPaused = fingerprintFailures >= maxBiometricFailures;
        } else {
            faceFailures = 0;
            fingerprintFailures = 0;
            facePaused = false;
            fingerprintPaused = false;
        }
        if (!facePaused) {
            faceStatus = "Manual retry requested";
            faceWorking = true;
        }
        if (!fingerprintPaused) {
            fingerprintStatus = "Manual retry requested";
            fingerprintWorking = true;
        }
        startFaceWorker();
        startFingerprintWorker();
    }

    function completePendingBiometricRetry() {
        if (biometricRetryPending && !faceChannel.active && !fingerprintChannel.active)
            retryBiometricWorkers();
    }

    function resumeFromSleep() {
        if (shuttingDown)
            return false;

        const wasPending = systemSleepPending;
        systemSleepPending = false;
        if (wasPending) {
            facePaused = faceFailures >= maxBiometricFailures;
            fingerprintPaused = fingerprintFailures >= maxBiometricFailures;
            retryBiometricWorkers(true);
        }
        return true;
    }

    function stopBiometricWorkers() {
        faceRetryTimer.stop();
        fingerprintRetryTimer.stop();
        manualBiometricRetryTimer.stop();
        biometricRetryPending = false;
        biometricRetryChecks = 0;
        // Invalidate callbacks before aborting their contexts.
        invalidateBiometricAttempts();
        abortBiometricChannels();

        biometricWorkersStarted = false;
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
        resetBiometricFailureState();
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

    Connections {
        target: controller.faceChannel
        function onPrompt(text, responseRequired) {
            controller.handleBiometricPrompt("face", text, responseRequired);
        }
        function onCompleted(success) { controller.handleBiometricCompleted("face", success); }
        function onFailed(reason) { controller.handleBiometricFailed("face", reason); }
    }

    Connections {
        target: controller.fingerprintChannel
        function onPrompt(text, responseRequired) {
            controller.handleBiometricPrompt("fingerprint", text, responseRequired);
        }
        function onCompleted(success) { controller.handleBiometricCompleted("fingerprint", success); }
        function onFailed(reason) { controller.handleBiometricFailed("fingerprint", reason); }
    }

    // Security is a compositor acknowledgement. A displayless dock or
    // sleeping panel can be secure without presenting a single frame.
    Timer {
        interval: controller.securityTimeout
        running: controller.realLock && !controller.sessionSecure && !controller.shuttingDown
        onTriggered: {
            controller.shutdownAuthentication();
            controller.lockUnconfirmed();
        }
    }

    Timer {
        id: faceRetryTimer
        interval: 5000
        onTriggered: controller.startFaceWorker()
    }

    Timer {
        id: fingerprintRetryTimer
        interval: 3000
        onTriggered: controller.startFingerprintWorker()
    }

    Timer {
        id: manualBiometricRetryTimer
        interval: 250
        onTriggered: {
            if (!controller.biometricRetryPending)
                return;

            if (!controller.faceChannel.active && !controller.fingerprintChannel.active) {
                controller.retryBiometricWorkers();
                return;
            }

            controller.biometricRetryChecks += 1;
            if (controller.biometricRetryChecks < 40)
                restart();
            else
                controller.biometricRetryPending = false;
        }
    }
}
