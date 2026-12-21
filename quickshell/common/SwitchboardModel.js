.pragma library
.import "Timeline.js" as T
.import "EncounterEvents.js" as Events

const programs = [
    {id: "wraith", node: "display", start: T.launch[0], capture: T.capture[0]},
    {id: "ghost", node: "policy", start: T.launch[1], capture: T.capture[1]},
    {id: "leech", node: "broker", start: T.launch[2], capture: T.capture[2]}
];

function plan(seed, generation, repairs, lastBurned, burnedGenerations = []) {
    return Events.plan(seed, generation, repairs, lastBurned, burnedGenerations);
}

function breakerDeparture(scene) {
    const t = scene.recovering ? scene.t : 0;
    return {
        active: t >= T.breakerLeaving,
        disconnecting: t >= T.bridgeReturn,
        returning: T.span(t, T.bridgeReturn, T.breakerHome),
        collapse: T.span(t, T.breakerHome, T.breakerCollapsed),
        erase: T.span(t, T.breakerErase[0], T.breakerErase[1]),
        afterglow: T.span(t, T.breakerErase[1], T.recoveryComplete)
    };
}

function resident(program, index, scene, encounter) {
    const {t, accepted, recovering, generation} = scene;
    const attackAt = encounter.attack[index];
    const lostAt = encounter.loss[index];
    const firstHit = index === encounter.outer;
    // A successful counterattack saves everyone except the first target.
    const killed = t >= lostAt && (!accepted || firstHit);
    const lossAge = killed ? t - lostAt : -1;
    const seedAt = accepted ? T.exitRestored : T.reload[index];
    const replacement = killed && (accepted || recovering) && t >= seedAt;
    const dead = killed && !replacement;
    const rebuildEnd = seedAt + (accepted ? .4 : .7);
    const rebuild = replacement ? T.span(t, seedAt, rebuildEnd) : 0;
    const destruction = killed ? T.span(t, lostAt, lostAt + .3) * (1 - rebuild) : 0;
    const bootEnd = program.start + T.bootDuration;
    const loading = replacement ? t < seedAt + T.imageDuration : t >= program.start && t < bootEnd;
    const running = !dead && !loading && t >= bootEnd;
    const attacked = t >= attackAt && !replacement && (!accepted || t < T.jammerRestored);

    let health;
    let claim = T.span(t, program.capture[0], program.capture[1]);
    if (firstHit) {
        health = 1 - T.span(t, attackAt, lostAt);
        claim *= health;
        if (accepted)
            claim = Math.max(claim, T.span(t, T.jammerRestored, T.exitRestored));
    } else {
        // Later targets can take damage before the result, but only collapse on failure.
        const second = index === encounter.damageOrder[1];
        const collapse = second ? T.collapseStarted : T.finalAttack;
        const pressure = attackAt < T.authPending ? T.span(t, attackAt, T.authPending) : 0;
        const drain = second ? .55 : encounter.tier === 4 ? .35 : 0;
        const strain = accepted ? 1 - T.span(t, T.counterattack, T.jammerRestored) : 1;
        const damage = pressure * drain * strain;
        const surviving = accepted ? 1 : 1 - T.span(t, collapse, lostAt);
        health = (1 - damage) * surviving;
        claim *= (1 - damage * .73) * surviving;
    }
    if (replacement) {
        health = T.span(t, seedAt + T.imageDuration, rebuildEnd);
        if (recovering)
            claim = health;
    }
    if (!running)
        health = 0;

    const pid = ((generation + Number(replacement)) * 256 + index + 1)
        .toString(16).toUpperCase().padStart(3, "0");
    return {
        id: program.id, node: program.node, start: program.start, pid,
        health, claim, dead, destruction, rebuild, replacement, loading, running, attacked, seedAt,
        lostAt, lossAge, plateImpact: T.pulse(lossAge, .055, .55),
        opacity: T.span(t, program.start, program.start + .28),
        reveal: replacement ? T.span(t, seedAt, seedAt + T.imageDuration)
                            : T.span(t, program.start, program.start + .35)
    };
}

function defensiveAssist(scene) {
    if (scene.recovering) {
        if (scene.t >= T.residentReady)
            return -1;
        if (scene.tier >= 3 && scene.workers[0].running)
            return 0;
        if (scene.tier >= 2 && scene.workers[1].running)
            return 1;
        return scene.workers[2].running ? 2 : -1;
    }
    if (scene.accepted) {
        if (scene.encore)
            return -1;
        return scene.breaching ? 2 : scene.jammer;
    }
    if (scene.tier === 1)
        return scene.cover;
    if (scene.target < 0)
        return -1;
    const preferred = scene.tier === 3 ? [0, 1, 2] : [1, 0, 2];
    for (const index of preferred) {
        if (index !== scene.target && scene.workers[index].running)
            return index;
    }
    return -1;
}

function iceIntegrity(t, accepted, recovering) {
    if (accepted)
        return 1 - T.span(t, T.relayAssault, T.relayBreached);
    if (!recovering)
        return 1;
    const damage = .8 * T.span(t, T.bridgeReady, T.reload[0]);
    return 1 - damage * (1 - T.span(t, T.residentReady, T.iceRestored));
}

function traceProgress(t, accepted, recovering) {
    if (recovering)
        return 0;
    const progress = (T.span(t, T.traceStarted, T.firstProxyLost)
        + T.span(t, T.secondAttack, T.secondProxyLost)
        + T.span(t, T.lastTraceStarted, T.lastProxyLost)) / 3;
    if (!accepted)
        return progress;
    return Math.min(progress, .5) * (1 - T.span(t, T.exitRestored, T.relayBreached));
}

function burnedCount(t, accepted) {
    if (t < T.firstProxyLost)
        return 0;
    if (accepted || t < T.secondProxyLost)
        return 1;
    return t < T.lastProxyLost ? 2 : 3;
}

// Everyone under attack right now. The target is the one that falls next.
function threatsAt(target, workers) {
    if (target < 0)
        return [];
    const threats = [target];
    for (let i = 0; i < workers.length; ++i) {
        if (i !== target && workers[i].running && workers[i].attacked)
            threats.push(i);
    }
    return threats;
}

function frame(t, outcome, recovery, generation, encounter) {
    const attempt = encounter || plan(0, generation, generation - 1, generation - 1);
    // Keep both outcomes identical until the reveal, even if PAM answered early.
    const resultVisible = t >= T.authResult;
    const accepted = resultVisible && outcome === "success";
    const recovering = recovery && !accepted && t >= T.sessionReady;
    const event = Events.at(attempt, t, accepted, recovering);
    const fighting = t >= T.traceStarted;
    const sessionOpen = event.type === "granted";
    const encore = accepted && t >= T.relayBreached;
    const alarm = resultVisible && !accepted && !recovering;
    const {seed, repairs, lastBurned, variant, signature, outer, jammer, tier, tactic, damageOrder} = attempt;
    const covering = event.type === "trace" && tier <= 2;
    const scene = {
        t, generation, seed, repairs, lastBurned, variant, signature, outer, jammer, tier,
        tactic, damageOrder,
        burnedGenerations: attempt.burned,
        history: attempt.ledger[burnedCount(t, accepted)],
        cover: covering ? (tier === 1 ? jammer : outer) : -1,
        event, target: event.target, accepted, recovering, resultVisible, fighting, sessionOpen,
        encore, alarm,
        booting: t < T.credentialReady,
        atPrompt: t === T.credentialReady,
        denied: event.type === "denied",
        jamming: event.type === "jam",
        scrubbing: accepted && t >= T.exitRestored && !encore,
        patching: event.type === "patch",
        breaching: accepted && t >= T.relayAssault && !sessionOpen,
        tracing: fighting && !resultVisible,
        trace: traceProgress(t, accepted, recovering),
        iceIntegrity: iceIntegrity(t, accepted, recovering),
        closure: alarm ? T.span(t, T.lastProxyLost, T.patchStarted + .45) : 0,
        finale: attempt.finale,
        payoff: accepted ? attempt.payoff : ""
    };
    scene.workers = programs.map((program, i) => resident(program, i, scene, attempt));
    scene.threats = threatsAt(scene.target, scene.workers);
    scene.sight = scene.target;
    if (tier === 4 && scene.threats.length > 1) {
        const beat = Math.floor((t - event.time) / T.sightBeat);
        scene.sight = scene.threats[beat % scene.threats.length];
    }
    scene.nodes = {access: {claim: accepted ? T.span(t, T.portAdvance, T.sessionReady) : 0}};
    for (const worker of scene.workers)
        scene.nodes[worker.node] = {claim: worker.claim};
    scene.assist = defensiveAssist(scene);
    scene.departure = breakerDeparture(scene);
    return scene;
}
