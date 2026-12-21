import QtQuick
import QtTest
import "../../quickshell/common/Timeline.js" as T
import "../../quickshell/common/SwitchboardModel.js" as Model
import "../../quickshell/common/CrimsonDeck.js" as Deck

TestCase {
    name: "CrimsonEncounter"

    function scene(t, seed, success = false, recovery = false, generation = 1, clock = 0) {
        const model = Model.frame(t, success ? "success" : "failure", recovery, generation);
        return Deck.decorate(model, generation, seed, clock);
    }

    function test_fictionalRouteDoesNotModifySession() {
        const model = Model.frame(4.2, "failure", false, 1);
        const before = JSON.stringify(model);
        const targets = [];
        for (let seed = 0; seed < 3; seed++) {
            const frame = Deck.decorate(model, 1, seed, 0);
            targets.push(frame.outer);
            compare(frame.hops, 2);
            verify(frame.daemons[frame.outer].dead);
            compare(frame.links[frame.outer].bots.live, 0);
            compare(frame.nodes[frame.daemons[frame.outer].node].claim, 0);
            verify(!frame.accepted);
            compare(JSON.stringify(model), before);
        }
        compare(targets.sort(), [0, 1, 2]);
    }

    function test_recoveryAndCounterattack() {
        for (let seed = 0; seed < 3; seed++) {
            const denied = scene(8.8, seed);
            verify(denied.denied && denied.alarm);
            compare(denied.hops, 0);
            const patch = scene(13.1, seed, false, true);
            const retry = scene(2.8, seed, false, false, 2);
            compare(patch.route.hops, retry.route.hops);
            compare(patch.hops, 3);
            compare(retry.tier, 2);
            for (let i = 0; i < 3; i++)
                compare(patch.daemons[i].pid, retry.daemons[i].pid);
            const push = scene(6.9, seed, true);
            verify(push.daemons[push.outer].replacement);
            verify(push.jammer !== push.outer);
            compare(push.hops, 3);
            compare(push.tasks[2].label, "FLOODING");
            const released = scene(8.8, seed, true);
            verify(released.sessionOpen && released.links.every(q => q.retired));
        }
    }

    function test_botCountersMatchPips() {
        for (let seed = 0; seed < 3; seed++) {
            for (const t of [.5, 1.8, 2.8, 3.8, 4.2, 5.5, 6.1, 6.9, 8.8, 10.6, 11.8, 13.2]) {
                const f = scene(t, seed, false, t > 8.8, 1 + seed, t * 3);
                verify(f.free >= 40 && f.free <= 100);
                f.links.forEach((link, i) => {
                    let online = 0, lost = 0;
                    for (let j = 0; j < 32; j++) {
                        const state = Deck.botState(link.bots, i, j);
                        if (state === "online")
                            online++;
                        if (state === "busted")
                            lost++;
                    }
                    compare(online, link.bots.live);
                    compare(lost, link.bots.busted);
                });
            }
        }
    }

    function test_sharedRoute() {
        for (const t of [2.8, 3.8, 4.2, 5.9, 6.6, 8.8]) {
            const route = scene(t, 0).route;
            for (const seed of [1, 2])
                compare(scene(t, seed).route, route);
            compare(route.count, route.hops.filter(h => h.live).length);
            compare(route.ms, route.hops.reduce((total, h) => total + h.ms, 0));
            for (let i = 0; i < 3; i++)
                compare(route.hops[i].live, i < route.count);
            if (route.traced) {
                verify(route.hops[route.count - 1].targeted);
                verify(route.progress >= 0 && route.progress <= 1);
            }
        }
        // ICEbreaker rebuilds the shared route before all daemons return.
        const patch = scene(10.68, 0, false, true);
        compare(patch.hops, 3);
        verify(patch.daemons.some(w => w.dead));
        compare(scene(4.5, 1).route.target, 1);
        compare(scene(6, 1).route.target, 0);
        compare(scene(7, 1).route.uplink, 0);
        compare(scene(8.8, 1).route.patch, 0);
        compare(scene(9.9, 1, false, true).route.patch, 1);
        compare(scene(9.9, 1, false, true).route.uplink, 0);
        compare(scene(12, 1, false, true).route.uplink, 1);
        compare(scene(13, 1, false, true).route.patch, 0);
        compare(scene(6.7, 1, true).route.hops[2].id, "P04");
        verify(scene(8.8, 1, true).route.hops.every(h => h.status === "RELEASED"));
    }

    function test_ambientIncidentsAreVisualOnly() {
        const events =["sweep", "lag", "swarm", "glitch"];
        for (let seed = 0; seed < 4; seed++) {
            const f = scene(2.8, seed, false, false, 1, 3);
            compare(f.incident, events[seed]);
            verify(!f.fighting && !f.accepted && !f.alarm);
            compare(f.hops, 3);
            for (const clock of [0, 4.75])
                compare(scene(2.8, seed, false, false, 1, clock).incident, "");
            compare(scene(4, seed, false, false, 1, 3).incident, "");
            if (f.incident === "lag")
                verify(f.route.ms > 130);
            if (f.incident === "sweep")
                compare(f.probe, 1);
            if (f.incident === "swarm") {
                const bots = f.links[2].bots;
                verify(bots.live < 30 && bots.busted === 0);
                compare(Array.from({length: 32},
                    (_, i) => Deck.botState(bots, 2, i)).filter(x => x === "online").length, bots.live);
            }
        }
    }

    function test_victoryOnlyAfterSuccess() {
        const endings =[];
        for (let seed = 0; seed < 20; seed++) {
            const win = scene(7.7, seed, true);
            verify(win.encore);
            endings.push(win.finale);
            verify(!scene(7.7, seed).encore);
            verify(!scene(6.9, seed, true).encore);
        }
        for (const name of ["laugh", "header", "bite", "crew", "farewell"])
            verify(endings.includes(name));
        compare(endings.filter(e => e === "farewell").length, 1);
    }

    function test_outcomesShareEveryCueBeforeReveal() {
        for (let generation = 1; generation <= 4; ++generation) {
            // Use the production path. Re-seeding in decorate() projects a
            // fresh frame and can hide a difference in the original model.
            for (const seed of [0, 2, 11, 22, 25]) {
                const plan = Model.plan(seed, generation, generation - 1, generation - 1);
                for (const t of [0, T.credentialReady, T.traceStarted, 3.75, T.firstProxyLost,
                                 T.authPending, T.authResult - .001]) {
                    const sample = outcome => Deck.decorate(
                        Model.frame(t, outcome, false, generation, plan), generation, seed, 4);
                    const failed = sample("failure");
                    const accepted = sample("success");
                    compare(accepted, failed);
                    compare(Deck.eventText(accepted), Deck.eventText(failed));
                    compare(Deck.channelState(accepted, 0, false, true, false),
                            Deck.channelState(failed, 0, false, true, false));
                }
            }
        }
        const success = scene(T.authResult, 0, true);
        const failure = scene(T.authResult, 0);
        compare(success.event.type, "jam");
        compare(failure.event.type, "rejected");
        compare(success.sec, failure.sec);
    }

    function test_escalationAndDirectSeeking() {
        for (let seed = 0; seed < 60; ++seed) {
            const first = scene(3.9, seed);
            const second = scene(3.9, seed, false, false, 2);
            compare(first.tactic, "trace");
            compare(second.tactic, "ambush");
            compare(second.target, first.jammer);
            const third = scene(3.9, seed, false, false, 3);
            compare(third.tactic, "containment");
            compare(third.daemons.filter(w => w.attacked).length, 2);
            const elite = scene(4.5, seed, false, false, 4);
            compare(elite.tactic, "elite");
            compare(elite.daemons.filter(w => w.attacked).length, 3);
            compare(elite, scene(4.5, seed, false, false, 4));
            for (const f of [first, second, third, elite]) {
                compare(f.damageOrder.slice().sort(), [0, 1, 2]);
                verify(f.outer !== f.jammer);
                verify(f.target < 0 || f.daemons[f.target].running);
                verify(f.assist < 0 || f.daemons[f.assist].running);
                verify(f.assist < 0 || f.assist !== f.target);
            }
        }
    }

    function test_recoveryHistoryAndConditionalFinales() {
        const retry = scene(T.credentialReady, 0, false, false, 2);
        compare(retry.history.map(h => h.id), ["P01", "P02", "P03"]);
        compare(retry.route.hops.map(h => h.id), ["P04", "P05", "P06"]);
        compare(retry.repairs, 1);
        const variants = [[0, 1, "clean"], [0, 2, "rescue"], [0, 3, "shatter"],
                          [3, 1, "swarm"], [4, 1, "spoof"], [5, 1, "hijack"]];
        for (const [seed, generation, ending] of variants) {
            const win = scene(T.relayBreached, seed, true, false, generation);
            compare(win.payoff, ending);
            verify(win.encore);
            compare(scene(T.relayBreached, seed, false, false, generation).payoff, "");
        }
        // Classic endings still play even when the new payoffs take priority.
        for (const [seed, name] of [[8, "laugh"], [13, "bite"], [15, "header"], [17, "crew"],
            [19, "farewell"]]) {
            const classic = scene(T.relayBreached, seed, true);
            compare(classic.payoff, "");
            compare(classic.finale, name);
        }
    }

    function test_coverIsRememberedAndEliteSightOnlyTracksLiveContacts() {
        for (let seed = 0; seed < 60; ++seed) {
            const cover = scene(3.75, seed);
            compare(cover.cover, cover.assist);
            compare(cover.cover, cover.jammer);
            verify(cover.cover !== cover.target);
            verify(Deck.eventText(cover).includes(Deck.daemonNames[cover.cover]));
            const loss = scene(T.firstProxyLost, seed);
            compare(loss.cover, -1);
            verify(Deck.channelState(loss, 0, false, false, false).note.includes("decoy"));
            const ambush = scene(3.75, seed, false, false, 2);
            compare(ambush.target, cover.cover);
            compare(ambush.cover, cover.cover);
            compare(ambush.signature, cover.signature);
            compare(ambush.threats, [cover.cover]);
            const split = scene(3.75, seed, false, false, 3);
            compare(split.threats.length, 2);
            const elite = scene(3.75, seed, false, false, 4);
            verify(elite.sight !== elite.target);
            for (const t of [3.2, 3.75, 4.05, 4.49, 5.79, 5.8, 6.54, 6.55]) {
                const f = scene(t, seed, false, false, 4);
                verify(f.threats.every(i => f.daemons[i].running));
                verify(f.sight < 0 ? !f.threats.length : f.threats.includes(f.sight));
            }
        }
    }

    function test_rolesFollowTheCoverThroughRelease() {
        // Seed 2 loses Ghost. Wraith covers the scanner and the returning
        // Ghost takes the open prompt, even on the last captured frame.
        for (const t of [5.2, 6.16, 6.45, 7.36, 8.8]) {
            const f = scene(t, 2, true);
            compare(f.tasks.map(task => task.target), ["TRACE SCANNER", "LOGIN PROMPT", "ICE RELAY"]);
        }
        compare(scene(5.2, 2, true).tasks[0].label, "JAMMING");
        compare(scene(7.36, 2, true).tasks[1].label, "OPENING");
        compare(scene(8.8, 2, true).tasks.map(task => task.label), ["CLEAR", "UNLOCKED", "DOWN"]);
        compare(scene(5.2, 1, true).tasks[0].target, "LOGIN PROMPT");
        for (let i = 0; i < 3; ++i) {
            const start = T.launch[i];
            const loading = scene(start + .1, 0);
            compare(loading.tasks[i].label, "LOADING");
            verify(loading.daemons[i].loading && !loading.daemons[i].running);
            compare(loading.links[i].connected, 0);
            verify(scene(start + T.bootDuration, 0).daemons[i].running);
        }
    }

    function test_burnLedgerFollowsActualAttempts() {
        // Only generations 1, 3 and 6 were lost. Prompts and sleep advanced
        // the others. Scrubbing back over a loss must preserve the plan.
        const plan = Model.plan(2, 8, 3, 6, [6, 3, 1]);
        const ids = (time, result = "failure", repair = false) =>
            Model.frame(time, result, repair, 8, plan).history.map(h => h.id);
        const previous = ["P16", "P17", "P18", "P07", "P08", "P09", "P01", "P02", "P03"];
        compare(ids(T.credentialReady), previous);
        compare(ids(T.firstProxyLost), ["P24"].concat(previous.slice(0, 8)));
        compare(ids(T.secondProxyLost), ["P23", "P24"].concat(previous.slice(0, 7)));
        compare(ids(T.sessionReady, "success"), ids(T.firstProxyLost));
        const lost = ["P22", "P23", "P24"].concat(previous.slice(0, 6));
        compare(ids(T.lastProxyLost), lost);
        compare(ids(T.recoveryComplete, "failure", true), lost);
        compare(ids(T.credentialReady), previous);
        const retry = Model.plan(2, 9, 4, 8, [8, 6, 3]);
        compare(Model.frame(T.credentialReady, "failure", false, 9, retry).history.map(h => h.id), lost);
    }

    function test_rareIncidentsAreSeekableAndLocal() {
        const inspect = (seed, clock, generation = 1) =>
            scene(T.credentialReady, seed, false, false, generation, clock);
        const copy = inspect(22, 3);
        const fix = inspect(22, 4.25);
        compare(copy.incident, "counterfeit");
        verify(copy.tasks[1].danger && !fix.tasks[1].danger);
        compare(fix.assist, 0);
        compare(inspect(22, 3), copy);
        const echo = inspect(2, 3, 2);
        compare(echo.incident, "echo");
        verify(echo.tasks[1].target.includes("P03"));
        verify(Deck.eventText(echo).includes("FROST"));
        verify(inspect(6, 3).incident !== "echo");
        for (const clock of [3, 3.5, 3.75, 4.25]) {
            const f = inspect(25, clock);
            compare(f.incident, "courier");
            const bots = f.links[2].bots;
            compare(Deck.botState(bots, 2, 8), clock < 3.75 ? "standby" : "online");
            const online = Array.from({length: 32}, (_, i) => Deck.botState(bots, 2, i) === "online");
            compare(online.filter(Boolean).length, bots.live);
        }
        for (const seed of [22, 25, 2]) {
            compare(inspect(seed, 0).incident, "");
            compare(scene(T.traceStarted, seed, false, false, 1, 3).incident, "");
        }
    }

    function test_lossEventsAndMatchingRecovery() {
        for (let generation = 1; generation <= 5; ++generation) {
            for (let seed = 0; seed < 6; ++seed) {
                for (const t of [T.firstProxyLost, T.secondProxyLost, T.lastProxyLost]) {
                    const f = scene(t, seed, false, false, generation);
                    compare(f.event.type, "lost");
                    verify(f.daemons[f.event.daemonIndex].dead);
                    compare(f.daemons.filter(w => !w.dead).length, f.hops);
                    compare(f.links[f.event.daemonIndex].since, 0);
                }
                const reloaded = scene(T.recoveryComplete, seed, false, true, generation);
                const ready = scene(T.credentialReady, seed, false, false, generation + 1);
                fuzzyCompare(reloaded.sec, ready.sec, .001);
                compare(reloaded.route.hops, ready.route.hops);
                compare(reloaded.daemons.map(w => w.pid), ready.daemons.map(w => w.pid));
                verify(!reloaded.accepted && !ready.accepted);
            }
        }
    }

    function test_repairLineThenAmbientScans() {
        const ready = Model.frame(T.credentialReady, "failure", false, 2);
        const restored = Deck.decorate(ready, 2, 0, 3.5, 3.5);
        compare(restored.incident, "");
        verify(Deck.eventText(restored).startsWith("Wraith /"));
        const active = Deck.decorate(ready, 2, 0, 6.5, 3.5);
        compare(active.incident, "sweep");
        verify(Deck.eventText(active).includes("scan"));
    }

    function test_channelTracksStoryEvents() {
        for (const t of [3.2, 4.05, 5.2, 5.8, 6.15, 6.55, 7.3, 7.35, 8.8]) {
            for (const success of [false, true]) {
                const f = scene(t, 3, success);
                const cue = Deck.channelState(f, 0, false, false, false);
                verify(cue.text.length > 0 && !cue.text.includes("undefined"));
                verify(cue.note.length > 0 && !cue.note.includes("undefined"));
                verify(!Deck.eventText(f).includes("undefined"));
                if (f.event.type === "restore") {
                    verify(cue.note.includes("Reloading"));
                    compare(f.tasks[f.event.daemonIndex].label, "RELOADING");
                }
                if (f.event.type === "lost") {
                    verify(f.daemons[f.event.daemonIndex].dead);
                    verify(f.route.sealed
                        || Deck.eventText(f).includes(Deck.daemonNames[f.event.daemonIndex]));
                }
            }
        }
    }
}
