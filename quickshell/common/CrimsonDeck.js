.pragma library
.import "CrimsonTheme.js" as Theme
.import "Timeline.js" as T
.import "EncounterEvents.js" as Events
.import "SwitchboardModel.js" as Model
.import "Narrative.js" as Narrative

// Presentation only. This module never sees credentials or a login backend.
var bg=Theme.background,mono=Theme.mono,pixel=Theme.pixel;
var host=Theme.host, white=Theme.paper, sub=Theme.muted, err=Theme.danger;
const ink=Theme.ink, violet=Theme.violet;
function span(t,a,b){return T.span(t,a,b)}
function launchTime(i){return T.launch[i]}
function branchInk(i){return Theme.branches[i]}
function tones(){return Theme.terminal}
function iceBlue(){return '#76cbff'}
function warningInk(){return Theme.warning}
var programNames=['WRAITH','GHOST','LEECH'];
var targets=['LOGIN PROMPT','TRACE SCANNER','ICE RELAY'];
var paneX=[0,474,990],paneWidth=[474,516,450];

function tint(a,b,r){
 const v=[1,3,5].map(i=>Math.round(parseInt(a.slice(i,i+2),16)*(1-r)+parseInt(b.slice(i,i+2),16)*r));
 return '#'+v.map(n=>n.toString(16).padStart(2,'0')).join('')
}
// Board coordinates stay centered on x=800. The outer cards move toward
// the edges independently of the core, leaving longer routes between them.
function layout(width,height,room){
 const margin=(width-1600)/2, spread=margin*.73;
 const extra=height-900, compact=span(height/(900+180*room),1.1,1.35);
 const boardY=10+extra*.14+36*compact, boardScale=.9+.1*room+.1*compact;
 const sx=1324/1440+(width-1600)*.0004+.05*compact, sy=.88+.16*room+.09*compact;
 const deck={x:800-720*sx,y:height-190-46*room-22*compact,sx,sy};
 const rail=deck.y-22-9*room;
 const accessY=515+extra*.52;
 const accessScale=1+.075*room+.23*compact;
 const cards=[175-spread,1150+spread,175-spread,1150+spread];
 const ports=[522-spread*.58,1078+spread*.58];
 const rows=[211,398+18*room];
 return {width,height,margin,spread,room,boardY,boardScale,deck,rail,
         accessY,accessScale,cards,ports,rows};
}
function paneStart(i){return .02+.17*i}
// Local scene choreography only. Hops belong to the whole deck. They do
// not reference a worker, PID, bot pool, real network or login backend.
function sharedRoute(f) {
 const t=f.t;
 const building=f.state===1 || f.recovering;
 const count=f.event.hops;
 const sealed=!building && !count && !f.held;
 const traced=f.fighting && !building && !(f.accepted && f.turned) && count>0;
 const surge=f.incident==='lag' ? (f.generation+1)%3 : -1;
 const hops=[0,1,2].map(i=>{
   const live=i<count;
   const nextExit=i===2 && f.accepted && t>=T.exitRestored;
   const id=(f.generation-1)*3+i+1+(f.recovering?3:Number(nextExit));
   const burned=!live && !building && !f.held;
   const targeted=traced && i===count-1;
   const ms=live ? 11+12*i+Math.round(3*Math.sin(f.clock*2+i)+
     (surge===i ? 108*Math.sin(Math.PI*f.phase) : 0)) : 0;
   const status=f.held?'RELEASED':burned?'BURNED':!live?'STAGING':targeted?'TRACED':
     surge===i?'DELAYED':f.jamming && i===count-1?'JAMMED':'ONLINE';
   return Object.assign(Events.hopIdentity(id),{ms,live,burned,targeted,status});
 });
 const target=count-1;
 const progress=traced ? span(t,[T.secondProxyLost,T.firstProxyLost,T.traceStarted][target],[T.lastProxyLost,T.secondProxyLost,T.firstProxyLost][target]) : 0;
 const uplink=f.recovering ? span(t,T.rebuildHops[2],T.residentReady) : f.state===1 ? span(t,.42,T.bootHops[2]) :
   f.accepted ? 1-span(t,8.52,T.sessionReady) : 1-span(t,T.lastProxyLost,6.91);
 const patch=f.recovering ? span(t,T.sessionReady,T.bridgeReady)*(1-span(t,T.bridgeReturn,12.8)) : 0;
 return {hops,count,building,sealed,traced,progress,target,uplink,patch,
         ms:hops.reduce((n,h)=>n+h.ms,0)};
}

// Each quartet visits the four crew routines in a different order. A
// second, longer cycle inserts quiet beats and rare encounters. No random
// state to advance when seeking or when a second output comes online.
const routines = ['sweep','lag','swarm','glitch']
function ambientScene(f,seed){
 f.incident = ''
 f.phase = 0
 f.probe = -1
 if (f.state !== 2 || f.resumed) return
 const local = f.repairAge >= 0 ? f.repairAge : f.clock
 const slot = Math.floor(local / T.incidentSlot)
 const quartet = Math.floor(slot / 4)
 const roll = (13 * seed + 11 * f.repairs + 7 * slot + 3 * quartet) % 41
 const start = slot === 0 ? T.repairDebrief : T.repairDebrief - (roll % 7) * .25
 const age = local % T.incidentSlot - start
 if (age < 0 || (roll >= 34 && roll <= 36)) return
 const stride = (seed + quartet + f.repairs) % 2 ? 3 : 1
 const offset = seed + 2 * (quartet + Math.floor(quartet / 4))
 const rare = roll === 40 ? 'counterfeit' : roll === 38 ? 'courier' :
     roll === 37 && f.history.length >= 3 ? 'echo' : ''
 const kind = rare || routines[(offset + slot * stride) % 4]
 const duration = rare ? 2.5 : kind === 'glitch' ? .75 : 2
 if (age >= duration) return
 f.incident = kind
 f.phase = age / duration
 if (kind === 'sweep') f.probe = 1
 if (kind === 'counterfeit' && f.phase >= .5) f.assist = 0
 if (kind === 'courier') f.assist = 2
 if (kind === 'echo') f.assist = 1
}

function taskAt(f,i){
 const w=f.workers[i],claim=f.nodes[w.node].claim;
 // Each row describes the runner's action against a host target.
 // A replacement may take over another daemon's post. Keep that assignment
 // through release so the wire, the card and the breach log agree.
 const post = f.accepted && f.jammer===0 && i!==2 ? 1-i : i;
 const task=(label,detail,progress=null,danger=false,target=targets[post])=>({label,detail,progress,danger,target});
 if(f.probe===i)return f.phase<.6 ? task('INTERCEPT','scanner sweep',f.phase/.6) : task('DEFLECTED','probe deflected');
 if(f.incident==='glitch' && i===0)return task('SPOOFING','spoofing logo',null,false,'HOST SEAL');
 if(f.incident==='swarm' && i===2)return task('REJOINING','syncing swarm',f.phase);
 if(f.incident==='counterfeit'){
   if(i===1 && f.phase<.5)return task('DUPLICATE','unknown image',null,true,'GHOST COPY');
   if(i===0)return f.phase<.5 ? task('CHECKING','testing blink',f.phase*2,false,'GHOST COPY') :
     task('REMOVED','copy discarded',null,false,'GHOST COPY');
 }
 if(f.incident==='courier' && i===2)return f.phase<.5 ? task('CALLING','one bat short',f.phase*2,false,'BOT B73') :
   task('RETRIEVED','B73 back in sync',null,false,'BOT B73');
 if(f.incident==='echo' && i===1)return task('DIVERTING','looping old ID',f.phase,false,f.history[2].id+' ECHO');
 if(f.held)return task(['UNLOCKED','CLEAR','DOWN'][post],'session open');
 if(w.dead)return task(['LOCKED OUT','EVICTED','LINK LOST'][i],'ICE quarantine',null,true);
 if(f.state===1&&f.t<=launchTime(i))return task('WAITING','standby');
 const boot=f.state===1?span(f.t,launchTime(i),launchTime(i)+T.bootDuration):1;
 if(boot<1)return task('LOADING','loading '+Math.round(boot*100)+'%',boot);
 if(w.loading){
  const seed=w.seedAt;
  return task('RELOADING','mounting image',span(f.t,seed,seed+T.imageDuration));
 }
 if(f.accepted&&f.turned){
  if(i!==2 && i!==f.jammer)return f.t>=T.relayBreached?task('OPENING','opening session',f.nodes.access.claim):task('HOLDING','holding prompt');
  if(i===f.jammer){
   if(f.jamming)return task('JAMMING','blocking trace');
   if(f.scrubbing)return task('SCRUBBING','erasing trail',1-2*f.trace);
   return task('CLEAR','trace cleared');
  }
  if(!f.breaching)return task('CHARGING','priming swarm');
  return f.iceIntegrity>0?task('FLOODING','flooding relay',1-f.iceIntegrity):task('DOWN','relay offline');
 }
 if(f.assist===i){
  if(i===0)return task('SPOOFING','decoy signature',null,false,'TRACE SCANNER');
  if(i===1)return task('SHIELDING','decoy route');
  return task('SWARMING','covering crew');
 }
 if(f.fighting&&!f.recovering){
  if(w.attacked)return task(['LOSING','FIGHTING','UNDER FIRE'][i],'under trace',w.health,true);
  if(i===1)return task('TRACKING','tracking ICE');
  if(i===0)return task('HOLDING','holding prompt');
 }
 if(claim<.999)return task(['BINDING','LINKING','ARMING'][i],['binding prompt','linking scanner','arming flood'][i],claim);
 return task(['HIJACKED','WATCHING','ARMED'][i],['prompt bound','watching ICE','swarm loaded'][i]);
}
function relay(w,i,f){
 const lost=w.dead;
 const chipped=w.attacked&&w.health<.999;
 const retired=f.held;
 const linked=w.running?Math.min(w.health,span(f.t,w.start+T.bootDuration,w.start+.92)):0;
 const connected=retired||lost?0:Math.min(8,Math.ceil(linked*8));
 const boot=w.replacement?w.seedAt:w.start;
 const since=f.t-(lost?f.loss[i]:boot);
 const flash=since>=0?1-span(since,.08,.88):0;
 const color=lost?err:branchInk(i);
 const status=retired?'RELEASED':lost?'LINK LOST':w.loading?'LOADING':!w.running?'STANDBY':chipped?'TRACED':connected<8?'SYNCING':w.replacement?'REJOINED':'LINKED';
 return {lost,retired,connected,chip:chipped,since,flash,color,status,bots:botsOnLink(w,i,f,connected,lost)};
}
function botnetHealth(f){
 const t=f.t;
 let load=0;
 if(f.recovering){
  load=50*(1-span(t,T.sessionReady,12.9));
 }else if(f.state===4||f.state===6){
  // Both attempts start alike. Ghost stops the second trace, then Flood peaks.
  load=22*span(t,T.credentialReady,T.firstProxyLost)+14*span(t,T.firstProxyLost,T.authResult);
  if(f.accepted){
   load+=15*span(t,T.exitRestored,T.relayBreached);
   load*=1-span(t,T.relayBreached,T.sessionReady);
  }else{
   load+=20*span(t,T.authResult,T.lastProxyLost)-6*span(t,T.lastProxyLost,T.sessionReady);
  }
 }
 const clock=f.clock;
 const sway=2-1.4*Math.cos(3.1*clock)-.9*Math.cos(5.3*clock);
 return Math.max(40,Math.min(100,Math.round(100-load-sway)));
}
// The eight link bars on a daemon each cover four simulated bots.
// A stable permutation scatters the losses and makes seeking reproducible.
const botsPerDaemon=32;
function botsOnLink(w,i,f,connected,lost){
 const cap=botsPerDaemon,clock=f.clock;
 const step=Math.floor(clock*1.35);
 const fluctuation=connected===8?Math.floor(1.35*(1+Math.sin(step*2.33+i*7.9))):0;
 const drift=f.incident==='swarm' && i===2 ? Math.round(6*Math.sin(f.phase*Math.PI)) : 0;
 const courier=f.incident==='courier' && i===2;
 const live=Math.max(0,connected*4-fluctuation-drift-Number(courier && f.phase<.5));
 const cut=lost?span(f.t,f.loss[i],f.loss[i]+.37):0;
 const hits=w.attacked&&!w.replacement&&!f.held?Math.round((1-w.health)*(6+f.level)):0;
 const busted=lost?Math.round(6+f.level+cut*(3+i*2)):Math.min(cap-live,hits);
 // Rotate the permutation rather than overriding one pip and skewing the
 // counters. B73 is slot 8 on Leech's link, last out and first back.
 const offset=courier ? cap-botRank(i,8)-Number(f.phase<.5) :
   live>=30 ? (i*11+Math.floor(step/4)*3)%cap : 0;
 return {live,busted,offset};
}
function botRank(i,j){return (j*13+i*7)%botsPerDaemon}
function botState({live,busted,offset},i,j){
 const rank=botRank(i,j);
 if(rank<busted)return 'busted';
 return (rank-busted+offset)%(botsPerDaemon-busted)<live?'online':'standby';
}
function watchText(f,i,q){
 return programNames[i]+'  #'+f.workers[i].pid+'  '+q.status+(q.retired?'':'  '+q.bots.live+'/32');
}
function poolCount(q){
 return q.retired?'FREE':q.lost?'−'+q.bots.busted:q.bots.live+'/32';
}
function botCount(f,total,busted){
 if(f.held)return '96 RELEASED';
 if(busted)return total+' LIVE  /  '+busted+' LOST';
 return total+' / 96 LIVE';
}
function healthStyle(pct,f){
 if(f.held)return {color:ink,status:'IDLE'};
 if(f.accepted&&f.turned&&(pct<70 || f.encore)){
  return {color:ink,status:f.t<T.relayAssault?'RALLYING':f.iceIntegrity>0?'PEAK LOAD':'COOLING'};
 }
 if(f.denied||f.alarm&&f.t>=T.lastProxyLost)return {color:err,status:'ISOLATED'};
 if(f.recovering)return {color:iceBlue(),status:'REBUILDING'};
 if(f.state===1&&f.t<1.3)return {color:tones().dim,status:'STANDBY'};
 const level=pct>=90?0:pct>=70?1:pct>=55?2:3;
 return {
  color:(['#57ffcf','#ffe361','#ff9b43','#ff5968'])[level],
  status:['NOMINAL','UNDER LOAD','DEGRADED','CRITICAL'][level]
 };
}
function decorate(model,generation,seed=model.seed,clock=0,lastRepairTime=-1,resumed=false) {
 // Production has a shared, precomputed plan. Preview and tests may replay
 // the same frame against another seed without mutating its worker state.
 const f=seed===model.seed && generation===model.generation ? Object.assign({},model) :
    Model.frame(model.t,model.accepted?'success':'failure',model.recovering,generation,
                Model.plan(seed,generation,model.repairs,model.lastBurned,model.burnedGenerations));
 f.clock=clock;
 f.resumed=resumed;
 f.repairAge=lastRepairTime<0 ? -1 : clock-lastRepairTime;
 f.sec=f.t+clock+(generation-1)*(T.recoveryComplete-T.credentialReady);
 ambientScene(f,seed);
 if(f.probe>=0) f.sight=f.target=f.probe;
 f.route=sharedRoute(f);
 f.hops=f.route.count;
 f.links=f.workers.map((w,i)=>relay(w,i,f));
 f.tasks=f.workers.map((_,i)=>taskAt(f,i));
 f.free=botnetHealth(f);
 f.vitals=healthStyle(f.free,f);
 return f;
}
function channelState(f,method,login,fx,serviceFailed){
 const error=serviceFailed?'Authentication unavailable':['Incorrect password','Face not recognized','Fingerprint not recognized'][method] || 'Access denied';
 const t=f.t;
 const ready=f.state===2;
 const methodId=method;
 let prefix='mt:/auth',text='',title='Credential channel',note='',start=0,paint=host,owned=false;
 let progress=0,label='HOST LOCK',stamp=0;
 const set=(s,p,line,hint,take=false)=>{
   start=s;prefix=p;text=line;note=hint;owned=take;paint=take?ink:host;
 };
 if(ready){
  title=login?'Sign in':'Unlock session';prefix='runner@03';owned=true;paint=ink;
  label=login?'':'OPERATOR   /   NODE 03';
  text=['Enter password','Face recognition','Fingerprint scan'][methodId];
 }else if(f.denied){
  title='Access denied';label='BLACK ICE  /  SEALED  '+['I','II','III','IV'][f.level-1];paint=err;
  prefix='ice@03';text=error;note='PROXY CHAIN DISCONNECTED  /  PATCH READY';
 }else if(f.held){
  title='Access granted';label='IDENTITY VERIFIED';paint=ink;owned=true;
  prefix='runner@03';text=['session opened. welcome back.','route clean. welcome back.','trace erased. welcome back.'][f.variant];
  note='TRACE CLEARED    /    PROXIES RELEASED';
 }else if(t<T.credentialReady){
  progress=span(t,0,T.credentialReady);
  set(0,'mt:/auth',login?'locate ingress':'resume link',
      login?'Wraith is looking for a way in.':'Ghost kept the channel open. Reconnecting.');
  if(t>=.92)set(.92,'mt:/auth','input buffered',login?'Wraith finds the login prompt.':'Wraith recognizes your session.');
  if(t>=1.48){
   set(1.48,'wraith:~','attach ghost','Ghost is watching for a trace',true);
   if(fx)paint=tint(host,ink,span(t,1.48,1.76));
  }
  if(t>=2.1)set(2.1,'runner@03','bind tty03',login?'Three proxies in place. First contact.':'Leech is back. Three proxies in place.',true);
  if(t>=2.56)note='Local input restored';
  label=owned?'DECK ATTACHED':'HOST LOCK';
 }else if(f.recovering){
  title='ICEbreaker';label='RECOVERY';progress=span(t,T.sessionReady,T.recoveryComplete);
  set(T.sessionReady,'breaker:~','bridge online','ICEbreaker / ' + f.history[2].name + ' burned. Bypass on my mark.',true);
  if(t>=T.bridgeReady)set(T.bridgeReady,'breaker:~','reload leech','ICEbreaker / Leech first. I need those wings.',true);
  if(t>=T.reload[1])set(T.reload[1],'leech:~','spawn ghost wraith',[
   'Leech / Ghost, Wraith. Sound off.', 'Leech / Give that eye a false trail.',
   'Leech / Wraith, steal us a service badge.', 'Leech / Three channels. Change formation.'
  ][f.tier-1],true);
  if(t>=T.residentReady)set(T.residentReady,'breaker:~','detach --clean','ICEbreaker / Your bridge now. Stay ghost.',true);
  if(t>=T.rebind)set(T.rebind,'runner@03','bind tty03','The terminal is yours again',true);
 }else{
  const cue=Narrative.terminal(f,method,serviceFailed,programNames);
  set(f.event.time,cue.prefix,cue.text,cue.note,cue.prefix!=='ice@03');
  if(f.patching){
   title='Emergency patch'; label='PATCH'; progress=span(t,T.patchStarted,T.sessionReady);
  }else if(f.accepted){
   title='Counterattack'; label='CAPTURE'; progress=span(t,T.authResult,T.sessionReady);
  }else{
   title=f.alarm?error:'Black ICE'; label=f.alarm?'CONTAINMENT':'TRACE'; progress=f.trace;
  }
  if(!owned||f.alarm)paint=err;
 }

 const running=!ready&&!f.denied&&!f.held;
 if(running){
  label+='  '+Math.round(100*progress)+'%';
  stamp=t-start;
  const duration=t<T.credentialReady?.16:.26;
  if(fx&&start&&stamp<duration){
   const count=Math.floor(stamp*(text.length/duration));
   const scrambled=stamp<duration*.65?'░▒▓'.slice(0,Math.min(3,text.length-count)):'';
   text=text.slice(0,count)+scrambled;
  }
 }
 return {ready,running,prefix,text,title,note,paint,owned,progress,label,stamp,methodId}
}

function botName(i,j){return 'B'+String(i*botsPerDaemon+j+1).padStart(2,'0')}
function headline(f) {
 const r=f.route;
 if(f.held)return 'route released';
 if(f.recovering)return f.hops===3?'new route masked':'rebuilding route';
 if(f.state===1)return 'linking proxies';
 if(f.incident==='lag')return 'latency spike';
 if(f.accepted&&f.turned)return f.jamming?'trace jammed':f.scrubbing?'erasing trail':'trail erased';
 if(r.sealed)return 'link cut / identity safe';
 return r.traced?'ICE tracing '+r.hops[r.target].name:'identity masked';
}
function eventText(f){return Narrative.eventText(f,programNames)}
