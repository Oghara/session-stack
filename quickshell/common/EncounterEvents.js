.pragma library
.import "Timeline.js" as T

const aliases = ["ORCHID", "MIRAGE", "FROST", "COBALT", "VIPER", "RAVEN", "KITE", "ONYX", "STATIC"];
function hopIdentity(id) {
    return {id: "P" + String(id).padStart(2, "0"), name: aliases[(id - 1) % aliases.length]};
}

// The last nine burned proxies, newest first. Extra prompts can skip a generation
// without burning it, so only list the ones that were lost.
function burnLedger(generation, previous) {
    const history = [];
    for (const g of previous) {
        for (let i = 1; i <= 3; ++i)
            history.push(hopIdentity((g - 1) * 3 + i));
    }
    const ledger = [history];
    for (let count = 1; count <= 3; ++count) {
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
    const burned = burnedGenerations.length ? burnedGenerations.slice(0, 3) : lastBurned ? [lastBurned] : [];
    const ledger = burnLedger(generation, burned);
    const damageOrder = [last, next, outer];
    const loss = [];
    const attack = [];
    const event = (time, type, hops, target = -1, daemonIndex = -1) =>
        ({time, type, hops, target, daemonIndex});
    const lossEvent = (time, hops, daemonIndex, target = -1) => {
        loss[daemonIndex] = time;
        return event(time, "lost", hops, target, daemonIndex);
    };
    // In an ambush ICE already knows the signature and attacks right away.
    attack[outer] = tier === 2 ? T.traceStarted : T.firstAttack;
    attack[next] = tier >= 3 ? T.firstAttack : T.secondAttack;
    attack[last] = tier === 4 ? T.secondAttack : T.finalAttack;
    const common = [
        event(T.credentialReady, "pending", 3),
        event(T.traceStarted, "trace", 3, outer),
        lossEvent(T.firstProxyLost, 2, outer, next)
    ];
    const success = common.concat([
        event(T.counterattack, "jam", 2, -1, jammer),
        event(T.exitRestored, "restore", 3, -1, outer),
        event(T.relayAssault, "flood", 3, -1, 2),
        event(T.relayBreached, "open", 3),
        event(T.sessionReady, "granted", 0)
    ]);
    const failure = common.concat([
        event(T.authResult, "rejected", 2, next),
        lossEvent(T.secondProxyLost, 1, next, last),
        lossEvent(T.lastProxyLost, 0, last),
        event(T.patchStarted, "patch", 0),
        event(T.sessionReady, "denied", 0)
    ]);
    const recovery = [
        event(T.sessionReady, "bridge", 0),
        event(T.rebuildHops[0], "hop", 1),
        event(T.bridgeReady, "seed", 1),
        event(T.reload[2], "reload", 1, -1, 2),
        event(T.rebuildHops[1], "hop", 2),
        event(T.rebuildHops[2], "hop", 3),
        event(T.reload[1], "reload", 3, -1, 1),
        event(T.reload[0], "reload", 3, -1, 0),
        event(T.daemonsReady, "detach", 3),
        event(T.rebind, "rebind", 3)
    ];
    const roll = (seed + generation - 1) % 20;
    const finale = finaleFor(roll);
    let payoff = "";
    if (roll < 3)
        payoff = tier === 1 ? "clean" : tier === 2 ? "rescue" : "shatter";
    else if (roll < 8)
        payoff = ["spoof", "hijack", "swarm"][outer];
    return {seed, generation, repairs, lastBurned, burned, ledger, variant, tier, outer, jammer, signature,
            tactic: ["trace", "ambush", "containment", "elite"][tier - 1],
            damageOrder, loss, attack, success, failure, recovery, finale, payoff};
}

function at(plan, t, accepted, recovering) {
    if (t < T.credentialReady) {
        let hops = 0;
        while (hops < T.bootHops.length && t >= T.bootHops[hops])
            ++hops;
        return {type: "boot", time: 0, hops, target: -1, daemonIndex: -1};
    }
    const events = recovering ? plan.recovery : accepted ? plan.success : plan.failure;
    for (let i = events.length - 1; i >= 0; --i) {
        if (events[i].time <= t)
            return events[i];
    }
    return events[0];
}
