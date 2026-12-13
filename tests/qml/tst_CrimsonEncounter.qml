import QtQuick
import QtTest
import "../../quickshell/common/SwitchboardModel.js" as Model
import "../../quickshell/common/CrimsonDeck.js" as Art

TestCase {
    name: "CrimsonEncounter"

    function scene(t, seed, success=false, recovery=false, generation=1, clock=0) {
        const model = Model.frame(t, success ? "success" : "failure", recovery, generation);
        return Art.decorate(model, generation, seed, clock);
    }

    function test_fictionalRouteDoesNotModifySession() {
        const model = Model.frame(4.2, "failure", false, 1);
        const before = JSON.stringify(model);
        const targets = [];
        for (let seed=0; seed<3; seed++) {
            const frame = Art.decorate(model, 1, seed, 0);
            targets.push(frame.outer);
            compare(frame.hops, 2);
            verify(frame.workers[frame.outer].dead);
            compare(frame.links[frame.outer].bots.live, 0);
            compare(frame.nodes[frame.workers[frame.outer].node].claim, 0);
            verify(!frame.accepted);
            compare(JSON.stringify(model), before);
        }
        compare(targets.sort(), [0,1,2]);
    }

    function test_recoveryAndCounterattack() {
        for (let seed=0; seed<3; seed++) {
            const denied = scene(8.8, seed);
            verify(denied.denied && denied.alarm);
            compare(denied.hops, 0);
            const patch = scene(13.1, seed, false, true);
            const retry = scene(2.8, seed, false, false, 2);
            compare(patch.route, retry.route);
            compare(patch.hops, 3);
            compare(retry.level, 2);
            for (let i=0; i<3; i++)
                compare(patch.workers[i].pid, retry.workers[i].pid);
            const push = scene(6.9, seed, true);
            verify(push.workers[push.outer].replacement);
            verify(push.jammer !== push.outer);
            compare(push.hops, 3);
            compare(push.tasks[2].label, "FLOODING");
            const released = scene(8.8, seed, true);
            verify(released.held && released.links.every(q => q.retired));
        }
    }

    function test_botCountersMatchPips() {
        for (let seed=0; seed<3; seed++) {
            for (const t of [.5,1.8,2.8,3.8,4.2,5.5,6.1,6.9,8.8,10.6,11.8,13.2]) {
                const f = scene(t, seed, false, t>8.8, 1+seed, t*3);
                verify(f.free>=40 && f.free<=100);
                f.links.forEach((link,i) => {
                    let online=0, lost=0;
                    for (let j=0; j<32; j++) {
                        const state = Art.botState(link.bots,i,j);
                        if (state==="online") online++;
                        if (state==="busted") lost++;
                    }
                    compare(online, link.bots.live);
                    compare(lost, link.bots.busted);
                });
            }
        }
    }

    function test_scannerIsVisualOnly() {
        const f = scene(2.8, 0, false, false, 1, 10);
        compare(f.probe, 0);
        verify(!f.fighting && !f.accepted && !f.alarm);
        compare(f.hops, 3);
        compare(scene(2.8, 0, false, false, 1, 12).probe, -1);
        compare(scene(2.8, 0, false, false, 1, 23).probe, 1);
    }
}
