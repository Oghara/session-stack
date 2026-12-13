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
            compare(patch.route.hops, retry.route.hops);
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

    function test_sharedRoute() {
        for (const t of [2.8,3.8,4.2,5.9,6.6,8.8]) {
            const route = scene(t,0).route;
            for (const seed of [1,2])
                compare(scene(t,seed).route, route);
            compare(route.count, route.hops.filter(h=>h.live).length);
            compare(route.ms, route.hops.reduce((total,h)=>total+h.ms,0));
            for (let i=0; i<3; i++)
                compare(route.hops[i].live, i<route.count);
            if (route.traced) {
                verify(route.hops[route.count-1].targeted);
                verify(route.progress>=0 && route.progress<=1);
            }
        }
        // ICEbreaker rebuilds the shared route before all daemons return.
        const patch = scene(10.68,0,false,true);
        compare(patch.hops, 3);
        verify(patch.workers.some(w=>w.dead));
        compare(scene(4.5,1).route.target,1);
        compare(scene(6,1).route.target,0);
        compare(scene(7,1).route.uplink,0);
        compare(scene(8.8,1).route.patch,0);
        compare(scene(9.9,1,false,true).route.patch,1);
        compare(scene(9.9,1,false,true).route.uplink,0);
        compare(scene(12,1,false,true).route.uplink,1);
        compare(scene(13,1,false,true).route.patch,0);
        compare(scene(6.7,1,true).route.hops[2].id,"P04");
        verify(scene(8.8,1,true).route.hops.every(h=>h.status==="RELEASED"));
    }

    function test_ambientIncidentsAreVisualOnly() {
        const events=["sweep","lag","swarm","glitch"];
        for (let seed=0; seed<4; seed++) {
            const f=scene(2.8,seed,false,false,1,3);
            compare(f.incident,events[seed]);
            verify(!f.fighting && !f.accepted && !f.alarm);
            compare(f.hops,3);
            for (const clock of [0,4.75])
                compare(scene(2.8,seed,false,false,1,clock).incident,"");
            compare(scene(4,seed,false,false,1,3).incident,"");
            if (f.incident==="lag") verify(f.route.ms>130);
            if (f.incident==="sweep") compare(f.probe,1);
            if (f.incident==="swarm") {
                const bots=f.links[2].bots;
                verify(bots.live<30 && bots.busted===0);
                compare(Array.from({length:32},(_,i)=>Art.botState(bots,2,i)).filter(x=>x==="online").length,bots.live);
            }
        }
    }

    function test_victoryOnlyAfterSuccess() {
        const endings=[];
        for (let seed=0; seed<20; seed++) {
            const win=scene(7.7,seed,true);
            verify(win.encore);
            endings.push(win.finale);
            verify(!scene(7.7,seed).encore);
            verify(!scene(6.9,seed,true).encore);
        }
        for (const name of ["laugh","header","bite","crew","farewell"])
            verify(endings.includes(name));
        compare(endings.filter(e=>e==="farewell").length,1);
    }
}
