.pragma library
.import "Timeline.js" as T
.import "EncounterEvents.js" as Events

// The simulation is a pure projection of scene time and the attempt plan.
// It has no reference to credentials, authentication workers or the launcher.
function span(t, a, b) { return T.span(t, a, b) }
function plan(seed, generation, repairs, lastBurned, burnedGenerations = []) {
    return Events.plan(seed, generation, repairs, lastBurned, burnedGenerations)
}
const programs = [
    {id:'wraith', node:'display', start:T.launch[0], capture:[1.82, 2.07]},
    {id:'ghost', node:'policy', start:T.launch[1], capture:[1.99, 2.24]},
    {id:'leech', node:'broker', start:T.launch[2], capture:[2.15, 2.42]}
]

function breakerDeparture(m) {
    const t = m.recovering ? m.t : 0
    return {
        active: t >= 12.05,
        disconnecting: t >= T.bridgeReturn,
        returning: span(t, T.bridgeReturn, 12.68),
        collapse: span(t, 12.68, 12.84),
        erase: span(t, 13.01, 13.1),
        afterglow: span(t, 13.1, T.recoveryComplete)
    }
}

function resident(p, i, f, encounter) {
    const {t, accepted, recovering, generation, outer, damageOrder} = f
    const attackAt = encounter.attack[i]
    const lostAt = encounter.loss[i]
    const killed = t >= lostAt && (!accepted || i === outer)
    const seedAt = accepted ? T.exitRestored : T.reload[i]
    const replacement = killed && (accepted || recovering) && t >= seedAt
    const dead = killed && !replacement
    const rebuildEnd = seedAt + (accepted ? .4 : .7)
    const rebuild = replacement ? span(t, seedAt, rebuildEnd) : 0
    const destruction = killed ? span(t, lostAt, lostAt + .3)*(1-rebuild) : 0
    const loading = replacement ? t < seedAt + T.imageDuration : t >= p.start && t < p.start + T.bootDuration
    const running = !dead && !loading && t >= p.start + T.bootDuration
    const attacked = t >= attackAt && !replacement && (!accepted || t < T.jammerRestored)
    const pressure = attackAt < T.authPending ? span(t, attackAt, T.authPending) : 0
    let health = 1
    let claim = span(t, p.capture[0], p.capture[1])
    if (i === outer) {
        health -= span(t, attackAt, lostAt)
        claim *= health
        if (accepted)
            claim = Math.max(claim, span(t, T.jammerRestored, T.exitRestored))
    } else {
        const second = i === damageOrder[1]
        const collapse = second ? T.collapseStarted : T.finalAttack
        // Containment and elite ICE pressure several plates at once. The
        // final losses still land on the original proxy destruction cues.
        const drain = second ? .55 : encounter.tier === 4 ? .35 : 0
        const loss = pressure * drain
        const strain = accepted ? 1-span(t, T.counterattack, T.jammerRestored) : 1
        const surviving = accepted ? 1 : 1-span(t, collapse, lostAt)
        health = (1-loss*strain)*surviving
        claim *= (1-loss*strain*.73)*surviving
    }
    if (replacement) {
        health = span(t, seedAt + T.imageDuration, rebuildEnd)
        if (recovering) claim = health
    }
    if (!running) health = 0
    const pid = ((generation + Number(replacement))*256 + i + 1)
        .toString(16).toUpperCase().padStart(3, '0')
    return {
        id:p.id, node:p.node, start:p.start, pid, health, claim, dead, destruction,
        rebuild, replacement, loading, running, attacked, seedAt,
        opacity:span(t, p.start, p.start + .28),
        reveal:replacement ? span(t, seedAt, seedAt + T.imageDuration) : span(t, p.start, p.start + .35)
    }
}

function defensiveAssist(f) {
    if (f.recovering) {
        if (f.t >= T.residentReady) return -1
        if (f.tier >= 3 && f.workers[0].running) return 0
        if (f.tier >= 2 && f.workers[1].running) return 1
        return f.workers[2].running ? 2 : -1
    }
    if (f.accepted) return f.encore ? -1 : f.breaching ? 2 : f.jammer
    if (f.tier === 1) return f.cover
    if (f.target < 0) return -1
    // A survivor covers the target until the last proxy goes down.
    const preferred = f.tier === 3 ? [0,1,2] : [1,0,2]
    for (const i of preferred) {
        if (i !== f.target && f.workers[i].running) return i
    }
    return -1
}

function frame(t, outcome, recovery, generation, encounter) {
    const e = encounter || plan(0, generation, generation-1, generation-1)
    const turned = t >= T.authResult
    const accepted = turned && outcome === 'success'
    const recovering = recovery && !accepted && t >= T.sessionReady
    const event = Events.at(e, t, accepted, recovering)
    const fighting = t >= T.traceStarted
    const held = event.type === 'granted'
    const denied = event.type === 'denied'
    const encore = accepted && t >= T.relayBreached
    const iceIntegrity = accepted ? 1-span(t, T.relayAssault, T.relayBreached) :
        recovering ? 1-.8*span(t, T.bridgeReady, T.reload[0])*(1-span(t, T.residentReady, 13)) : 1
    const progress = (span(t, T.traceStarted, T.firstProxyLost)
        + span(t, T.secondAttack, T.secondProxyLost)
        + span(t, 5.85, T.lastProxyLost))/3
    const trace = recovering ? 0 : accepted ? Math.min(progress, .5)*(1-span(t, T.exitRestored, T.relayBreached)) : progress
    const burned = t < T.firstProxyLost ? 0 : accepted || t < T.secondProxyLost ? 1 :
        t < T.lastProxyLost ? 2 : 3
    const f = {
        t, generation, seed:e.seed, repairs:e.repairs, lastBurned:e.lastBurned, variant:e.variant,
        burnedGenerations:e.burned, history:e.ledger[burned],
        signature:e.signature, cover:event.type === 'trace' && e.tier <= 2 ? (e.tier === 1 ? e.jammer : e.outer) : -1,
        outer:e.outer, jammer:e.jammer, tier:e.tier, level:e.tier, tactic:e.tactic,
        damageOrder:e.damageOrder, loss:e.loss, target:event.target, event,
        accepted, recovering, turned, fighting, held, denied, encore, trace, iceIntegrity,
        state:recovering ? 5 : t < T.credentialReady ? 1 : t === T.credentialReady ? 2 : accepted ? 6 : 4,
        portOpen:held, jamming:event.type === 'jam', scrubbing:accepted && t >= T.exitRestored && !encore,
        alarm:turned && !accepted && !recovering, patching:event.type === 'patch',
        breaching:accepted && t >= T.relayAssault && !held,
        tracing:fighting && !turned, finale:e.finale, payoff:accepted ? e.payoff : ''
    }
    f.workers = programs.map((p, i) => resident(p, i, f, e))
    // An attack can have several live contacts. The reticle sweeps among
    // them while target continues to identify the next scheduled casualty.
    f.threats = []
    if (f.target >= 0) {
        f.threats.push(f.target)
        for (let i = 0; i < f.workers.length; ++i)
            if (i !== f.target && f.workers[i].running && f.workers[i].attacked)
                f.threats.push(i)
    }
    const beat = Math.floor((t - event.time) / T.sightBeat)
    f.sight = e.tier === 4 && f.threats.length > 1 ? f.threats[beat % f.threats.length] : f.target
    f.nodes = {access:{claim:accepted ? span(t, T.portAdvance, T.sessionReady) : 0}}
    for (const w of f.workers) f.nodes[w.node] = {claim:w.claim}
    f.assist = defensiveAssist(f)
    f.departure = breakerDeparture(f)
    return f
}
