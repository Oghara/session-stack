import QtQuick
import "SwitchboardModel.js" as Model
import "CrimsonDeck.js" as Deck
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
    property string outcome: "failure"
    property int generation: 1

    // generation also goes up for extra prompts and aborted attempts. repairs
    // only counts finished recoveries and makes the next encounter harder.
    property int repairs: 0
    property var burnedGenerations: []
    readonly property int lastBurned: burnedGenerations[0] || 0

    // Shared, so every monitor shows the same route.
    property int visualSeed: Math.floor(Math.random() * 60)
    property real ambientTime: 0
    property real lastRepairTime: -1

    // Say something at the first prompt after a resume, however long the sleep was.
    property bool resumeNotice: false
    property bool paused: false
    property bool handoffSent: false
    property bool demoAccepted: false

    // All outputs show the same wall minute. Qt timers pause during suspend,
    // so even a short sleep requires a fresh deadline on resume.
    property date now: new Date()
    readonly property double displayedMinute: Math.floor(now.getTime() / 60000)

    readonly property var encounter: Model.plan(
        visualSeed, generation, repairs, lastBurned, burnedGenerations)
    readonly property var frame: Model.frame(
        sceneTime, outcome, recovering, generation, encounter)
    readonly property var visual: Deck.decorate(
        frame, frame.generation, frame.seed, ambientTime, lastRepairTime, resumeNotice)

    readonly property bool inputReady: sceneTime === Timeline.credentialReady
        && !recovering
        && !accepted
        && !demoAccepted
        && !sleepPending

    readonly property string terminalPhase: {
        if (sceneTime === 0)
            return "dormant";
        if (sceneTime < Timeline.credentialReady)
            return "waking";
        return "active";
    }

    signal quarantineRequested()
    signal recovered()
    signal completed()
    signal enteredDormancy()

    Component.onCompleted: syncClock(true)
    onTerminalPhaseChanged: syncClock()

    function syncClock(force = false) {
        if (sleepPending || !clockTimer)
            return;
        const ms = Date.now();
        if (!force && Math.floor(ms / 60000) === displayedMinute)
            return;
        now = new Date(ms);
        // Fire just after the boundary to allow for early timer delivery.
        clockTimer.interval = 60000 - (ms % 60000) + 50;
        clockTimer.restart();
    }

    function validReplayTime(spec) {
        if (!Number.isFinite(spec.time) || spec.time < 0)
            return false;
        if ("recovery" in spec && typeof spec.recovery !== "boolean")
            return false;
        if (spec.recovery) {
            return spec.outcome === "failure"
                && spec.time >= Timeline.sessionReady
                && spec.time <= Timeline.recoveryComplete;
        }
        return ["failure", "success"].includes(spec.outcome)
            && spec.time <= Timeline.sessionReady;
    }

    // Both greeter retries and preview replays list burned generations newest first.
    function validEncounter(seed, attempt, repairCount, burned) {
        if (!Number.isInteger(seed) || seed < 0 || seed >= 60)
            return false;
        if (!Number.isSafeInteger(attempt) || attempt < 1)
            return false;
        if (!Number.isInteger(repairCount) || repairCount < 0 || repairCount >= attempt)
            return false;
        if (!Array.isArray(burned) || burned.length > Math.min(repairCount, 3))
            return false;

        let previous = attempt;
        for (const id of burned) {
            if (!Number.isInteger(id) || id <= 0 || id >= previous)
                return false;
            previous = id;
        }
        return true;
    }

    // Validate the entire replay before changing any visible state.
    function seek(spec) {
        if (!preview || !spec || !validReplayTime(spec))
            return false;

        const seed = spec.seed ?? visualSeed;
        const repairCount = spec.repairs ?? repairs;
        const attempt = spec.generation ?? repairCount + 1;
        const clock = spec.ambient ?? 0;
        if (!validEncounter(seed, attempt, repairCount, spec.burned ?? []) || attempt > 10000)
            return false;
        if (!Number.isFinite(clock) || clock < 0 || clock > 86400)
            return false;

        // A preview without explicit history assumes consecutive losses.
        const historySize = Math.min(repairCount, 3);
        const burned = spec.burned ?? Array.from({ length: historySize }, (_, i) => attempt - i - 1);

        paused = true;
        resumeNotice = false;
        visualSeed = seed;
        repairs = repairCount;
        generation = attempt;
        burnedGenerations = burned;
        lastRepairTime = -1;
        ambientTime = clock;
        handoffSent = false;
        demoAccepted = false;
        outcome = spec.outcome;
        recovering = !!spec.recovery;
        sceneTime = spec.time;
        endpoint = spec.time;
        return true;
    }

    function interact() {
        if (sceneTime === 0)
            wake();
        if (idleTimer.running)
            idleTimer.restart();
    }

    function sleep() {
        if (!inputReady || busy || idleBlocked || awaitingResponse || paused)
            return false;
        sceneTime = 0;
        endpoint = 0;
        enteredDormancy();
        return true;
    }

    function awaitResponse() {
        if (accepted || sleepPending)
            return;
        if (sceneTime > Timeline.credentialReady)
            generation += 1;
        endpoint = Timeline.credentialReady;
        sceneTime = Timeline.credentialReady;
        recovering = false;
        paused = false;
    }

    function wake() {
        if (sceneTime !== 0 || sleepPending)
            return;
        if (!repairs)
            visualSeed = Math.floor(Math.random() * 60);
        ambientTime = 0;
        lastRepairTime = -1;
        sceneTime = reducedMotion ? Timeline.credentialReady : 0.001;
        endpoint = Timeline.credentialReady;
    }

    function beginAttempt() {
        if (!inputReady)
            return;
        endpoint = Timeline.authPending;
        paused = false;
    }

    function resolve(success) {
        // A real attempt needs PAM to accept it. The preview doesn't
        // authenticate anything.
        if (sleepPending || (success && !accepted && !preview))
            return false;
        resumeNotice = false;
        outcome = success ? "success" : "failure";
        demoAccepted = success && preview;
        recovering = false;
        paused = false;
        if (sceneTime < Timeline.credentialReady || sceneTime > Timeline.sessionReady)
            sceneTime = Timeline.credentialReady;
        endpoint = Timeline.sessionReady;
        if (!success)
            quarantineRequested();
        if (reducedMotion)
            finishImmediately();
        return true;
    }

    function inject() {
        if (sleepPending || accepted || demoAccepted || recovering)
            return false;
        if (sceneTime !== Timeline.sessionReady || outcome !== "failure")
            return false;
        recovering = true;
        endpoint = Timeline.recoveryComplete;
        paused = false;
        if (reducedMotion)
            finishImmediately();
        return true;
    }

    function advance(seconds) {
        if (paused || sleepPending || sceneTime >= endpoint)
            return;
        sceneTime = Math.min(endpoint, sceneTime + Math.max(0, seconds));
        if (sceneTime === endpoint)
            finish();
    }

    function finishImmediately() {
        sceneTime = endpoint;
        finish();
    }

    function finish() {
        if (recovering && sceneTime >= Timeline.recoveryComplete) {
            burnedGenerations = [generation].concat(burnedGenerations.slice(0, 2));
            lastRepairTime = ambientTime;
            repairs += 1;
            recovering = false;
            generation += 1;
            outcome = "failure";
            sceneTime = Timeline.credentialReady;
            endpoint = Timeline.credentialReady;
            recovered();
            return;
        }

        if (sceneTime < Timeline.sessionReady || outcome !== "success")
            return;
        if (handoffSent || !(accepted || demoAccepted))
            return;
        handoffSent = true;
        completed();
    }

    onReducedMotionChanged: {
        if (reducedMotion && sceneTime < endpoint)
            finishImmediately();
    }

    onAwaitingResponseChanged: {
        if (awaitingResponse)
            awaitResponse();
    }

    onBusyChanged: {
        if (busy)
            beginAttempt();
    }

    onAcceptedChanged: {
        if (accepted)
            resolve(true);
    }

    onRejectedChanged: {
        if (rejected && !accepted)
            resolve(false);
    }

    onFailedChanged: {
        if (failed && !accepted)
            resolve(false);
    }

    onSleepPendingChanged: {
        if (!sleepPending) {
            syncClock(true);
            return;
        }
        clockTimer.stop();
        handoffSent = false;
        demoAccepted = false;
        ambientTime = 0;
        lastRepairTime = -1;
        resumeNotice = true;
        // The aborted attempt is gone. Start over with new PIDs.
        if (sceneTime > Timeline.credentialReady)
            generation += 1;
        recovering = false;
        outcome = "failure";
        endpoint = sceneTime === 0 ? 0 : Timeline.credentialReady;
        sceneTime = endpoint;
    }

    onEndpointChanged: {
        if (presentationDeadline && presentationDeadline.running)
            presentationDeadline.restart();
    }

    property Timer ambientTimer: Timer {
        interval: 250
        running: flow.inputReady && !flow.paused && !flow.reducedMotion && !flow.sleepPending
        repeat: true
        onTriggered: flow.ambientTime += 0.25
    }

    // ambientTime doesn't run with reduced motion, so the repair line needs
    // its own timer to go away.
    property Timer repairNotice: Timer {
        interval: Timeline.repairDebrief * 1000
        running: flow.reducedMotion && flow.lastRepairTime >= 0 && !flow.paused && flow.inputReady
        onTriggered: flow.lastRepairTime = -1
    }

    property Timer resumeDebrief: Timer {
        interval: Timeline.repairDebrief * 1000
        running: flow.resumeNotice && flow.inputReady && !flow.paused
        onTriggered: flow.resumeNotice = false
    }

    property Timer clockTimer: Timer {
        onTriggered: flow.syncClock(true)
    }

    // The animation can stall on an output that isn't mapped. Jump to the end
    // of the current section if that happens, but never skip the wait for a
    // result.
    property Timer presentationDeadline: Timer {
        interval: 12000
        running: !flow.sleepPending && !flow.paused && !flow.reducedMotion
            && flow.sceneTime < flow.endpoint && flow.endpoint !== Timeline.authPending
        onTriggered: flow.advance(Timeline.recoveryComplete)
    }

    property Timer idleTimer: Timer {
        interval: flow.idleTimeout
        running: flow.inputReady && !flow.busy && !flow.idleBlocked
            && !flow.awaitingResponse && !flow.paused
        onTriggered: flow.sleep()
    }

    property FrameAnimation animation: FrameAnimation {
        running: !flow.paused && !flow.sleepPending && !flow.reducedMotion
            && flow.sceneTime < flow.endpoint
        onTriggered: flow.advance(Math.min(frameTime, 0.1))
    }
}
