import QtQuick
import QtTest
import "../../quickshell/common" as Lock
import "../../quickshell/common/SwitchboardModel.js" as Model

TestCase {
    name: "SwitchboardFlow"
    Component {
        id: factory
        Lock.SwitchboardFlow { }
    }
    SignalSpy {
        id: completion
        signalName: "completed"
    }
    SignalSpy {
        id: recovery
        signalName: "recovered"
    }
    property var flow
    function init() {
        flow = createTemporaryObject(factory, this);
        completion.target = flow;
        recovery.target = flow;
        completion.clear();
        recovery.clear();
    }
    function test_seekIsPreviewOnlyAndRepeatable() {
        const sample = {time: 3.58, seed: 25, repairs: 2, generation: 5, burned: [4, 2], outcome: "failure"};
        verify(!flow.seek(sample));
        compare(flow.sceneTime, 0);
        flow.preview = true;
        verify(flow.seek(sample));
        compare(flow.frame.history.map(h => h.id), ["P10", "P11", "P12", "P04", "P05", "P06"]);
        const before = JSON.stringify(flow.visual);
        verify(flow.seek({time: 8.8, outcome: "success", seed: 15, repairs: 0}));
        flow.advance(20);
        compare(completion.count, 0);
        verify(flow.seek(sample));
        compare(JSON.stringify(flow.visual), before);
        for (const bad of [{seed: 60}, {ambient: -1}, {time: 13.2}, {recovery: "false"}, {burned: [4, 5]}])
            verify(!flow.seek(Object.assign({}, sample, bad)));
        compare(JSON.stringify(flow.visual), before);
    }
    function test_encounterHistoryAllowsSkippedGenerations() {
        verify(flow.validEncounter(59, 8, 3, [6, 3, 1]));
        verify(!flow.validEncounter(59, 8, 3, [8]));
        verify(!flow.validEncounter(59, 8, 3, [6, 6]));
        verify(!flow.validEncounter(59, 8, 3, [6, 0]));
        verify(!flow.validEncounter(59, 8, 1, [6, 3]));
        verify(!flow.validEncounter(59, 8, 4, [6, 3, 2, 1]));
        verify(!flow.validEncounter(59, 8, 8, []));
    }

    function test_previewDefaultsOnlyMissingHistory() {
        flow.preview = true;
        const sample = {time: 2.8, outcome: "failure", generation: 8, repairs: 4};
        verify(flow.seek(sample));
        compare(flow.burnedGenerations, [7, 6, 5]);
        compare(flow.lastBurned, 7);
        sample.burned = [];
        verify(flow.seek(sample));
        compare(flow.burnedGenerations, []);
        compare(flow.lastBurned, 0);
    }

    function test_resumeNoticeDoesNotBlockInput() {
        flow.reducedMotion = true;
        flow.resumeDebrief.interval = 50;
        flow.sleepPending = true;
        flow.sleepPending = false;
        compare(flow.sceneTime, 0);
        verify(!flow.resumeDebrief.running);
        flow.wake();
        verify(flow.inputReady && flow.visual.resumed);
        tryCompare(flow, "resumeNotice", false);
        verify(flow.inputReady && !flow.visual.resumed);
        compare(completion.count, 0);
    }
    function test_deadlineNeverResolvesPending() {
        flow.presentationDeadline.interval = 25;
        flow.wake();
        tryCompare(flow, "sceneTime", 2.8);
        flow.busy = true;
        verify(!flow.presentationDeadline.running);
        flow.advance(60);
        compare(flow.sceneTime, 4.9);
        flow.accepted = true;
        tryCompare(completion, "count", 1);
    }
    function test_onlyAuthenticationCompletes() {
        flow.wake();
        flow.advance(3);
        verify(flow.inputReady);
        verify(!flow.resolve(true));
        flow.outcome = "success";
        flow.sceneTime = 8.8;
        flow.finish();
        compare(completion.count, 0);
        flow.sceneTime = 2.8;
        flow.busy = true;
        flow.advance(30);
        compare(flow.sceneTime, 4.9);
        compare(completion.count, 0);
        flow.accepted = true;
        flow.advance(30);
        compare(completion.count, 1);
        flow.finish();
        compare(completion.count, 1);
        verify(!flow.inputReady);
    }
    function test_recoveryKeepsFreshProcessesAndStaysLocked() {
        flow.wake();
        flow.advance(3);
        flow.rejected = true;
        flow.advance(30);
        const dead = Model.frame(flow.sceneTime, flow.outcome, false, flow.generation);
        verify(dead.daemons.every(w => w.dead));
        verify(flow.inject());
        flow.advance(4.39);
        const replacement = Model.frame(flow.sceneTime, flow.outcome, true, flow.generation);
        verify(replacement.daemons.every((w, i) => w.replacement && w.pid !== dead.daemons[i].pid));
        flow.advance(1);
        compare(flow.generation, 2);
        compare(recovery.count, 1);
        compare(completion.count, 0);
        verify(flow.inputReady);
        const ready = Model.frame(flow.sceneTime, flow.outcome, false, flow.generation);
        verify(ready.daemons.every((w, i) => w.pid === replacement.daemons[i].pid));
        verify(!ready.sessionOpen);
    }
    function test_sleepAbortsTheAttemptWithoutUnlocking() {
        flow.wake();
        flow.advance(3);
        flow.busy = true;
        flow.advance(3);
        flow.sleepPending = true;
        verify(!flow.inputReady);
        compare(flow.sceneTime, 2.8);
        verify(!flow.resolve(true));
        flow.advance(30);
        compare(completion.count, 0);
        flow.busy = false;
        flow.sleepPending = false;
        verify(flow.inputReady);
        compare(flow.generation, 2);
    }
    function test_reducedMotionStillRequiresAuthentication() {
        flow.reducedMotion = true;
        flow.wake();
        compare(flow.sceneTime, 2.8);
        flow.rejected = true;
        compare(flow.sceneTime, 8.8);
        verify(flow.inject());
        compare(flow.sceneTime, 2.8);
        compare(recovery.count, 1);
        compare(completion.count, 0);
        flow.accepted = true;
        compare(completion.count, 1);
    }
    function test_crtShutdownOrder() {
        const line = Model.breakerDeparture({t: 12.96, recovering: true});
        const pinch = Model.breakerDeparture({t: 13.05, recovering: true});
        const dot = Model.breakerDeparture({t: 13.15, recovering: true});
        compare(line.collapse, 1);
        compare(line.erase, 0);
        verify(pinch.erase > 0 && pinch.erase < 1);
        compare(dot.erase, 1);
        verify(dot.afterglow > 0 && dot.afterglow < 1);
    }

    function test_abortAndExtraPromptDoNotEscalate() {
        flow.wake();
        flow.advance(3);
        flow.beginAttempt();
        flow.advance(3);
        flow.awaitResponse();
        compare(flow.generation, 2);
        compare(flow.visual.repairs, 0);
        compare(flow.visual.tier, 1);
        compare(flow.visual.history.length, 0);
        flow.resolve(false);
        flow.advance(10);
        verify(flow.inject());
        flow.advance(10);
        compare(flow.visual.repairs, 1);
        compare(flow.visual.repairAge, 0);
        compare(flow.visual.tier, 2);
        compare(flow.visual.history.map(h => h.id), ["P04", "P05", "P06"]);
        const seed = flow.visualSeed;
        verify(flow.sleep());
        flow.wake();
        flow.advance(3);
        compare(flow.visualSeed, seed);
        compare(flow.visual.repairAge, -1);
        flow.beginAttempt();
        flow.advance(3);
        flow.sleepPending = true;
        compare(flow.visual.tier, 2);
        compare(flow.visual.history.map(h => h.id), ["P04", "P05", "P06"]);
        compare(completion.count, 0);
    }

    function test_sharedPlaybackKeepsOriginalDurations() {
        flow.wake();
        flow.visualSeed = 0;
        compare(flow.endpoint, 2.8);
        flow.advance(3);
        flow.beginAttempt();
        flow.advance(10);
        compare(flow.sceneTime, 4.9);
        const waiting = flow.visual;
        flow.accepted = true;
        compare(flow.visual, waiting);
        compare(flow.endpoint, 8.8);
        flow.advance(.31);
        compare(flow.visual.event.type, "jam");
        compare(flow.visual.target, -1);
        flow.advance(3.5);
        compare(completion.count, 0);
        flow.advance(1);
        compare(flow.visual.sessionOpen, true);
        compare(completion.count, 1);
    }
}
