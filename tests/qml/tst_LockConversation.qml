import QtQuick
import QtTest
import "../../quickshell/common" as Common
import "../../quickshell/session-stack-lock" as Lock

TestCase {
    name: "LockConversation"
    Component {
        id: channelFactory
        QtObject {
            property bool active: false
            property int starts: 0
            property bool failStart: false
            property bool delayAbort: false
            property string response: ""
            signal prompt(string text, bool required, bool visible)
            signal completed(bool success)
            signal failed(string reason)
            function start() { starts++; if (failStart) return false; active = true; return true; }
            function respond(text) { response = text; }
            function abort() { if (!delayAbort) active = false; }
        }
    }
    Component {
        id: lidFactory
        QtObject {
            property bool running: false
            signal stateRead(string state)
            signal stopped()
        }
    }
    Component {
        id: authFactory
        Lock.LockAuthController {
            requestedMode: "auth-check"
            passwordEnabled: true
            biometricsEnabled: false
            realLock: false
            sessionSecure: false
            faceEnabled: false
            fingerprintEnabled: false
        }
    }
    Component {
        id: flowFactory
        Common.SwitchboardFlow {
            property var controller
            accepted: controller.accepted
            rejected: controller.rejected
            failed: controller.infrastructureError
            busy: controller.passwordBusy
            awaitingResponse: controller.awaitingResponse
            sleepPending: controller.systemSleepPending
            preview: false
            onQuarantineRequested: controller.enterQuarantine()
            onRecovered: controller.leaveQuarantine()
        }
    }
    Component {
        id: handoffFactory
        Lock.LockUnlockHandoff {
            id: handoff
            required property var authController
            property int releases: 0
            enabled: authController.releaseAuthorized
            onReleaseRequested: releases += 1
            property Connections events: Connections {
                target: handoff.authController
                function onAuthenticationAccepted(method) { handoff.queue(method); }
            }
        }
    }
    property var auth
    property var password
    function init() {
        password = createTemporaryObject(channelFactory, this);
        auth = createTemporaryObject(authFactory, this, {
            passwordChannel: password,
            faceChannel: createTemporaryObject(channelFactory, this),
            fingerprintChannel: createTemporaryObject(channelFactory, this),
            lidMonitor: createTemporaryObject(lidFactory, this)
        });
    }
    function requestSecondPrompt() {
        auth.submit("first");
        password.prompt("Password:", true, false);
        compare(password.response, "first");
        password.prompt("Verification code:", true, true);
        verify(auth.awaitingResponse);
        verify(!auth.passwordBusy);
        verify(!auth.responseSecret);
        verify(!auth.accepted);
    }
    function secureFakeLock() {
        // All channels are inert test objects. No compositor or PAM is used.
        auth.requestedMode = "lock";
        auth.realLock = true;
        auth.sessionSecure = true;
        auth.handleSessionSecurityChanged(true);
        return createTemporaryObject(handoffFactory, this, { authController: auth });
    }
    function acceptPassword() {
        auth.submit("fixture");
        password.prompt("Password:", true, false);
        password.active = false;
        password.completed(true);
        verify(auth.accepted);
    }
    function test_sleepRevokesPendingUnlock_data() {
        return [{ tag: "victory", time: 2 }, { tag: "capturing", time: 10 }];
    }
    function test_sleepRevokesPendingUnlock(data) {
        const handoff = secureFakeLock();
        const flow = createTemporaryObject(flowFactory, this, { controller: auth });
        flow.animation.running = false;
        flow.wake();
        flow.advance(3);
        handoff.watchdogInterval = 30;
        acceptPassword();
        flow.advance(data.time);
        compare(flow.handoffSent, data.time === 10);
        compare(handoff.pendingMethod, "Password");
        auth.handleSleepEvent("sleep");
        verify(!auth.accepted);
        verify(!auth.releaseAuthorized);
        compare(auth.authenticationMethod, "");
        compare(handoff.pendingMethod, "");
        verify(!handoff.watchdog.running);
        verify(!handoff.complete());
        auth.handleSleepEvent("resume");
        wait(60);
        compare(handoff.releases, 0);
        verify(!flow.handoffSent);
        verify(flow.inputReady);
        verify(!handoff.complete());
        acceptPassword();
        flow.advance(10);
        verify(flow.handoffSent);
        verify(handoff.complete());
        verify(!handoff.complete());
        compare(handoff.releases, 1);
    }
    function test_watchdogRequiresLiveGrantAndReleasesOnce() {
        const handoff = secureFakeLock();
        handoff.watchdogInterval = 20;
        verify(!handoff.queue("Password"));
        verify(!handoff.complete());
        acceptPassword();
        // Simulate missing presentation callbacks after a valid acceptance.
        tryCompare(handoff, "releases", 1);
        verify(!handoff.complete());
        verify(!handoff.queue("Password"));
        compare(handoff.releases, 1);
    }
    function test_securityLossInvalidatesQueuedRelease() {
        const handoff = secureFakeLock();
        acceptPassword();
        auth.sessionSecure = false;
        auth.handleSessionSecurityChanged(false);
        verify(!handoff.complete());
        auth.sessionSecure = true;
        verify(auth.shuttingDown);
        verify(!handoff.complete());
        compare(handoff.releases, 0);
    }
    function test_missingConfirmationRequestsRecoveryWithoutUnlock() {
        let failures = 0;
        auth.lockUnconfirmed.connect(() => failures++);
        auth.securityTimeout = 20;
        auth.realLock = true;
        auth.submit("fixture");
        compare(password.starts, 0);
        tryVerify(() => failures === 1);
        verify(auth.shuttingDown);
        verify(!auth.releaseAuthorized);
    }
    function test_noOutputsAndWakeRequireSecurityButNoRendering() {
        const handoff = secureFakeLock();
        auth.securityTimeout = 20;
        auth.lifecycleManaged = true;
        compare(auth.activeSurfaceTokens.length, 0);
        let failures = 0;
        auth.lockUnconfirmed.connect(() => failures++);
        auth.handleSleepEvent("sleep");
        auth.handleSleepEvent("resume");
        wait(60);
        compare(failures, 0);
        verify(!auth.shuttingDown);
        auth.submit("fresh");
        auth.sessionSecure = false;
        auth.handleSessionSecurityChanged(false);
        compare(failures, 1);
        verify(!password.active);
        password.completed(true);
        verify(!handoff.complete());
        verify(!auth.accepted);
    }
    function test_contextErrorsCannotBeOverriddenByLateSuccess() {
        const handoff = secureFakeLock();
        auth.submit("fixture");
        password.failed("fixture");
        password.active = false;
        password.completed(true);
        verify(auth.infrastructureError);
        verify(!auth.accepted);
        auth.biometricsEnabled = true;
        auth.faceEnabled = true;
        auth.fingerprintEnabled = true;
        auth.handleLidState("open");
        verify(auth.requestFaceAuthentication());
        auth.faceChannel.prompt("unexpected", true, false);
        auth.faceChannel.completed(true);
        auth.fingerprintChannel.failed("fixture");
        auth.fingerprintChannel.active = false;
        auth.fingerprintChannel.completed(true);
        verify(!auth.accepted);
        verify(!handoff.complete());
    }
    function test_biometricErrorsWithoutCompletionCanRetry() {
        auth.biometricsEnabled = auth.faceEnabled = auth.fingerprintEnabled = true;
        auth.handleLidState("open");
        verify(auth.requestFaceAuthentication());
        auth.faceChannel.prompt("unexpected", true, false);
        verify(auth.faceStatus.includes("Unexpected Face"));
        auth.fingerprintChannel.failed("reader disconnected");
        verify(auth.fingerprintStatus.includes("reader disconnected"));
        verify(auth.requestFaceAuthentication());
        verify(auth.requestFingerprintAuthentication());
        compare(auth.faceChannel.starts, 2);
        compare(auth.fingerprintChannel.starts, 2);
        verify(!auth.accepted);
    }
    function test_explicitRetryWaitsForAbortedReader() {
        auth.biometricsEnabled = auth.fingerprintEnabled = true;
        auth.handleLidState("open");
        const reader = auth.fingerprintChannel;
        reader.delayAbort = true;
        verify(auth.requestFingerprintAuthentication());
        verify(auth.requestFingerprintAuthentication());
        verify(auth.fingerprintStatus.includes("Restarting"));
        reader.completed(true);
        verify(!auth.accepted);
        compare(reader.starts, 1);
        reader.active = false;
        tryCompare(reader, "starts", 2);
        verify(reader.active);
        verify(auth.requestFingerprintAuthentication());
        auth.pauseForSleep();
        reader.active = false;
        wait(30);
        compare(reader.starts, 2);
        verify(!auth.accepted);
    }
    function test_sleepConfirmationWaitsWithoutRestartingCleanup() {
        secureFakeLock();
        password.delayAbort = true;
        auth.lidMonitor.running = true;
        auth.submit("fixture");
        verify(!auth.pauseForSleep());
        const cleared = auth.clearGeneration;
        auth.handleSleepEvent("sleep");
        verify(!auth.pauseForSleep());
        password.active = false;
        verify(!auth.pauseForSleep());
        auth.lidMonitor.running = false;
        verify(auth.pauseForSleep());
        compare(auth.clearGeneration, cleared);
        verify(auth.systemSleepPending);
    }

    function test_sleepClearsWithoutSurfacesAndDrainsAbortedContext() {
        secureFakeLock();
        const before = auth.clearGeneration;
        auth.submit("old");
        auth.pauseForSleep();
        verify(auth.clearGeneration > before);
        compare(auth.pendingSecret, "");
        auth.resumeFromSleep();
        password.active = true; // delayed teardown
        auth.submit("too early");
        compare(password.starts, 1);
        const after = auth.clearGeneration;
        password.active = false;
        password.completed(true);
        verify(!auth.accepted);
        compare(auth.clearGeneration, after);
        acceptPassword();
    }
    function test_biometricWinThenSleepRequiresFreshLidAndAttempt() {
        const handoff = secureFakeLock();
        auth.biometricsEnabled = true;
        auth.faceEnabled = true;
        auth.fingerprintEnabled = true;
        auth.handleLidState("open");
        verify(auth.fingerprintChannel.active);
        verify(auth.requestFaceAuthentication());
        auth.submit("draft");
        auth.faceChannel.active = false;
        auth.faceChannel.completed(true);
        compare(handoff.pendingMethod, "Face");
        verify(!password.active);
        verify(!auth.fingerprintChannel.active);
        auth.pauseForSleep();
        auth.handleLidState("open");
        auth.resumeFromSleep();
        verify(!auth.lidStateKnown);
        verify(!auth.fingerprintChannel.active);
        password.completed(true);
        auth.fingerprintChannel.completed(true);
        verify(!auth.accepted);
        verify(!handoff.complete());
        auth.handleLidState("closed");
        verify(!auth.requestFaceAuthentication());
        verify(!auth.fingerprintChannel.active);
        auth.handleLidState("open");
        verify(auth.fingerprintChannel.active);
        verify(!auth.faceChannel.active);
        auth.fingerprintChannel.active = false;
        auth.fingerprintChannel.completed(true);
        compare(handoff.pendingMethod, "Fingerprint");
        verify(handoff.complete());
        compare(handoff.releases, 1);
    }
    function test_followupUsesExistingConversation() {
        requestSecondPrompt();
        auth.submit("123456");
        compare(password.starts, 1);
        compare(password.response, "123456");
        verify(auth.passwordBusy);
        verify(!auth.awaitingResponse);
        password.active = false;
        password.completed(true);
        verify(auth.accepted);
        verify(auth.responseSecret);
    }
    function test_rejectionResetsPromptState() {
        requestSecondPrompt();
        password.active = false;
        password.completed(false);
        verify(auth.rejected);
        verify(!auth.awaitingResponse);
        verify(auth.responseSecret);
        verify(!auth.accepted);
    }
    function test_passiveFingerprintScanDoesNotHoldTheTerminalAwake() {
        auth.biometricsEnabled = true;
        auth.faceEnabled = true;
        auth.fingerprintEnabled = true;
        auth.handleLidState("open");
        verify(auth.fingerprintChannel.active);
        verify(auth.workersActive);
        verify(!auth.idleBlocked);
        verify(auth.requestFaceAuthentication());
        verify(auth.idleBlocked);
        auth.faceChannel.active = false;
        auth.submit("fixture");
        verify(auth.idleBlocked);
    }
    function test_resumeRestoresAuthenticationWithoutAcceptingStaleResults() {
        requestSecondPrompt();
        auth.handleSleepEvent("sleep");
        verify(auth.systemSleepPending);
        verify(!password.active);
        verify(!auth.awaitingResponse);
        password.completed(true);
        verify(!auth.accepted);
        auth.submit("late response");
        compare(password.starts, 1);
        auth.handleSleepEvent("ready");
        verify(auth.systemSleepPending);
        auth.handleSleepEvent("resume");
        verify(!auth.systemSleepPending);
        verify(!auth.awaitingResponse);
        password.completed(true);
        verify(!auth.accepted);
        auth.submit("fresh password");
        compare(password.starts, 2);
        verify(auth.passwordBusy);
        // Duplicate resume notifications must not abort the fresh attempt.
        auth.handleSleepEvent("resume");
        verify(password.active);
        compare(password.starts, 2);
    }
    function test_recoveryRearmsOnlyEligibleFingerprint_data() {
        return [{tag: "open", lid: "open"}, {tag: "closed", lid: "closed"}];
    }
    function test_recoveryRearmsOnlyEligibleFingerprint(data) {
        const flow = createTemporaryObject(flowFactory, this, {controller: auth, reducedMotion: true});
        auth.biometricsEnabled = auth.faceEnabled = auth.fingerprintEnabled = true;
        flow.wake();
        auth.handleLidState("open");
        verify(auth.requestFaceAuthentication());
        auth.submit("fixture");
        password.active = false;
        password.completed(false);
        verify(auth.quarantined);
        verify(!auth.workersActive);
        auth.handleLidState(data.lid);
        auth.fingerprintChannel.completed(true);
        verify(!auth.accepted);
        verify(flow.inject());
        verify(flow.inputReady);
        verify(!auth.quarantined);
        verify(!auth.rejected);
        verify(!auth.faceChannel.active);
        compare(auth.fingerprintChannel.active, data.lid === "open");
        verify(!auth.fingerprintStatus.includes("quarantine"));
        auth.handleLidState("open");
        verify(auth.fingerprintChannel.active);
        compare(auth.fingerprintChannel.starts, 2);
        compare(auth.faceChannel.starts, 1);
    }
    function test_recoveryPreservesReaderFailureLimit() {
        auth.biometricsEnabled = auth.fingerprintEnabled = true;
        auth.fingerprintChannel.failStart = true;
        auth.handleLidState("open");
        for (let n = 0; n < 2; n++) {
            auth.handleLidState("closed");
            auth.handleLidState("open");
        }
        verify(auth.fingerprintStatus.includes("PAM could not start"));
        verify(auth.fingerprintStatus.includes("paused"));
        auth.enterQuarantine();
        auth.leaveQuarantine();
        verify(auth.fingerprintStatus.includes("paused"));
        verify(auth.requestFingerprintAuthentication());
        verify(!auth.fingerprintStatus.includes("paused"));
    }

    function test_sleepEndsQuarantine_data() {
        return [{ tag: "rejected", infrastructure: false },
                { tag: "infrastructure error", infrastructure: true }];
    }
    function test_sleepEndsQuarantine(data) {
        const flow = createTemporaryObject(flowFactory, this, { controller: auth });
        flow.animation.running = false;
        flow.wake();
        flow.sceneTime = 2.8;
        auth.submit("wrong");
        password.prompt("Password:", true, false);
        if (data.infrastructure)
            password.failed("test failure");
        password.active = false;
        password.completed(false);
        verify(auth.quarantined);
        auth.submit("blocked until recovery");
        compare(password.starts, 1);

        auth.handleSleepEvent("sleep");
        auth.submit("paused for sleep");
        compare(password.starts, 1);
        auth.handleSleepEvent("resume");
        // The reset scene offers no ICEbreaker, so it must accept a password.
        verify(flow.inputReady);
        verify(!flow.inject());
        verify(!auth.quarantined);
        verify(!auth.rejected);
        verify(!auth.infrastructureError);
        verify(!auth.accepted);
        auth.submit("correct");
        compare(password.starts, 2);
        password.prompt("Password:", true, false);
        password.active = false;
        password.completed(true);
        verify(auth.accepted);
    }
    function test_rejectionAfterSleepStillQuarantines() {
        const flow = createTemporaryObject(flowFactory, this, { controller: auth });
        flow.animation.running = false;
        flow.wake();
        flow.sceneTime = 2.8;
        for (let attempt = 1; attempt <= 2; attempt++) {
            auth.submit("wrong");
            compare(password.starts, attempt);
            password.prompt("Password:", true, false);
            password.active = false;
            password.completed(false);
            verify(auth.quarantined);
            if (attempt === 1) {
                auth.handleSleepEvent("sleep");
                auth.handleSleepEvent("resume");
            }
        }
        auth.submit("blocked");
        compare(password.starts, 2);
    }
}
