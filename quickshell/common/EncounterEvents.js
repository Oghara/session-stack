.pragma library
.import "Timeline.js" as Timeline

const aliases = ["ORCHID", "MIRAGE", "FROST", "COBALT", "VIPER", "RAVEN", "KITE", "ONYX", "STATIC"];

function hopIdentity(id) {
    return {
        id: "P" + String(id).padStart(2, "0"),
        name: aliases[(id - 1) % aliases.length]
    };
}

// The last nine burned proxies, newest first. Extra prompts can skip a generation
// without burning it, so only list the ones that were lost.
function burnLedger(generation, previous) {
    const history = [];
    for (const prevGeneration of previous) {
        for (let i = 1; i <= 3; i++)
            history.push(hopIdentity((prevGeneration - 1) * 3 + i));
    }

    const ledger = [history];
    for (let count = 1; count <= 3; count++) {
        const lost = hopIdentity(generation * 3 + 1 - count);
        ledger.push([lost].concat(ledger[count - 1].slice(0, 8)));
    }
    return ledger;
}

// Ghost covers for the first target. If that is Ghost, Wraith does it.
function coverFor(target) {
    return target === 1 ? 0 : 1;
}

function finaleFor(roll) {
    if (roll < 13)
        return "laugh";
    if (roll < 15)
        return "bite";
    if (roll < 17)
        return "header";
    if (roll < 19)
        return "crew";
    return "farewell";
}

// Works out the whole attempt up front, so seeking shows the same events as
// playing it. Both outcomes are identical until the result comes in.
function plan(seed, generation, repairs, lastBurned, burnedGenerations = []) {
    const tier = Math.min(4, 1 + repairs);
    const variant = (seed + repairs) % 3;
    let outer = (variant + 2) % 3;
    let next = (variant + 1) % 3;

    if (tier === 2) {
        // Go after whoever covered last time.
        const firstCasualty = (seed + 2) % 3;
        outer = coverFor(firstCasualty);
        next = firstCasualty;
    } else if (tier === 4) {
        // Shuffle the order. Only the seed and repair count matter, so
        // all monitors agree.
        outer = (seed + repairs * 7 + Math.floor(seed / 3)) % 3;
        next = (outer + 1 + (seed + repairs) % 2) % 3;
    }

    const last = 3 - outer - next;
    const jammer = coverFor(outer);
    const signature = (seed * 23 + 7) % 60;
    const burned = burnedGenerations.length
        ? burnedGenerations.slice(0, 3)
        : (lastBurned ? [lastBurned] : []);
    const ledger = burnLedger(generation, burned);
    const damageOrder = [last, next, outer];
    const loss = [];
    const attack = [];

    function makeEvent(time, type, hops, target = -1, daemonIndex = -1) {
        return { time: time, type: type, hops: hops, target: target, daemonIndex: daemonIndex };
    }

    function lossEvent(time, hops, daemonIndex, target = -1) {
        loss[daemonIndex] = time;
        return makeEvent(time, "lost", hops, target, daemonIndex);
    }

    // In an ambush ICE already knows the signature and attacks right away.
    attack[outer] = tier === 2 ? Timeline.traceStarted : Timeline.firstAttack;
    attack[next] = tier >= 3 ? Timeline.firstAttack : Timeline.secondAttack;
    attack[last] = tier === 4 ? Timeline.secondAttack : Timeline.finalAttack;

    const common = [
        makeEvent(Timeline.credentialReady, "pending", 3),
        makeEvent(Timeline.traceStarted, "trace", 3, outer),
        lossEvent(Timeline.firstProxyLost, 2, outer, next)
    ];

    const success = common.concat([
        makeEvent(Timeline.counterattack, "jam", 2, -1, jammer),
        makeEvent(Timeline.exitRestored, "restore", 3, -1, outer),
        makeEvent(Timeline.relayAssault, "flood", 3, -1, 2),
        makeEvent(Timeline.relayBreached, "open", 3),
        makeEvent(Timeline.sessionReady, "granted", 0)
    ]);

    const failure = common.concat([
        makeEvent(Timeline.authResult, "rejected", 2, next),
        lossEvent(Timeline.secondProxyLost, 1, next, last),
        lossEvent(Timeline.lastProxyLost, 0, last),
        makeEvent(Timeline.patchStarted, "patch", 0),
        makeEvent(Timeline.sessionReady, "denied", 0)
    ]);

    const recovery = [
        makeEvent(Timeline.sessionReady, "bridge", 0),
        makeEvent(Timeline.rebuildHops[0], "hop", 1),
        makeEvent(Timeline.bridgeReady, "seed", 1),
        makeEvent(Timeline.reload[2], "reload", 1, -1, 2),
        makeEvent(Timeline.rebuildHops[1], "hop", 2),
        makeEvent(Timeline.rebuildHops[2], "hop", 3),
        makeEvent(Timeline.reload[1], "reload", 3, -1, 1),
        makeEvent(Timeline.reload[0], "reload", 3, -1, 0),
        makeEvent(Timeline.daemonsReady, "detach", 3),
        makeEvent(Timeline.rebind, "rebind", 3)
    ];

    const roll = (seed + generation - 1) % 20;
    const finale = finaleFor(roll);
    let payoff = "";
    if (roll < 3) {
        if (tier === 1)
            payoff = "clean";
        else if (tier === 2)
            payoff = "rescue";
        else
            payoff = "shatter";
    } else if (roll < 8) {
        payoff = ["spoof", "hijack", "swarm"][outer];
    }

    const tactics = ["trace", "ambush", "containment", "elite"];
    return {
        seed: seed,
        generation: generation,
        repairs: repairs,
        lastBurned: lastBurned,
        burned: burned,
        ledger: ledger,
        variant: variant,
        tier: tier,
        outer: outer,
        jammer: jammer,
        signature: signature,
        tactic: tactics[tier - 1],
        damageOrder: damageOrder,
        loss: loss,
        attack: attack,
        success: success,
        failure: failure,
        recovery: recovery,
        finale: finale,
        payoff: payoff
    };
}

function at(encounter, t, accepted, recovering) {
    if (t < Timeline.credentialReady) {
        let hops = 0;
        while (hops < Timeline.bootHops.length && t >= Timeline.bootHops[hops])
            hops++;
        return { type: "boot", time: 0, hops: hops, target: -1, daemonIndex: -1 };
    }

    const events = recovering
        ? encounter.recovery
        : (accepted ? encounter.success : encounter.failure);
    for (let i = events.length - 1; i >= 0; i--) {
        if (events[i].time <= t)
            return events[i];
    }
    return events[0];
}
