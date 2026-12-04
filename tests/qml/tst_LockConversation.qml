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
            property string response: ""
            signal prompt(string text, bool required, bool visible)
            signal completed(bool success)
            signal failed(string reason)
            function start() { starts++; active = true; return true; }
            function respond(text) { response = text; }
            function abort() { active = false; }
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
            localAuthCheck: true
            faceEnabled: false
            fingerprintEnabled: false
            initialStatusText: "Ready"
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
            onRecovered: controller.leaveQuarantine(false)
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
    function test_sleepInvalidatesPendingResponse() {
        requestSecondPrompt();
        auth.pauseForSleep();
        verify(!password.active);
        verify(!auth.awaitingResponse);
        password.completed(true);
        verify(!auth.accepted);
        auth.submit("late response");
        compare(password.starts, 1);
    }
    function test_resumeRestoresAuthenticationWithoutAcceptingStaleResults() {
        requestSecondPrompt();
        auth.handleSleepEvent("sleep");
        verify(auth.systemSleepPending);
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
