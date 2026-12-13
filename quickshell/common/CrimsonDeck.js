.pragma library

// Presentation only. This module never sees credentials or a login backend.
var bg='#110d14',mono='Share Tech Mono',pixel='Silkscreen';
var stickers=[
['  ##       ##  ','  ###     ###  ','  ############ ',' ############# ','####  ####  ###','####  ####  ###','###############',' ######### ### ','  ###  #  ###  ','   #########   ','    #  #  #    '],
['     #####     ','   #########   ','  ###########  ',' ############# ',' ###  ###  ### ',' ###  ###  ### ',' ############# ',' ######  ##### ','###############','#### ##### ####',' #    ##    ## '],
['    #######    ','  ###########  ',' ############# ',' ###  ###  ### ',' ##    #    ## ',' ###  ###  ### ','  ###########  ','   ### # ###   ','    #######    ','    # # # #    '],
['      ###      ','     ###       ','    ###  ###   ','   ###  ###    ','  ###########  ',' ###########   ','      ####     ','     ###       ','    ##         ','   #           ']];
function buildSpritePath(index) {
    const rows = stickers[index];
    if (!rows) return "";
    let d = "";
    for (let j = 0; j < rows.length; j++) {
        const line = rows[j];
        let i = 0;
        while (i < line.length) {
            if (line[i] === "#") {
                const start = i;
                while (i < line.length && line[i] === "#") i++;
                const w = (i - start) * 4;
                d += "M" + (start * 4) + " " + (j * 4) + "h" + w + "v4h-" + w + "Z";
            } else {
                i++;
            }
        }
    }
    return d;
}

var host='#ff5360', white='#ffe9df', sub='#c7a6b0', err='#ff7864';
const ink='#73d9ff', violet='#c3a0ff';
var span=(t,a,b)=>{const v=Math.min(1,Math.max(0,(t-a)/(b-a)));return v*v*(3-2*v)};
function launchTime(i){return .90+i*.29}
function branchInk(i){return [ink,'#76cbff',violet][i]}
function tones(){return {base:'#08111d',shade:'#101f30',rule:'#355168',dim:'#93afc5',text:'#e1f4ff'}}
function iceBlue(){return '#76cbff'}
function warningInk(){return '#ffb44b'}
var programNames=['WRAITH','GHOST','LEECH'];
var ports=['ingress','watchdog','flood'];
var targets=['LOGIN PROMPT','TRACE SCANNER','ICE RELAY'];
var paneX=[0,474,990],paneWidth=[474,516,450];
const lossTimes=[6.55,5.8,4.05],seedTimes=[11.2,10.8,10.1];
function tint(a,b,r){
 const v=[1,3,5].map(i=>Math.round(parseInt(a.slice(i,i+2),16)*(1-r)+parseInt(b.slice(i,i+2),16)*r));
 return '#'+v.map(n=>n.toString(16).padStart(2,'0')).join('')
}
// Board coordinates stay centered on x=800. The outer cards move toward
// the edges independently of the core, leaving longer routes between them.
function layout(width,height,room){
 const margin=(width-1600)/2, spread=margin*.73;
 const extra=height-900, boardY=10+extra*.14, boardScale=.9+.1*room;
 const sx=1324/1440+(width-1600)*.0004,sy=.88+.16*room;
 const deck={x:800-720*sx,y:height-190-46*room,sx,sy};
 const rail=deck.y-22-9*room;
 const accessY=515+extra*.52;
 const accessScale=1+.075*room;
 const cards=[175-spread,1150+spread,175-spread,1150+spread];
 const ports=[522-spread*.58,1078+spread*.58];
 const rows=[211,398+18*room];
 return {width,height,margin,spread,room,boardY,boardScale,deck,rail,
         accessY,accessScale,cards,ports,rows};
}
function paneStart(i){return .02+.17*i}
// Local scene choreography only. Hops belong to the whole deck. They do
// not reference a worker, PID, bot pool, real network or login backend.
const aliases=['ORCHID','MIRAGE','FROST','COBALT','VIPER','RAVEN','KITE','ONYX','STATIC'];
function sharedRoute(f) {
 const t=f.t;
 const building=f.state===1 || f.recovering;
 const exitLost=!building && t>=4.05 && !(f.accepted && t>=6.15);
 const count=f.held ? 0 : building ?
   (f.recovering ? [9.65,10.15,10.65] : [.55,.98,1.41]).filter(x=>t>=x).length :
   !f.accepted && t>=6.55 ? 0 : !f.accepted && t>=5.8 ? 1 : exitLost ? 2 : 3;
 const sealed=!building && !count && !f.held;
 const traced=f.fighting && !building && !(f.accepted && f.turned) && count>0;
 const surge=f.incident==='lag' ? (f.generation+1)%3 : -1;
 const hops=[0,1,2].map(i=>{
   const live=i<count;
   const nextExit=i===2 && f.accepted && t>=6.15;
   const id=(f.generation-1)*3+i+1+(f.recovering?3:Number(nextExit));
   const burned=!live && !building && !f.held;
   const targeted=traced && i===count-1;
   const ms=live ? 11+12*i+Math.round(3*Math.sin(f.clock*2+i)+
     (surge===i ? 108*Math.sin(Math.PI*f.phase) : 0)) : 0;
   const status=f.held?'RELEASED':burned?'BURNED':!live?'STAGING':targeted?'TRACED':
     surge===i?'DELAYED':f.jamming && i===count-1?'JAMMED':'ONLINE';
   return {id:'P'+String(id).padStart(2,'0'),name:aliases[(id-1)%aliases.length],ms,live,burned,targeted,status};
 });
 const target=count-1;
 const progress=traced ? span(t,[5.8,4.05,3.2][target],[6.55,5.8,4.05][target]) : 0;
 const uplink=f.recovering ? span(t,10.65,11.9) : f.state===1 ? span(t,.42,1.41) :
   f.accepted ? 1-span(t,8.52,8.8) : 1-span(t,6.55,6.91);
 const patch=f.recovering ? span(t,8.8,9.7)*(1-span(t,12.38,12.8)) : 0;
 return {hops,count,building,sealed,traced,progress,target,uplink,patch,
         ms:hops.reduce((n,h)=>n+h.ms,0)};
}

// A brief incident every five seconds while waiting for input. A zero
// ambient clock (reduced motion) always leaves the board at rest.
function ambientScene(f,seed){
 const n=Math.floor(f.clock/5), age=f.clock%5;
 const kind=['sweep','lag','swarm','glitch'][(n+seed)%4];
 const duration=kind==='glitch'?.75:2;
 f.incident=f.state===2 && age>=2.5 && age<2.5+duration ? kind : '';
 f.phase=f.incident ? (age-2.5)/duration : 0;
 f.probe=f.incident==='sweep'?1:-1;
}

function taskAt(f,i){
 const w=f.workers[i],claim=f.nodes[w.node].claim;
 // Each row describes the runner's action against a host target.
 const task=(label,detail,progress=null,danger=false)=>({label,detail,progress,danger});
 if(f.probe===i)return f.phase<.6 ? task('INTERCEPT','scanner sweep',f.phase/.6) : task('DEFLECTED','probe deflected');
 if(f.incident==='glitch' && i===0)return task('SPOOFING','spoofing logo');
 if(f.incident==='swarm' && i===2)return task('REJOINING','syncing swarm',f.phase);
 if(f.held)return task(['UNLOCKED','CLEAR','DOWN'][i],'session open');
 if(w.dead)return task(['LOCKED OUT','EVICTED','LINK LOST'][i],'ICE quarantine',null,true);
 if(f.state===1&&f.t<=launchTime(i))return task('WAITING','standby');
 const boot=f.state===1?span(f.t,launchTime(i),launchTime(i)+.6):1;
 if(boot<1)return task('LOADING','loading '+Math.round(boot*100)+'%',boot);
 if(w.loading){
  const seed=f.accepted?6.15:seedTimes[i];
  return task('RELOADING','mounting image',span(f.t,seed,seed+.28));
 }
 if(f.accepted&&f.turned){
  if(i!==2 && i!==f.jammer)return f.t>=7.35?task('OPENING','opening session',f.nodes.access.claim):task('HOLDING','holding prompt');
  if(i===f.jammer){
   if(f.jamming)return task('JAMMING','blocking trace');
   if(f.scrubbing)return task('SCRUBBING','erasing trail',1-2*f.trace);
   return task('CLEAR','trace cleared');
  }
  return f.iceIntegrity>0?task('FLOODING','flooding relay',1-f.iceIntegrity):task('DOWN','relay offline');
 }
 if(f.fighting&&!f.recovering){
  if(w.attacked)return task(['LOSING','FIGHTING','UNDER FIRE'][i],'under trace',w.health,true);
  if(i===1)return task('TRACKING','tracking ICE');
  if(i===0)return task('HOLDING','holding prompt');
 }
 if(claim<.999)return task(['BINDING','LINKING','ARMING'][i],['binding prompt','linking scanner','arming flood'][i],claim);
 return task(['HIJACKED','WATCHING','ARMED'][i],['prompt bound','watching for ICE','flood ready'][i]);
}
function relay(w,i,f){
 const lost=w.dead;
 const chipped=w.op==='resist'&&w.health<.999;
 const retired=f.held;
 const linked=w.running?Math.min(w.health,span(f.t,w.start+.3,w.start+.92)):0;
 const connected=retired||lost?0:Math.min(8,Math.ceil(linked*8));
 const boot=w.replacement?(f.accepted?6.15:seedTimes[i]):w.start;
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
  load=50*(1-span(t,8.8,12.9));
 }else if(f.state===4||f.state===6){
  // Both attempts start alike. Ghost stops the second trace, then Flood peaks.
  load=22*span(t,2.8,4.05)+14*span(t,4.05,5.2);
  if(f.accepted){
   load+=15*span(t,6.15,7.35);
   load*=1-span(t,7.35,8.8);
  }else{
   load+=20*span(t,5.2,6.55)-6*span(t,6.55,8.8);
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
 const live=Math.max(0,connected*4-fluctuation-drift);
 const cut=lost?span(f.t,f.loss[i],f.loss[i]+.37):0;
 const hits=w.attacked&&!w.replacement&&!f.held?Math.round((1-w.health)*(6+f.level)):0;
 const busted=lost?Math.round(6+f.level+cut*(3+i*2)):Math.min(cap-live,hits);
 return {live,busted,offset:(i*11+Math.floor(step/4)*3)%cap};
}
function botState({live,busted,offset},i,j){
 const rank=(j*13+i*7)%botsPerDaemon;
 if(rank<busted)return 'busted';
 return (rank-busted+(live>=30?offset:0))%(botsPerDaemon-busted)<live?'online':'standby';
}
function botTitle(i,{live,busted}){
 return programNames[i]+' · '+live+' online, '+busted+' busted, '+(botsPerDaemon-live-busted)+' on standby';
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
  return {color:ink,status:f.t<6.55?'RALLYING':f.iceIntegrity>0?'PEAK LOAD':'COOLING'};
 }
 if(f.denied||f.alarm&&f.t>=6.55)return {color:err,status:'ISOLATED'};
 if(f.recovering)return {color:iceBlue(),status:'REBUILDING'};
 if(f.state===1&&f.t<1.3)return {color:tones().dim,status:'STANDBY'};
 const level=pct>=90?0:pct>=70?1:pct>=55?2:3;
 return {
  color:(['#57ffcf','#ffe361','#ff9b43','#ff5968'])[level],
  status:['NOMINAL','UNDER LOAD','DEGRADED','CRITICAL'][level]
 };
}
function decorate(model,generation,seed=0,clock=0) {
 const f=Object.assign({},model),t=f.t;
 f.clock=clock;
 f.generation=generation;
 f.level=Math.min(3,generation);
 f.variant=(seed+generation-1+Number(f.recovering))%3;
 // Keep daemon identities and positions stable. Rotate the damage tracks, then
 // rebuild each logical layer from its own worker when ICEbreaker takes over.
 f.damageOrder=[0,1,2].map(n=>(n+f.variant)%3);
 f.outer=f.damageOrder[2];
 f.jammer=f.outer===1?0:1;
 f.loss=f.damageOrder.map((_,i)=>lossTimes[f.damageOrder.indexOf(i)]);
 f.nodes={};
 f.nodeStates.forEach(n=>{f.nodes[n.id]=n});
 f.state=f.recovering?5:t<2.8?1:t===2.8?2:f.accepted?6:4;
 f.jamming=f.accepted&&f.turned&&t<6.15;
 f.scrubbing=f.accepted&&t>=6.15&&t<7.35;
 f.held=f.accepted&&t>=8.8;
 f.denied=!f.accepted&&!f.recovering&&t>=8.8;
 f.alarm=f.state===4&&t>=5.2;
 f.patching=f.alarm&&!f.denied&&t>=7.3;
 f.breaching=f.accepted&&t>=6.55&&!f.portOpen;
 f.tracing=f.fighting&&!f.recovering&&t<5.2;
 f.trace=0;
 if(f.fighting&&!f.recovering){
  const progress=(span(t,3.2,4.05)+span(t,4.15,5.8)+span(t,5.85,6.55))/3;
  f.trace=f.accepted?Math.min(progress,.5)*(1-span(t,6.15,7.35)):progress;
 }
 f.sec=f.recovering?t+5.6:f.accepted?t+17.6:t<2.8?t+2.6:t===2.8?(generation>1?18.8:5.4):t+4.1;
 if (f.fighting && !f.recovering) {
  f.workers=model.workers.map((worker,i)=>{
   const track=f.damageOrder.indexOf(i), damage=model.workers[track];
   const w=Object.assign({},damage,{id:worker.id,node:worker.node,entry:worker.entry,start:worker.start});
   w.pid=((generation+Number(w.replacement))*256+i+1).toString(16).toUpperCase().padStart(3,'0');
   const claim=model.nodeStates.find(n=>n.id===damage.node).claim;
   f.nodes[w.node]=Object.assign({},f.nodes[w.node],{claim});
   return w;
  });
 }
 // Most wins use the classic laugh. The four rarer finishes rotate
 // independently of which daemon absorbs the first hit.
 const roll=(seed+generation-1)%20;
 f.finale=roll<13?'laugh':roll<15?'bite':roll<17?'header':roll<19?'crew':'farewell';
 f.encore=f.accepted && t>=7.35;
 ambientScene(f,seed);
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
  title='Access denied';label='BLACK ICE  /  SEALED  '+['I','II','III'][f.level-1];paint=err;
  prefix='ice@03';text=error;note='PROXY CHAIN DISCONNECTED  /  PATCH READY';
 }else if(f.held){
  title='Access granted';label='IDENTITY VERIFIED';paint=ink;owned=true;
  prefix='runner@03';text=['session opened. welcome back.','route clean. welcome back.','trace erased. welcome back.'][f.variant];
  note='TRACE CLEARED    /    PROXIES RELEASED';
 }else if(t<2.8){
  progress=span(t,0,2.8);
  set(0,'mt:/auth','verify operator','Militech owns the credential port');
  if(t>=.92)set(.92,'mt:/auth','input locked','Wraith finds the local prompt');
  if(t>=1.48){
   set(1.48,'wraith:~','attach ghost','Ghost is watching for a trace',true);
   if(fx)paint=tint(host,ink,span(t,1.48,1.76));
  }
  if(t>=2.1)set(2.1,'runner@03','bind tty03','Leech is ready. Three proxies in place.',true);
  if(t>=2.56)note='Local input restored';
  label=owned?'DECK ATTACHED':'HOST LOCK';
 }else if(f.recovering){
  title='ICEbreaker';label='RECOVERY';progress=span(t,8.8,13.2);
  set(8.8,'breaker:~','bridge online','ICEbreaker opens a temporary connection',true);
  if(t>=9.7)set(9.7,'breaker:~','reload leech','Leech restarts as the new route forms',true);
  if(t>=10.8)set(10.8,'leech:~','spawn ghost wraith','Ghost and Wraith rejoin the deck',true);
  if(t>=11.9)set(11.9,'breaker:~','detach --clean','ICEbreaker disconnects. Stay ghost.',true);
  if(t>=12.62)set(12.62,'runner@03','bind tty03','The terminal is yours again',true);
 }else{
  title='Black ICE';label='TRACE';progress=f.trace;
  set(2.8,'runner@03',['submit credential','scan face','scan fingerprint'][methodId],'Awaiting Militech response',true);
  if(t>=3.2)set(3.2,'ice@03','trace '+f.route.hops[2].id,'Black ICE finds the exit proxy');
  if(t>=4.05)set(4.05,'ice@03','exit burned','Two hops left. '+programNames[f.outer]+' is down.');
  if(t>=5.2&&!f.accepted){
   title=error;label='CONTAINMENT';
   set(5.2,'ice@03',serviceFailed?'channel error':'reject credential','Militech is closing the route');
   if(t>=5.8)set(5.8,'ice@03','proxy burned','One proxy left. '+programNames[f.damageOrder[0]]+' holds the line.');
   if(t>=6.55)set(6.55,'ice@03','seal tty03','Last proxy burned. The deck cuts the link.');
   if(t>=7.3){title='Emergency patch';set(7.3,'deck:~','load icebreaker','Deck isolated. ICEbreaker on local power.',true);label='PATCH';progress=span(t,7.3,8.8)}
  }else if(t>=5.2){
   title='Counterattack';label='CAPTURE';progress=span(t,5.2,8.8);
   set(5.2,programNames[f.jammer].toLowerCase()+':~','jam trace',programNames[f.jammer]+' jams the trace. Two proxies still up.',true);
   if(t>=6.15)set(6.15,programNames[f.jammer].toLowerCase()+':~','restore '+programNames[f.outer].toLowerCase(),'Exit restored. '+programNames[f.outer]+' is back.',true);
   if(t>=6.55)set(6.55,'leech:~','flood relay','The ICE relay is losing integrity',true);
   if(t>=7.35)set(7.35,'runner@03','open session','Black ICE is down. The credential port opens.',true);
  }
  if(!owned||f.alarm)paint=err;
 }

 const running=!ready&&!f.denied&&!f.held;
 if(running){
  label+='  '+Math.round(100*progress)+'%';
  stamp=t-start;
  const duration=t<2.8?.16:.26;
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
function eventText(f){
 if(f.held)return ['session granted / proxies released','false trail planted / route closed','signal clear / crew extracted'][f.variant];
 if(f.state===2){
  if(f.incident==='sweep')return f.phase<.6?'Militech / routine scan':'Ghost / probe deflected';
  if(f.incident==='lag')return 'route / '+f.route.hops.find(h=>h.status==='DELAYED').name+' latency spike';
  if(f.incident==='swarm')return 'Leech / recovering lost bots';
  if(f.incident==='glitch')return 'Wraith / corporate identity borrowed';
  return f.generation>1?'fresh route / ready for retry':'waiting for operator';
 }
 if(f.state===1)return f.t<.9?'bringing monitors online':f.t<1.8?'starting '+programNames[Math.min(2,Math.floor((f.t-.9)/.29))]:'loading ICEbreaker into standby';
 if(f.recovering)return f.t<9.7?'ICEbreaker / bridging isolated deck':f.t<11.9?'rebuilding chain / '+f.hops+' hops online':'route restored / removing bridge';
 if(f.denied)return 'recovery image verified';
 if(f.patching)return 'loading emergency patch';
 if(f.accepted&&f.turned)return f.t<6.15?programNames[f.jammer]+' / trace stalled':f.t<6.55?programNames[f.outer]+' / new proxy':f.t<7.35?'Leech / ICE integrity falling':'relay offline / opening session';
 if(!f.fighting)return 'credential pending';
 const last=f.damageOrder.find(i=>f.workers[i].dead);
 return last===undefined?'exit under trace':f.route.sealed?'uplink severed / deck isolated':f.route.hops[f.hops].name+' burned / '+programNames[last]+' offline';
}
