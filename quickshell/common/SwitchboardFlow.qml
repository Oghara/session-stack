import QtQuick
import "SwitchboardModel.js" as Model
import "CrimsonDeck.js" as Art
import "Timeline.js" as Timeline

QtObject {
    id: flow
    property bool accepted: false
    property bool rejected: false
    property bool failed: false
    property bool busy: false
    property bool awaitingResponse: false
    property bool idleBlocked: false
    property int idleTimeout: 18000
    property bool preview: false
    property bool reducedMotion: false
    property bool sleepPending: false
    property real sceneTime: 0
    property real endpoint: 0
    property bool recovering: false
    property string outcome: 'failure'
    property int generation: 1
    // Additional prompts and aborted attempts rotate process identities, but
    // only a completed recovery changes the crew's history and ICE tactics.
    property int repairs: 0
    property int lastBurned: 0
    // Outputs displaying the same conversation share a single fictional route.
    property int visualSeed: Math.floor(Math.random()*60)
    property real ambientTime: 0
    property real lastRepairTime: -1
    property Timer ambientTimer: Timer {
        interval: 250
        running: flow.inputReady && !flow.paused && !flow.reducedMotion && !flow.sleepPending
        repeat: true
        onTriggered: flow.ambientTime += .25
    }
    property bool paused: false
    property bool handoffSent: false
    property bool demoAccepted: false
    readonly property var encounter: Model.plan(visualSeed, generation, repairs, lastBurned)
    readonly property var frame: Model.frame(sceneTime, outcome, recovering, generation, encounter)
    readonly property var visual: Art.decorate(frame, frame.generation, frame.seed, ambientTime, lastRepairTime)
    readonly property bool inputReady: sceneTime === Timeline.credentialReady && !recovering && !accepted && !demoAccepted && !sleepPending
    readonly property string terminalPhase: sceneTime === 0 ? 'dormant' : sceneTime < Timeline.credentialReady ? 'waking' : 'active'
    signal quarantineRequested()
    signal recovered()
    signal completed()
    signal enteredDormancy()

    function interact() {
        if (sceneTime === 0) wake();
        if (idleTimer.running) idleTimer.restart();
    }
    function sleep() {
        if (!inputReady || busy || idleBlocked || awaitingResponse || paused) return false;
        sceneTime = 0;
        endpoint = 0;
        enteredDormancy();
        return true;
    }
    function awaitResponse() {
        if (accepted || sleepPending) return;
        if (sceneTime > Timeline.credentialReady) generation += 1;
        endpoint = Timeline.credentialReady;
        sceneTime = Timeline.credentialReady;
        recovering = false;
        paused = false;
    }
    function wake() {
        if (sceneTime !== 0 || sleepPending) return;
        if (!repairs) visualSeed = Math.floor(Math.random()*60);
        ambientTime = 0;
        lastRepairTime = -1;
        sceneTime = reducedMotion ? Timeline.credentialReady : 0.001;
        endpoint = Timeline.credentialReady;
    }
    function beginAttempt() {
        if (!inputReady || sleepPending) return;
        endpoint = Timeline.authPending;
        paused = false;
    }
    function resolve(success) {
        // Only PAM acceptance or an explicitly non-authenticating preview can win.
        if (sleepPending || (success && !accepted && !preview)) return false;
        outcome = success ? 'success' : 'failure';
        demoAccepted = success && preview;
        recovering = false;
        paused = false;
        if (sceneTime < Timeline.credentialReady || sceneTime > Timeline.sessionReady) sceneTime = Timeline.credentialReady;
        endpoint = Timeline.sessionReady;
        if (!success) quarantineRequested();
        if (reducedMotion) { sceneTime = Timeline.sessionReady; finish(); }
        return true;
    }
    function inject() {
        if (sleepPending || accepted || demoAccepted || recovering || sceneTime !== Timeline.sessionReady || outcome !== 'failure') return false;
        recovering = true;
        endpoint = Timeline.recoveryComplete;
        paused = false;
        if (reducedMotion) { sceneTime = Timeline.recoveryComplete; finish(); }
        return true;
    }
    function advance(seconds) {
        if (paused || sleepPending || sceneTime >= endpoint) return;
        sceneTime = Math.min(endpoint, sceneTime + Math.max(0, seconds));
        if (sceneTime === endpoint) finish();
    }
    function finish() {
        if (recovering && sceneTime >= Timeline.recoveryComplete) {
            lastBurned = generation;
            lastRepairTime = ambientTime;
            repairs += 1;
            recovering = false;
            generation += 1;
            outcome = 'failure';
            sceneTime = Timeline.credentialReady;
            endpoint = Timeline.credentialReady;
            recovered();
        } else if (sceneTime >= Timeline.sessionReady && outcome === 'success' && !handoffSent && (accepted || demoAccepted)) {
            handoffSent = true;
            completed();
        }
    }
    onReducedMotionChanged: {
        if (reducedMotion && sceneTime < endpoint) {
            sceneTime = endpoint;
            finish();
        }
    }
    onAwaitingResponseChanged: { if (awaitingResponse) awaitResponse(); }
    onBusyChanged: { if (busy) beginAttempt(); }
    onAcceptedChanged: { if (accepted) resolve(true); }
    onRejectedChanged: { if (rejected && !accepted) resolve(false); }
    onFailedChanged: { if (failed && !accepted) resolve(false); }
    onSleepPendingChanged: {
        if (!sleepPending || accepted) return;
        // Aborted attempts cannot resume with dead PIDs or an old credential.
        if (sceneTime > Timeline.credentialReady) generation += 1;
        recovering = false;
        outcome = 'failure';
        endpoint = sceneTime === 0 ? 0 : Timeline.credentialReady;
        sceneTime = endpoint;
    }
    property Timer idleTimer: Timer {
        interval: flow.idleTimeout
        running: flow.inputReady && !flow.busy && !flow.idleBlocked && !flow.awaitingResponse && !flow.paused
        onTriggered: flow.sleep()
    }
    property FrameAnimation animation: FrameAnimation {
        running: !flow.paused && !flow.sleepPending && !flow.reducedMotion && flow.sceneTime < flow.endpoint
        onTriggered: flow.advance(Math.min(frameTime, 0.1))
    }
}
