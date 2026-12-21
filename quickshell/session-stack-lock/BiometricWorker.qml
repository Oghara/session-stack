import QtQuick

// One PAM context per worker. Invalidate the attempt before aborting it,
// and never reuse a context while it is still draining callbacks.
QtObject {
    id: worker

    required property var channel
    required property string label
    required property string startingMessage
    required property bool enabled
    required property string blockedReason
    required property int retryInterval

    property bool automatic: false
    property bool requested: false
    property bool inFlight: false
    property int failures: 0
    property bool draining: false
    property string message: ""

    readonly property bool allowed: enabled && blockedReason === ""
    readonly property bool paused: failures >= 3
    readonly property bool working: allowed && (inFlight || draining || retry.running)
    readonly property string status: {
        if (!enabled)
            return label + " disabled";
        if (blockedReason)
            return blockedReason;
        if (message)
            return message;
        return paused ? label + " paused. Select to retry." : label + " ready. Select to scan.";
    }

    signal matched()

    function stop() {
        retry.stop();
        inFlight = false;
        requested = false;
        draining = false;
        message = "";
        if (channel.active)
            channel.abort();
    }

    function request() {
        if (!allowed)
            return false;
        if (draining)
            return true;

        failures = 0;
        requested = true;
        retry.stop();

        if (inFlight || channel.active) {
            inFlight = false;
            draining = true;
            message = "Restarting " + label.toLowerCase() + " scan…";
            if (channel.active)
                channel.abort();
            Qt.callLater(resumeWhenIdle);
        } else {
            start();
        }
        return true;
    }

    // Give the old context a chance to deliver its last callbacks before reuse.
    function resumeWhenIdle() {
        if (!draining || channel.active)
            return;
        draining = false;
        start();
    }

    function start() {
        if (!allowed || paused || inFlight || (!automatic && !requested))
            return;
        if (draining)
            return;
        if (channel.active) {
            message = "Waiting for the previous scan to stop…";
            draining = true;
            return;
        }

        retry.stop();
        message = startingMessage;
        inFlight = true;
        if (!channel.start() && inFlight)
            fail(label + " PAM could not start");
    }

    function fail(reason) {
        inFlight = false;
        draining = false;
        failures += 1;
        message = reason + (paused ? ". Scanning paused. Select to retry." : ". Retrying…");
        if (!paused && allowed)
            retry.restart();
    }

    property Timer retry: Timer {
        interval: worker.retryInterval
        onTriggered: worker.start()
    }

    property Connections events: Connections {
        target: worker.channel

        function onActiveChanged() {
            if (worker.draining && !worker.channel.active)
                Qt.callLater(worker.resumeWhenIdle);
        }

        function onPrompt(text, responseRequired) {
            if (!worker.inFlight || !worker.allowed) {
                worker.channel.abort();
            } else if (responseRequired) {
                worker.fail("Unexpected " + worker.label + " PAM prompt");
                worker.channel.abort();
            } else if (text) {
                worker.message = text;
            }
        }

        function onFailed(reason) {
            if (!worker.inFlight)
                return;
            worker.fail(worker.label + " PAM error: " + reason);
            if (worker.channel.active)
                worker.channel.abort();
        }

        function onCompleted(success) {
            if (!worker.inFlight || !worker.allowed)
                return;
            if (success) {
                worker.inFlight = false;
                worker.matched();
            } else {
                worker.fail(worker.label + " not matched");
            }
        }
    }
}
