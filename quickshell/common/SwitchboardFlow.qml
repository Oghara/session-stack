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
    property var burnedGenerations: []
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
    // A reduced-motion quip must expire even when the decorative clock is off.
    property Timer repairNotice: Timer {
        interval: Timeline.repairDebrief * 1000
        running: flow.reducedMotion && flow.lastRepairTime >= 0 && !flow.paused && flow.inputReady
        onTriggered: flow.lastRepairTime = -1
    }
    // A real pause can span the dormant clock. The line appears at the next
    // usable prompt regardless of the cause or duration of sleep.
    property bool resumeNotice: false
    property Timer resumeDebrief: Timer {
        interval: Timeline.repairDebrief * 1000
        running: flow.resumeNotice && flow.inputReady && !flow.paused
        onTriggered: flow.resumeNotice = false
    }
    property bool paused: false
    property bool handoffSent: false
    property bool demoAccepted: false
    readonly property var encounter: Model.plan(visualSeed, generation, repairs, lastBurned, burnedGenerations)
    readonly property var frame: Model.frame(sceneTime, outcome, recovering, generation, encounter)
    readonly property var visual: Art.decorate(frame, frame.generation, frame.seed, ambientTime, lastRepairTime, resumeNotice)
    readonly property bool inputReady: sceneTime === Timeline.credentialReady && !recovering && !accepted && !demoAccepted && !sleepPending
    readonly property string terminalPhase: sceneTime === 0 ? 'dormant' : sceneTime < Timeline.credentialReady ? 'waking' : 'active'
    signal quarantineRequested()
    signal recovered()
    signal completed()
    signal enteredDormancy()

    // Preview descriptors contain presentation state only. Seeking cannot
    // submit, inject, complete or start an authentication conversation.
    function seek(spec) {
        if (!preview || !spec || !Number.isFinite(spec.time) || spec.time < 0
                || spec.time > Timeline.recoveryComplete
                || !["failure","success"].includes(spec.outcome)
                || ("recovery" in spec && typeof spec.recovery !== "boolean")
                || (spec.recovery ? spec.outcome !== "failure" || spec.time < Timeline.sessionReady
                                  : spec.time > Timeline.sessionReady)) return false;
        const seed = spec.seed ?? visualSeed;
        const count = spec.repairs ?? repairs;
        const attempt = spec.generation ?? count+1;
        const clock = spec.ambient ?? 0;
        const burned = spec.burned ?? Array.from({length:Math.min(count,3)}, (_,i)=>attempt-i-1);
        if (!Number.isInteger(seed) || seed < 0 || seed >= 60
                || !Number.isInteger(count) || count < 0 || count >= attempt
                || !Number.isInteger(attempt) || attempt > 10000
                || !Number.isFinite(clock) || clock < 0 || clock > 86400
                || !Array.isArray(burned) || burned.length > Math.min(3,count)
                || !burned.every((v,i)=>Number.isInteger(v) && v>0 && v<(i ? burned[i-1] : attempt)))
            return false;
        paused = true;
        resumeNotice = false;
        visualSeed = seed;
        repairs = count;
        generation = attempt;
        burnedGenerations = burned;
        lastBurned = burned[0] || 0;
        lastRepairTime = -1;
        ambientTime = clock;
        handoffSent = false;
        demoAccepted = false;
        outcome = spec.outcome;
        recovering = !!spec.recovery;
        sceneTime = endpoint = spec.time;
        return true;
    }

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
        resumeNotice = false;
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
            burnedGenerations = [generation].concat(burnedGenerations.slice(0,2));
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
        if (!sleepPending) return;
        handoffSent = false;
        demoAccepted = false;
        ambientTime = 0;
        lastRepairTime = -1;
        resumeNotice = true;
        // Aborted attempts cannot resume with dead PIDs or an old credential.
        if (sceneTime > Timeline.credentialReady) generation += 1;
        recovering = false;
        outcome = 'failure';
        endpoint = sceneTime === 0 ? 0 : Timeline.credentialReady;
        sceneTime = endpoint;
    }
    // The animation driver can stall on an unmapped output. Never synthesize
    // a verdict or cross the pending-result hold. Only finish an existing leg.
    property Timer presentationDeadline: Timer {
        interval: 12000
        running: !flow.sleepPending && !flow.paused && !flow.reducedMotion
            && flow.sceneTime < flow.endpoint && flow.endpoint !== Timeline.authPending
        onTriggered: flow.advance(Timeline.recoveryComplete)
    }
    onEndpointChanged: if (presentationDeadline && presentationDeadline.running) presentationDeadline.restart()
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
