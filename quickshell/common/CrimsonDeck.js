// Purely decorative artwork. Only the public animation frame, timing and
// branch selection enter the renderer. All user input stays in Qt Quick.
const bg='#110d14',host='#ff5360',white='#ffe9df',sub='#c7a6b0',line='#52303c',panel='#22121b',err='#ff7864';
const ink='#73d9ff',violet='#c3a0ff',display='Chakra Petch';
const mono='Share Tech Mono',pixel='Silkscreen',hand='Permanent Marker';
const mix={board:0,palette:3,deck:3,frame:0,intrusion:1,feeds:2,idle:1};
function selected(){return mix}
let fx=true,ambient=0,solo=false;
function wave(){return fx?ambient:0}
function action(key,label,content){return content}
const seq=(n,fn)=>Array.from({length:n},(_,i)=>fn(i)).join('');
const g=(x,y,s,extra='')=>'<g transform="translate('+x+' '+y+')" '+extra+'>'+s+'</g>';
const rect=(x,y,w,h,fill,stroke='none',sw=1,extra='')=>'<rect x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'" fill="'+fill+'" stroke="'+stroke+'" stroke-width="'+sw+'" '+extra+'/>';
const path=(d,c,w=1,f='none',extra='')=>'<path d="'+d+'" stroke="'+c+'" stroke-width="'+w+'" fill="'+f+'" '+extra+'/>';
const ring=(x,y,r,c,w=1,f='none',extra='')=>'<circle cx="'+x+'" cy="'+y+'" r="'+r+'" stroke="'+c+'" stroke-width="'+w+'" fill="'+f+'" '+extra+'/>';
const txt=(x,y,t,size=16,c=white,face=mono,anchor='start',space=0,extra='')=>'<text x="'+x+'" y="'+y+'" font-family="'+face+'" text-anchor="'+anchor+'" font-size="'+size+'" fill="'+c+'" letter-spacing="'+space+'" '+extra+'>'+t+'</text>';
const mid=(x,y,t,...a)=>txt(x,y,t,a[0],a[1],a[2],'middle',a[3],a[4]);
const end=(x,y,t,...a)=>txt(x,y,t,a[0],a[1],a[2],'end',a[3],a[4]);
const cut=(x,y,w,h,f,s,corner=12,weight=1)=>g(x,y,path('M0 '+corner+'L'+corner+' 0H'+w+'V'+(h-corner)+'L'+(w-corner)+' '+h+'H0Z',s,weight,f));
const cross=(x,y,c=line)=>path('M'+(x-6)+' '+y+'h12m-6 -6v12',c,1.5);
const cl=n=>'class="'+n+'"';
const bars=(x,y,w,h,c)=>g(x,y,seq(w,i=>i%7===0||i%11===1||i%5<2?rect(i,0,1,h,c):''));
const glyph=(x,y,w,c)=>g(x,y,'<g transform="scale('+w/64+')">'+path('M0 0H64V48H51V19L35 48H29L13 19V48H0ZM21 9L32 30L43 9Z','none',0,c,'fill-rule="evenodd"')+'</g>');
const stickers=[
['  ##       ##  ','  ###     ###  ','  ############ ',' ############# ','####  ####  ###','####  ####  ###','###############',' ######### ### ','  ###  #  ###  ','   #########   ','    #  #  #    '],
['     #####     ','   #########   ','  ###########  ',' ############# ',' ###  ###  ### ',' ###  ###  ### ',' ############# ',' ######  ##### ','###############','#### ##### ####',' #    ##    ## '],
['    #######    ','  ###########  ',' ############# ',' ###  ###  ### ',' ##    #    ## ',' ###  ###  ### ','  ###########  ','   ### # ###   ','    #######    ','    # # # #    '],
['      ###      ','     ###       ','    ###  ###   ','   ###  ###    ','  ###########  ',' ###########   ','      ####     ','     ###       ','    ##         ','   #           ']];
const sprite=(n,x,y,size,c)=>g(x,y,'<path fill="'+c+'" d="'+stickers[n].map((l,j)=>l.split('').map((ch,i)=>ch==='#'?'M'+(i*size)+' '+(j*size)+'h'+size+'v'+size+'h-'+size+'Z':'').join('')).join('')+'"/>');
const span=(t,a,b)=>{let v=Math.min(1,Math.max(0,(t-a)/(b-a)));return v*v*(3-2*v)};
const svgGroup=(s,attrs)=>'<g '+attrs+'>'+s+'</g>';
const fade=(s,amount)=>amount<=0?'':amount>=1?s:svgGroup(s,'opacity="'+amount+'"');
const transform=(s,t)=>svgGroup(s,'transform="'+t+'"');
const zoom=(s,x,y,scale)=>transform(s,'translate('+x+' '+y+') scale('+scale+') translate('+(-x)+' '+(-y)+')');
const launchTime=i=>.90+i*.29;
let watched=-1;
const programNames=['WRAITH','GHOST','LEECH'];
const ports=['ingress','watchdog','flood'];
const targets=['LOGIN PROMPT','TRACE SCANNER','ICE RELAY'];
const paneX=[0,474,990],paneWidth=[474,516,450];
const iceBlue=()=>selected().palette===2?'#10517c':'#76cbff';
const branchInk=i=>[ink,iceBlue(),violet][i];
const tones=()=>selected().palette===2?
 {base:'#ede7cf',shade:'#dcd9c8',rule:'#788182',dim:'#4e606a',text:'#152638'}:
 {base:'#08111d',shade:'#101f30',rule:'#355168',dim:'#93afc5',text:'#e1f4ff'};
const lossTimes=[6.55,5.8,4.05],seedTimes=[11.2,10.8,10.1];
function tag(x,y,t,c=ink,angle=-6,size=31){
 return g(x,y,'<g transform="rotate('+angle+')">'+txt(0,0,t,size,c,hand,'start',0,'stroke="'+bg+'" stroke-width="6" paint-order="stroke"')+path('M2 7q'+size*1.6+' -5 '+size*2.7+' -1l-33 5 54 -3',c,3)+'</g>',cl('tag'));
}
// The alarm starts at the rejection cue, before the last proxy goes down.
function warningInk(){return selected().palette===2?'#9b4200':'#ffb44b'}
function traceHeader(){
 const c=warningInk();
 const scan=ring(0,0,10,c,2)+path('M0 -16V-6M0 6V16M-16 0H-6M6 0H16',c,2);
 return svgGroup(cut(617,55,366,42,tint(bg,c,.08),c,10,1.6)+g(649,76,scan)+
  mid(818,84,'TRACE DETECTED',22,c,display,2.4),'id="traceWarning" role="status" aria-label="Trace detected"');
}
function alarmHeader(f,l){
 const age=f.t-5.2;
 const intensity=fx&&f.sec!=null ? .62+.38*Math.cos(age*3.4) : 1;
 const stripe=seq(7,j=>path('M'+(j*13)+' 0l-10 21',err,6));
 const marker=path('M0 -15L16 13H-16Z',err,2.4,panel)+path('M0 -6V4M0 7V10',err,3.4);
 const rail=path('M0 0v55l8 8v218l-8 8v55',err,2.6)+seq(9,i=>rect(0,83+20*i,4,10,err));
 const trim=fade(g(502,66,stripe)+g(1020,66,stripe)+g(47-l.margin,l.height/2-170,rail)+transform(g(47-l.margin,l.height/2-170,rail),'translate(1600 0) scale(-1 1)'),.44+.56*intensity);
 return svgGroup((f.sec==null&&fx?svgGroup(trim,'class="alarmTrim"'):trim)+cut(617,55,366,42,tint(bg,err,.12),err,10,1.6)+
  g(649,76,marker)+mid(818,84,'SECURITY ALARM',23,err,display,3.2),'id="alarm" role="status" aria-label="Security alarm"');
}
function tint(a,b,r){
 const v=[1,3,5].map(i=>Math.round(parseInt(a.slice(i,i+2),16)*(1-r)+parseInt(b.slice(i,i+2),16)*r));
 return '#'+v.map(n=>n.toString(16).padStart(2,'0')).join('')
}
const poly=(points,c,fill='none',w=1.6)=>path('M'+points.map(pt=>pt.map(n=>n.toFixed(2)).join(' ')).join('L')+'Z',c,w,fill);
const ell=(x,y,r,d,c,w=1,f='none')=>'<ellipse cx="'+x+'" cy="'+y+'" rx="'+r+'" ry="'+d+'" stroke="'+c+'" stroke-width="'+w+'" fill="'+f+'"/>';
const edgeFade=u=>span(u,0,.1)*(1-span(u,.9,1));
const packetPhase=(time,i)=>(time*[.46,.29,.34,.57][i]+i*.32)%1;
const hopPhase=(time,i)=>(time*.88+i*.6)%1;
function colorStage(f,i){
 const c=tint(f.fighting?err:host,branchInk(i),f.nodes[['display','policy','broker'][i]].claim);
 return watched>=0&&watched!==i?tint(c,bg,.58):c;
}
function block(f){
 const a=wave(f),shift=fx?f.trace*10+Math.sin(a*1.7)*3:0;
 let out='';
 for(let i=2;i>=0;i--){
  const w=f.workers[i],y=49*i-41+(i-1)*shift,c=colorStage(f,i);
  const x=fx?(w.dead?6*(i%2?1:-1):0)+Math.sin(a*34)*5*(1-w.health)*w.health:0;
  out+=g(x,y,path('M-122 0L0 -53L122 0V26L0 82L-122 26Z',c,2,panel)+path('M-122 0L0 54L122 0L0 -53Z',c,2,bg)
  +path('M0 54V82M-117 12L-7 61M-117 17L-7 66M-117 22L-7 71',line,1.5)
  +seq(10,j=>path('M'+(16+j*9)+' '+(53-j*4)+'v11',j<Math.round(w.health*10)?c:line,4))
  +path('M-105 17l15 7',c,4)+path('M-91 0L0 -39L91 0L0 39Z',line,1,'none','stroke-dasharray="4 4"')
  +(i===0?transform(f.accepted&&f.sec>=24.95?fade(sprite(2,2,4,5,ink),1-span(f.sec,24.95,25.25)):f.held?'':glyph(0,0,90,c),'matrix(.95 .422 -1 .44 0 -38)'):''),'data-layer="'+i+'" data-x="'+x+'"');
 }
 return out;
}
function core(m,f){
 const art=block(f);
 return g(800,332,seq(3,i=>path('M-'+(169+i*30)+' 0L0 -'+(77+i*14)+'L'+(169+i*30)+' 0L0 '+(77+i*14)+'Z',line,1,'none','stroke-dasharray="4 8"'))+art)
 +path('M683 205h-44v34M917 205h44v34M639 433v34h44M961 433v34h-44',host,2)
 +mid(800,178,f.held?'SESSION OPEN':f.tracing||f.alarm?'CORE FIREWALL':'SESSION CORE',17,f.held?ink:host,mono,2.7);
}



function conduit(d,owned,hostile,time,live=ink){
 let s=path(d,line,3);
 for(const [p,reverse,color] of [[owned,false,live],[hostile,true,err]]){
  if(p<=0)continue;
  const length=p*100,attr='pathLength="100" stroke-dasharray="'+length+' 110" stroke-dashoffset="'+(reverse?length-100:0)+'"';
  s+=path(d,color,reverse?3:2,'none',p>=.999?'':attr);
  if(fx&&p>.08){
   const progress=(time*.76%1)*(length-5);
   s+=path(d,white,4,'none','pathLength="100" stroke-dasharray="4 110" stroke-dashoffset="'+(reverse?progress-96:-progress)+'"'+(reverse?'':' data-flow="'+(length-5)+'" opacity="'+edgeFade(time*.76%1)+'"'))
  }
 }
 return s
}
// Short bursts mark an eviction or a new resident, even when both use the same route.
function burst(x,y,elapsed,c,inward,scale=1){
 if(!fx||elapsed<0||elapsed>.62)return '';
 const progress=elapsed/.62;
 const travel=inward?1-progress:progress;
 const r=(12+travel*47)*scale;
 return g(x,y,fade(ring(0,0,r,c,2)+seq(12,i=>{
   const dx=Math.cos(i*Math.PI/6),dy=Math.sin(i*Math.PI/6),d=r*(scale<1?1.12:1.15+.18*(i%3));
   return path('M'+(dx*d)+' '+(dy*d)+'l'+dx*9+' '+dy*9,c,i%2?2:3)
 }),Math.sin(progress*Math.PI)));
}
function worker(m,w,i,x,y,f){
 const c=w.dead?err:branchInk(i), name=w.id.toUpperCase();
 const detail=taskAt(f,i).detail;
 let str=m.intrusion===0?rect(0,0,275,82,panel,line)+rect(0,0,4,82,c)+txt(15,28,name+' / '+w.pid,19,white,display)+txt(15,56,detail,17,c)+sprite(i,207,21,3,c):
 runnerTool(m,w,i,f);
 if(!m.intrusion)str+=rect(10,76,250,3,line)+rect(10,76,250*(w.loading||w.op==='scan'?w.progress:w.health),3,c);
 if(w.dead){
  if(!m.intrusion)str+=fade(path('M6 4L269 77M267 4L7 77',c,2),w.destruction);
  if(fx)str+=fade(seq(5,j=>rect(-15+(j%2?1:-1)*w.destruction*42,13+12*j,290,2+(j%3),j%2?white:c)),.75*Math.sin(w.destruction*Math.PI));
 }
 const tremor=fx?Math.sin(f.t*99)*w.destruction*(1-w.destruction)*43:0;
 const r=f.state===1?span(f.t,launchTime(i),launchTime(i)+.33):fx?w.reveal:1;
 if(!r)return '';
 const rotation=m.intrusion===2?[-4,3,2][i]:0;
 const mount=transform(str,'rotate('+rotation+' 137 41)');
 const windowArt=r>=1?mount:fade(g((i===1?1:-1)*19*(1-r),0,zoom(mount,137,41,.86+.14*r)),r);
 return g(x+tremor,y,iceAction(i,fade(windowArt,w.opacity*(1-w.destruction*.10))),cl('runner'));
}
function breaker(f,x,y){
 const active=!f.accepted&&f.t>=7.3&&!f.restored;
 const p=span(f.t,7.3,8.8),b=f.departure;
 const idle=cut(0,0,275,82,panel,line)+sprite(3,17,21,4,sub)+txt(91,35,'ICEBREAKER',20,sub,display)+txt(91,59,'STANDBY',16,sub,mono,'start',3);
 if(!active){
  if(f.state!==1)return g(x,y,idle);
  const start=launchTime(3),rise=span(f.t,start,start+.35),load=span(f.t,start,start+.75);
  const staging=cut(0,0,275,82,panel,ink)+sprite(3,17,21,4,ink)+txt(91,35,'ICEBREAKER',20,ink,display)
   +txt(91,59,'LOADING  '+Math.round(load*100)+'%',16,white)+rect(10,74,254*load,2,ink);
  const finish=span(f.t,start+.61,start+.85);
  return g(x,y,fade(zoom(fade(staging,1-finish)+fade(idle,finish),138,41,.86+.14*rise),rise));
 }
 const msg=b.active?'STAY GHOST.':f.recovering?(f.t<9.7?'OPENING BUS':'RESTORING'):f.denied?'ARMED':'LOADING';
 let panelArt=cut(0,0,275,82,bg,ink,10,2)+sprite(3,14,18,4,ink)+txt(91,34,'ICEBREAKER',21,ink,display)+txt(91,59,msg,17,white,mono,'start',1.5)+rect(10,73,246*(f.recovering?span(f.t,8.8,12.5):p),3,ink);
 const scale=fx?span(p,0,.2)*(1-b.collapse):1;
 panelArt=transform(panelArt,'translate(0 41) scale(1 '+scale+') translate(0 -41)');
 if(b.collapse>0)panelArt+=fade(rect(137*b.erase,40,274*(1-b.erase),3,white)+ring(137,41,4,white,1,white),1-b.afterglow);
 return g(x,y,fade(idle,1-span(p,0,.15))+ (f.denied?action('recover','Deploy ICEbreaker',panelArt):panelArt))
}
function board(m,f,l){
 let out=seq(3,i=>cross(76-l.margin,166+i*175,sub)+cross(1524+l.margin,166+i*175,sub));
 const a=wave(f);
 
 for(let i=0;i<4;i++){
  const before=out;
  out='';
  const right=i%2, lower=i>1, px=l.cards[i],py=l.rows[i>>1], j=right?-1:1, x=l.ports[right], y=py+40;
  const w=f.workers[i],node=f.nodes[['audit','watch','sensor','eject'][i]],port=i===3;
  const captured=port?(f.alarm?span(f.t,7.3,8.8):node.claim):w.health*span(f.t,w.start+.3,w.start+.92);
  const hostile=port?0:(w.attacked&&!w.replacement?1-w.health:0);
  const color=hostile>.1?err:port?(f.patching||f.denied||captured>.1?ink:host):w.replacement||captured>.1?branchInk(i):host;
  const label=port?(f.recovering?'BACKDOOR':'EJECTION BUS'):targets[i];
  const status=port?(f.recovering?(f.t<9.7?'PATCHING':f.t<12.7?'OPEN':'MASKING'):f.patching?'LOADING':f.denied?'ARMED':'SEALED'):
    f.held?'RELEASED':w.dead?'HOST CTRL':taskAt(f,i).label;
  const u=m.board===1?800+(lower?-46:right?91:-78):800-j*(m.board===2?108:37),v=m.board===1?(lower?402:right?311:239):(lower?399:m.board===2?230:282);
  const jd=x+j*(60+l.spread*.24);
  const route='M'+(right?px:px+275)+' '+y+'H'+jd+'L'+(jd+Math.abs(y-v)*j)+' '+v+'H'+u;
  const selectedBranch=watched===i;
  if(selectedBranch)out+=fade(path(route,color,8),.19);
  out+=conduit(route,captured,hostile,a,port?ink:branchInk(i));
  out+=rect(x-13,y-13,26,26,bg,color,1.5)+path('M'+x+' '+(y-7)+'l7 7-7 7-7-7Z',color,1,color)
    +mid(x+j*9,y-38,label,15,white,mono,1)+mid(x,y+38,status,14,color,mono,1.3);
  if(node.scan>0&&node.scan<1)out+=ring(x,y,15+node.scan*15,ink);
  if(!port){
   if(selectedBranch)out+=rect(x-18,y-18,36,36,'none',color,1.5);
   out=svgGroup(fade(out,watched<0||selectedBranch?1:.48),'data-conduit="'+i+'"');
  }
  if(port||!m.intrusion)out+=txt(px,py-16,'MT–0'+(i+1)+'   /   '+['INGRESS','WATCHDOG','FLOOD','FAILSAFE'][i],14,sub,mono,'start',1.4);
  if(port)out+=breaker(f,px,py);
  else{
   out+=worker(m,w,i,px,py,f);
   if(w.dead)out+=burst(x,y,f.t-lossTimes[i],err,false,.29);
   if(w.replacement)out+=burst(x,y,f.t-(f.accepted?6.15:seedTimes[i]),branchInk(i),true,.25);
   if(!w.replacement){
    const pulse=span(f.t,w.start+.65,w.start+1.12);
    if(fx&&pulse>0&&pulse<1)out+=fade(ring(x,y,15+17*pulse,branchInk(i),2),1-pulse);
   }
  }
  out=before+fade(out,f.state===1?span(f.t,.33+i*.15,.78+i*.15):1);
 }
 out+=svgGroup(wakeCore(m,f),'id="mechanism"');
 if(f.held||(f.accepted&&f.sec>=24.95))out+=laugh(f);
 if(f.accepted)out+=burst(800,508,f.t-7.35,ink,false);
 if(f.fighting)out+=burst(800,508,f.t-3.2,err,false);
 // The three layers each correspond to a resident. Show a short, localized status on impact.
 if(f.fighting&&!f.portOpen){
   const loss=lossTimes,seed=f.accepted?[99,99,6.15]:seedTimes;
   const event=f.workers.map((w,i)=>({w,age:f.t-(w.replacement?seed[i]:loss[i])}))
      .filter(e=>(e.w.dead||e.w.replacement)&&e.age>=0&&e.age<.95).sort((a,b)=>a.age-b.age)[0];
   if(event){
    const c=event.w.dead?err:branchInk(f.workers.indexOf(event.w));
    const message=event.w.id.toUpperCase()+(event.w.dead?'  //  LOST':'  //  NEW PID '+event.w.pid);
    const opacity=fx?span(event.age,0,.09)*(1-span(event.age,.72,.95)):1;
    out+=fade(g(800,329,cut(-133,-22,266,44,bg,c,8,2)+mid(0,6,message,18,c,mono,1)),opacity);
   }
 }
 const branches=out;
 out='';
 const open=f.nodes.access.claim;
 const localReady=f.state===1&&f.t>2.56;
 const pressure=f.breaching?1-f.iceIntegrity:0;
 const assault=f.breaching&&f.iceIntegrity>0;
 const sealed=f.alarm&&f.t>=6.55;
 const portInk=sealed?err:assault?branchInk(2):f.breaching||open>.01||f.restored||f.t===2.8||localReady?ink:host;
 const status=f.portOpen?'OPEN':assault?'BREACHING':f.breaching||open?'OPENING':sealed?'SEALED':f.recovering?'RESTORING':f.fighting?'CONTESTED':f.t<2.8&&!localReady?'SEALED':'READY';
 out+=path('M800 432V471',portInk,2);
 out+=conduit('M800 471V'+((l.accessY-l.boardY)/l.boardScale+1),Math.max(open,pressure),sealed?1:0,assault?a*4:a,portInk)
   +rect(788,496,24,24,bg,portInk,2)+rect(794,502,12,12,portInk)
   +end(755,514,'CREDENTIAL PORT',16,sub,mono,1.1)+txt(845,514,status,16,portInk,mono,'start',1.1);
 if(f.fighting&&!f.portOpen){
   const grip=f.iceIntegrity,offset=24+14*pressure;
   const jaws=seq(2,i=>g(800+(i?offset:-offset),508,path(i?'M-6 -14H0V14H-6':'M6 -14H0V14H6',err,3)));
   out+=fade(jaws+ring(800,508,19+2*Math.sin(a*7),err,1.8,'none','pathLength="100" stroke-dasharray="'+(grip*10)+' '+(10-grip*10)+'"'),Math.sqrt(grip));
 }
 if(f.recovering){
  const progress=span(f.t,9,10.38)*(1-f.departure.unplug);
  const y=l.rows[1]+53;
  out+=conduit('M'+l.ports[1]+' '+y+'V537H'+l.ports[0]+'V'+y,progress,0,a);
 }

 if(m.intrusion===2&&!f.held){
  out+=fade(tag(158,353,'shhh...',ink,-11,32),f.nodes.audit.claim)+fade(tag(1220,355,'n0 l0gs',ink,3,31),f.nodes.watch.claim);
 }
 return svgGroup(branches+fade(out,f.state===1?span(f.t,-.03,.31):1),'class="board"');
}


// The switchboard and the multiplexer read the same three groups of simulated peers.
function taskAt(f,i){
 const w=f.workers[i],claim=f.nodes[w.node].claim;
 // Each row describes the runner's action against a host target.
 const task=(label,detail,progress=null,danger=false)=>({label,detail,progress,danger});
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
  if(i===0)return f.t>=7.35?task('OPENING','opening session',f.nodes.access.claim):task('HOLDING','holding prompt');
  if(i===1){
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
 const since=f.t-(lost?lossTimes[i]:boot);
 const flash=fx&&since>=0?1-span(since,.08,.88):0;
 const color=lost?err:branchInk(i);
 const status=retired?'RELEASED':lost?'LINK LOST':w.loading?'LOADING':!w.running?'STANDBY':chipped?'TRACED':connected<8?'SYNCING':w.replacement?'REJOINED':'LINKED';
 return {lost,retired,connected,chip:chipped,since,flash,color,status,bots:botsOnLink(w,i,f,connected,lost)};
}
function iceAction(i,art){
 return svgGroup(art,'data-relay="'+i+'" role="button" aria-label="Follow '+programNames[i]+'" aria-pressed="'+(watched===i)+'" tabindex="0"');
}
function frost(x,y,r,c){
 const spike=path('M0 0V-26M-8 -21L0 -13L8 -21M-4 -9L0 -5L4 -9',c,1.9);
 return g(x,y,transform(seq(6,i=>transform(spike,'rotate('+i*60+')')),'scale('+r/26+')'))
}
function runnerTool(m,w,i,f){
 const q=relay(w,i,f),a=q.color,p=tones(),active=watched===i;
 const name=m.intrusion===2?['WR41TH','GH0ST','L33CH'][i]:programNames[i];
 const header=ports[i].toUpperCase();
 const role=taskAt(f,i).detail;
 const body=active?tint(p.base,a,.10):p.base;
 const h=120;
 const rim=active||q.flash>.35?a:p.rule;
 const title=path('M0 0H153L167 14L153 28H0Z','none',0,a)
    +txt(10,20,'0'+(i+1),16,p.base,mono)+txt(40,20,header,16,p.base,mono,'start',1)
    +end(290,20,'PID '+w.pid,16,a,mono,1);
 let s=rect(5,5,310,h,bg,p.rule)+rect(0,0,310,h,body,rim,active?2.8:1.6)+rect(0,0,310,28,p.shade)+title
    +path('M0 29H310',p.rule)+path('M0 29V120H31',a,2)
    +seq(3,j=>path('M'+(178+j*7)+' 8l-6 12',a,2))
    +rect(16,42,66,64,p.shade)+path('M16 53V42H27M70 106H82V94',a,2)
    +sprite(i,19,52,4,a)
    +txt(96,58,name,19,a,pixel)
    +(q.lost||q.retired?'':end(298,57,q.bots.live+'/32',17,q.chip?err:p.text,mono,0,'data-live-count="'+i+'"'))
    +txt(96,82,role,q.lost?19:18,p.text)
    +(q.retired?txt(96,105,'✓  RELEASED',16,a,mono,'start',2):seq(8,j=>rect(96+25.5*j,94,22,9,j<q.connected?a:q.lost?p.rule:p.shade)));
 if(q.lost){
  s+=path('M22 48L78 100M22 100L78 48',err,2.4)+rect(94,90,204,17,body)+txt(95,105,'×  SIGNAL LOST',17,err,mono,'start',1.8);
  s+=fade(frost(277,75,27,iceBlue()),.83*span(q.since,0,.3));
 }
 if(active)s+=path('M295 0h15v15Z','none',0,a);
 if(q.flash)s+=fade(rect(1,29,308,90,a),q.flash*.16);
 return g(i===1?-2:-32,-21,zoom(s,i===1?0:310,60,.91));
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
function hitTest(l,localX,y){
 const x=localX-l.margin, boardY=(y-l.boardY)/l.boardScale;
 for(let i=0;i<4;i++){
  const dy=boardY-l.rows[i>>1],dx=x-l.cards[i];
  if(i===3 ? dx>=0&&dx<=275&&dy>=0&&dy<=82 : dx>=-4&&dx<=281&&dy>=-21&&dy<=89)
   return i;
 }
 const col=(x-l.deck.x)/l.deck.sx,row=(y-l.deck.y)/l.deck.sy;
 if(row>=33&&row<126&&((col>=474&&col<981)||(col>=990&&col<1275)))
  return Math.floor((row-33)/31);
 if(row>=36&&row<=94)
  return [137,236,335].findIndex(node=>Math.abs(col-node*465/474)<=42);
 return -1;
}
const tabShape='M0 0H44l10 13.5L44 27H0Z';
function numberTab(i){
 return path(tabShape,'none',0,tones().dim)+txt(10,20,'0'+(i+1),17,tones().base);
}
function wakeTabs(f,deckBox){
 return seq(3,i=>{
  const start=paneStart(i);
  if(f.t>=start)return '';
  const c=tones().dim,visible=span(f.t,-.69+.065*i,-.41+.065*i);
  const x=deckBox.x+paneX[i]*deckBox.sx,y=deckBox.y;
  const tab=numberTab(i)+fade(seq(3,j=>path('M'+(63+j*7)+' 6l-7 14',c,2)),1-span(f.t,start-.15,start));
  return g(x,y,fade(transform(tab,'scale('+deckBox.sx+' '+deckBox.sy+')'),visible),'data-launch="'+i+'"');
 });
}
function wakeCore(m,f){
 const art=core(m,f);
 if(f.state!==1||!fx||f.t>=.74)return art;
 const t=f.t,motion=span(t,-.50,.74),expand=span(t,-.28,.64);
 const y=439-107*motion;
 const radius=38+160*expand;
 const corners=seq(4,i=>transform(path('M'+(-radius)+' '+(-radius+22)+'v-22h22',host,2),'rotate('+90*i+')'));
 const glyphPlate=fade(glyph(-29,-22,58,host),1-span(t,-.27,.14));
 const seed=fade(g(800,y,corners+glyphPlate),span(t,-.61,-.32)*(1-span(t,.01,.37)));
 return seed+fade(g(0,y-332,zoom(art,800,332,.26+.74*expand)),span(t,-.23,.09));
}
function paneStart(i){return .02+.17*i}
function loom(m,f,l){
 if(m.feeds!==2)return '';
 const {rule}=tones(),now=wave(f);
 const waking=f.state===1;
 // All four leads share one rail. The taps below it belong to the three monitors.
 const deckBox=l.deck,railY=l.rail,tapHeight=deckBox.y-railY,busColor=f.held?rule:watched>=0?branchInk(watched):ink;
 const online=waking?span(f.t,.02,.4):1;
 const railPath='M'+(150-l.spread)+' '+railY+'H'+(1450+l.spread);
 const rail=path(railPath,rule,4)+fade(path(railPath,busColor,1.6),.68);
 const taps=seq(3,i=>{
  const x=deckBox.x+(paneX[i]+(paneWidth[i]-9)*.5)*deckBox.sx;
  return fade(g(x,railY,path('M0 0V'+tapHeight,busColor,1.5)+rect(-5,-5,10,10,bg,busColor,1.5)+rect(-6,tapHeight-4,12,4,busColor)),waking?span(f.t,paneStart(i),paneStart(i)+.29):1);
 });
 let wires=svgGroup(fade(rail,online)+taps,'id="sharedBus"');
 for(let i=0;i<4;i++){
  const arrive=launchTime(i),depart=paneStart(i)+.31;
  const travel=waking?span(f.t,depart,arrive):1;
  if(!travel)continue;
  const spare=i===3;
  const q=spare?null:relay(f.workers[i],i,f);
  const armed=spare&&!f.accepted&&f.t>=7.3&&!f.restored;
  const staging=spare&&waking&&f.t<arrive+.85;
  const c=spare?(armed||staging?ink:sub):q.color;
  const dir=i%2?-1:1;
  const lane=[94,1506,126,1474][i]-dir*l.margin;
  const sx=l.cards[i]+[-4,280,-4,275][i],sy=l.boardY+l.boardScale*(l.rows[i>>1]+40);
  const dx=[150,1450,209,1391][i]-dir*l.spread;
  const points='M'+dx+' '+railY+(i<2?'':'l'+(-dir*12)+' -12')+'H'+(lane+dir*11)+'l'+(-dir*11)+' -11V'+(sy+16)+'l'+(dir*16)+' -16H'+sx;
  const lead=spare?(armed||staging?1:0):q.connected/8;
  const chosen=!spare&&watched===i;
  const opacity=chosen ? .98 : watched>=0&&!armed ? .17 : .54;
  const transit=travel<1;
  const dash='pathLength="100" stroke-dasharray="'+travel*100+' 100"';
  // A narrow knockout at a crossing keeps the two traces visually distinct.
  let s=path(points,bg,6,'none',dash);
  s+=transit?path(points,c,2,'none',dash):
   path(points,rule,1.3,'none','stroke-dasharray="4 5"')+fade(path(points,c,chosen?2:1.55),opacity*lead);
  if(fx&&(transit||lead||(q&&q.flash))){
   const pos=transit?travel:(q&&q.flash)?span(q.since,0,.72):packetPhase(now,i);
   const at=(q&&q.lost)?1-pos:pos;
   s+=path(points,c,transit?5:chosen||(q&&q.flash)?4:2.7,'none','pathLength="100" stroke-dasharray="3 100" stroke-dashoffset="'+(-97*at)+'"'+(transit||(q&&q.flash)?'':' data-packet="'+i+'" opacity="'+edgeFade(at)+'"'));
  }
  wires+=svgGroup(s+rect(dx-4,railY-4,8,8,c)+(transit?'':rect(sx-3,sy-4,6,8,c)),'data-lane="'+i+'"');
 }
 return wires;
}

const messages=[
 [2.62,0,'deck','01 / starting ingress'],
 [2.85,1,'deck','02 / starting watchdog'],
 [3.08,2,'deck','03 / starting flood'],
 [3.7,0,'wraith','login prompt found'],
 [4.04,1,'ghost','trace scanner linked'],
 [4.38,-1,'deck','loading ICEbreaker into standby'],
 [4.93,0,'wraith','three proxy hops up'],
 [5.13,2,'leech','flood armed / waiting for ICE'],
 [5.4,-1,'tty03','waiting for operator'],
 [6.9,-1,'auth','credential pending'],
 [7.3,-1,'ice','outer proxy under trace'],
 [8.15,2,'leech','outer hop burned / bots dropping'],
 [8.68,1,'ghost','trace closing on second hop'],
 [9.3,-1,'auth','credential rejected'],
 [9.9,1,'ghost','second hop burned / last proxy standing'],
 [10.65,0,'wraith','last proxy burned / link cut'],
 [11.4,-1,'patch','icebreaker loading'],
 [12.9,-1,'patch','recovery image verified'],
 [14.4,-1,'patch','rebuilding chain'],
 [15.3,-1,'bus','return channel open'],
 [15.7,2,'leech','P06 online / Leech rearms the flood'],
 [16.4,1,'ghost','P05 online / Ghost watches for ICE'],
 [16.8,0,'wraith','P04 online / Wraith reclaims the prompt'],
 [17.5,-1,'deck','fresh route / bots rejoining'],
 [18.15,-1,'patch','icebreaker detached'],
 [18.8,-1,'tty03','ready for retry'],
 [20.4,-1,'auth','credential pending'],
 [20.8,-1,'ice','outer proxy under trace'],
 [21.65,2,'leech','outer hop burned / bots dropping'],
 [22.3,1,'ghost','fighting the trace'],
 [22.8,1,'ghost','trace stalled / two proxies left'],
 [23.75,2,'leech','new proxy / flood reloading'],
 [24.15,2,'leech','ICE integrity falling'],
 [24.95,-1,'ice','relay offline'],
 [25.6,0,'wraith','trace clearing'],
 [26.4,-1,'auth','session granted / proxies released'],
 [27.08,-1,'deck','disconnected']
];
// Each branch represents one fictional proxy and its group of bots.
// All readings are derived from the animation frame, including after a seek.
function deckTime(f){return f.sec}
function proxyNumber(w,i){
 return 'P'+String(((parseInt(w.pid,16)>>8)-1)*3+i+1).padStart(2,'0');
}
function routePanel(f,links,p,hops){
 const active=links[2].connected?2:links[1].connected?1:links[0].connected?0:-1;
 const chase=f.fighting&&!f.recovering&&!f.held&&!(f.accepted&&f.turned);
 const cutOff=chase&&!hops,blocked=f.jamming||f.scrubbing;
 const safe=f.held||cutOff||blocked||links[0].connected;
 const time=wave(f);
 let art=path('M44 65H434',p.rule,2,'none','stroke-dasharray="4 5"');
 const nodes=[39,137,236,335,434];
 for(let i=0;i<4;i++){
   const x=nodes[i]+24,dx=nodes[i+1]-nodes[i]-48;
   const good=hops>0&&(i===0||links[i-1].connected)&&(i===3||links[i].connected);
   if(cutOff&&i===0){
    art+=rect(71,54,39,22,p.base)+path('M82 57l16 16M82 73l16-16',err,2.4);
    continue;
   }
   const reverse=chase&&!cutOff&&i>active;
   const c=reverse?err:good?ink:p.rule;
   if(good||reverse){
    art+=path('M'+x+' 65h'+dx,c,1.8);
    const pos=fx?hopPhase(time,i):.5;
    art+=g(x+dx*(reverse?1-pos:pos),65,path(reverse?'M4 -5L-2 0L4 5':'M-4 -5L2 0L-4 5',c,3),reverse?'':'data-hop="'+x+' '+dx+' '+i+'" opacity="'+edgeFade(pos)+'"');
   }
 }
 // The shield stays on our side of the break, even if all hops burn.
 const shield=safe?ink:p.dim;
 art+=cut(6,49,65,32,p.shade,shield,6)+path('M13 59l7-3 7 3v6q0 6-7 10-7-4-7-10Z',shield,1.8)
   +mid(48,71,'YOU',16,p.text)+cut(406,49,56,32,p.shade,host,6)+mid(434,71,'MT',17,host);
 art+=links.map((q,i)=>{
   const w=f.workers[i],x=nodes[i+1],burn=q.lost,col=burn?err:q.connected?q.color:p.dim;
   const label=proxyNumber(w,i),atRisk=chase&&i===active;
   let node=rect(-42,-30,84,60,'transparent')+cut(-27,-17,54,34,burn?tint(p.base,err,.18):p.shade,col,7,2);
   node+=mid(0,6,label,17,col);
   if(burn)node+=path('M-25 16L26 -16',err,2.4);
   if(i===watched||atRisk)node+=path('M-33 -12v-11h11M22 -23h11v11M-33 12v11h11M22 23h11v-11',atRisk?err:col,2);
   if(atRisk)node+=fade(ring(0,0,29+(time%1)*9,err,1.6),.85-time%1);
   return g(x,65,iceAction(i,node));
 }).join('');
 const current=hops?proxyNumber(f.workers[active],active):'';
 const msg=f.held?'route released':f.recovering?(hops===3?'new route masked':'rebuilding route'):
   cutOff?'link cut / identity safe':chase?'ICE tracing '+current:
   f.jamming?'Ghost jammed ICE':f.scrubbing?'erasing trail':f.accepted&&f.turned?'trail erased':
   hops===3?'identity masked':'linking proxies';
 const hint=cutOff?'TRACE CUT':chase||f.scrubbing?'TRACE '+Math.round(100*f.trace)+'%':f.jamming?'STALLED':
   f.held?'CLEAN':f.recovering&&hops<3?'REROUTING':hops===3?'NO TRACE':'STAGING';
 const color=cutOff||blocked||f.held?ink:chase?err:p.dim;
 return art+txt(13,116,'>',19,color)+txt(35,116,msg,18,chase&&!cutOff?err:p.text)
   +end(460,116,hint,17,color,mono,1);
}
function attackPanel(f,links,p){
 return links.map((q,i)=>{
   const task=taskAt(f,i),on=watched===i,waiting=task.label==='WAITING';
   const col=waiting?p.dim:task.danger?err:branchInk(i);
   const y=33+i*31,dir=task.danger?-1:1;
   const shaft=q.lost?path('M-16 0H-7M7 0H16M-4 -5L4 5M-4 5L4 -5',col,2):
     path('M-16 0H13M6 -6L13 0L6 6',col,2.1);
   const arrow=g(141,14,transform(shaft,'scale('+dir+' 1)'));
   const meter=task.progress===null?'':rect(362,24,140,2,p.rule)+rect(362,24,140*task.progress,2,col);
   const stripe=on?rect(1,0,514,29,tint(p.base,col,.18)):rect(1,0,514,29,'transparent');
   const chip=rect(362,2,140,23,tint(p.base,col,task.danger?.19:.10));
   let row=stripe+txt(13,20,'0'+(i+1),16,col)+txt(49,20,programNames[i],18,col,mono,'start',.7)
     +arrow+txt(172,20,targets[i],18,waiting?p.dim:p.text)+chip+mid(432,20,task.label,16,col,mono,1)+meter;
   if(q.flash)row+=fade(rect(1,0,514,29,col),q.flash*.22);
   return g(0,y,iceAction(i,row));
 }).join('');
}
// The proxies carry traffic. Losing a route puts its peers on standby.
// Capacity tracks the extra load during each encounter, even while disconnected.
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
 const clock=fx?Math.floor(wave(f)*4)/4:0;
 const sway=fx?2-1.4*Math.cos(3.1*clock)-.9*Math.cos(5.3*clock):0;
 return Math.max(40,Math.min(100,Math.round(100-load-sway)));
}
// The eight link bars on a daemon each cover four simulated bots.
// A stable permutation scatters the losses and makes seeking reproducible.
const botsPerDaemon=32;
function botsOnLink(w,i,f,connected,lost){
 const cap=botsPerDaemon,clock=wave(f);
 const step=Math.floor(clock*1.35);
 const fluctuation=fx&&connected===8?Math.floor(1.35*(1+Math.sin(step*2.33+i*7.9))):0;
 const live=Math.max(0,connected*4-fluctuation);
 const cut=lost?span(f.t,lossTimes[i],lossTimes[i]+.37):0;
 const hits=w.attacked&&!w.replacement&&!f.held?Math.round((1-w.health)*7):0;
 const busted=lost?Math.round(7+cut*(3+i*2)):Math.min(cap-live,hits);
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
 if(f.accepted&&f.turned&&pct<70){
  return {color:ink,status:f.t<6.55?'RALLYING':f.iceIntegrity>0?'PEAK LOAD':'COOLING'};
 }
 if(f.denied||f.alarm&&f.t>=6.55)return {color:err,status:'ISOLATED'};
 if(f.recovering)return {color:iceBlue(),status:'REBUILDING'};
 if(f.state===1&&f.t<1.3)return {color:tones().dim,status:'STANDBY'};
 const level=pct>=90?0:pct>=70?1:pct>=55?2:3;
 return {
  color:(selected().palette===2?['#006450','#765600','#9b4200','#a01e28']:['#57ffcf','#ffe361','#ff9b43','#ff5968'])[level],
  status:['NOMINAL','UNDER LOAD','DEGRADED','CRITICAL'][level]
 };
}
function botnetPanel(f,links,p){
 const matrix=links.map((q,i)=>{
  const y=33+31*i,c=ink;
  const cells=seq(botsPerDaemon,j=>{
   const x=42+10.6*(j%16)+4*Math.floor((j%16)/4),row=4+12*Math.floor(j/16);
   const state=botState(q.bots,i,j);
   const mark=state==='busted'?path('M'+x+' '+row+'l8 8m-8 0l8-8',err,2.1):
     rect(x,row,8,8,state==='online'?c:p.rule);
   return svgGroup(mark,'data-bot="'+state+'"');
  });
  const title=botTitle(i,q.bots),live=q.bots.live;
  const color=q.lost?err:watched===i?c:p.dim;
  const strip=rect(1,0,289,29,watched===i?tint(p.base,c,.18):'transparent');
  const label=end(283,20,poolCount(q),16,q.lost?err:p.text,mono,0,'data-pool-count=""');
  return g(0,y,iceAction(i,'<title>'+title+'</title>'+strip+txt(11,20,'0'+(i+1),16,color)+cells+label),
   'data-bot-row="'+i+'" data-live="'+live+'"');
 }).join('');
 const pct=botnetHealth(f),{color,status}=healthStyle(pct,f);

 return matrix+path('M293 34V122',p.rule)+
   mid(372,47,'CPU FREE',16,p.dim,mono,2)+
   svgGroup(mid(372,93,pct+'%',51,color,mono)+mid(372,118,status,15,color,mono,1),
     'id="botnetHealth" role="img" aria-label="Free CPU capacity '+pct+'%, '+status.toLowerCase()+'"');
}
function fullDeck(m,f,deckBox){
 const deckTransform='translate('+deckBox.x+' '+deckBox.y+') scale('+deckBox.sx+' '+deckBox.sy+')';
 const sec=deckTime(f),p=tones(),links=f.workers.map((w,i)=>relay(w,i,f));
 const total=links.reduce((n,q)=>n+q.connected,0),hops=links.filter(q=>q.connected).length;
 const freeze=!hops&&f.fighting&&!f.recovering&&!f.accepted;
 const chasing=f.fighting&&!f.recovering&&!(f.accepted&&f.turned);
 const accent=freeze?err:ink;
 const names=['~/proxy/chain','~/mt/login','~/botnet'];
 const tail=[f.held?'RELEASED':hops+' / 3 HOPS',f.fighting?'ICE '+Math.round(100*f.iceIntegrity)+'%':f.state===1&&f.t<2.42?'LINKING':'ICE DORMANT',botCount(f,links.reduce((n,q)=>n+q.bots.live,0),links.reduce((n,q)=>n+q.bots.busted,0))];
 const panes=[routePanel(f,links,p,hops),attackPanel(f,links,p),botnetPanel(f,links,p)];
 let s=panes.map((art,i)=>{
  const w=paneWidth[i],x=paneX[i],c=tones().text;
  const start=paneStart(i);
  const open=f.state===1?span(f.t,start,start+.51):1;
  if(!open)return '';
  const tab=numberTab(i);
  const width=54+(w-54)*span(open,0,.78),height=27+103*span(open,.19,.92);
  const frame=rect(0,0,width,height,p.base,p.rule,1.5)+rect(1,0,width-2,27,p.shade);
  const ice=i===1&&f.fighting;
  const tone=ice?(f.iceIntegrity<=0?ink:f.iceIntegrity<1?warningInk():err):freeze&&i===0?err:p.text;
  const meter=ice?rect(w-228,10,113,7,p.rule)+rect(w-228,10,113*f.iceIntegrity,7,tone):'';
  const header=txt(65,20,names[i],18,c,mono,'start',.6)+meter+
    end(w-13,19,tail[i],17,tone,mono,0,i===2?'id="botCount"':'');
  const reveal=frame+fade(header,span(open,.75,.93))+fade(art,span(open,.88,1));
  return g(x,0,transform(reveal,'scale('+((w-9)/w)+' .96)')+tab,'data-monitor="'+i+'"');
 }).join('');
 const event=messages.filter(([s])=>s<=sec&&!(solo&&s>6.9&&s<20.4)).pop();
 const [stamp,idx,name,msg]=event||[0,-1,'deck','standby'];
 const label=f.held?'CLEAR':f.recovering?'REBUILD':f.denied?'PATCH ARMED':freeze?'OFFLINE':chasing?'TRACE':f.accepted&&f.turned?'PUSH':total===24?'MASKED':'LINKING';
 const bottom=rect(0,130,1440,28,p.shade)+path('M0 130H182l14 14-14 14H0Z','none',0,accent)
   +txt(15,150,'runner@node03',18,p.base)+txt(218,150,'['+stamp.toFixed(2).padStart(5,'0')+']',17,p.dim)
   +txt(309,150,name,18,idx>=0?branchInk(idx):name==='ice'?err:p.dim)+txt(406,150,msg,18,p.text)
   +(watched>=0?end(1228,150,watchText(f,watched,links[watched]),17,links[watched].color,mono,0,'id="watchStatus"'):
     end(1228,150,'T+'+sec.toFixed(1).padStart(4,'0'),17,p.dim))
   +(f.denied?path('M1265 132H1438V156H1265l-12-12Z',ink,1.5)+mid(1345,150,label,17,ink,mono,1.4):path('M1264 130H1440V158H1264l-14-14Z','none',0,chasing?err:iceBlue())+
   mid(1345,150,label,17,p.base,mono,1.7));
 s+=fade(bottom,f.state===1?span(f.t,.86,1.18):1);
 return svgGroup(s,'id="deckActivity" transform="'+deckTransform+'"');
}
function laugh(f){
 // Lift the emblem off the top plate, then articulate the jaw in three uneven beats.
 const time=f.sec==null?1.85:f.sec-24.95;
 const rise=fx?span(time,0,.42):1;
 const pulses=[[.32,.68],[.7,1.02],[1.04,1.60]];
 const beats=pulses.map(([a,b])=>fx?Math.sin(Math.PI*span(time,a,b)):0);
 const jaw=Math.max(...beats);
 const lit=jaw>.48;
 const eye=lit?'M-28 -13l15 -5 5 10M8 -8l5 -10 15 5':'M-29 -16l19 5v8h-17ZM29 -16l-19 5v8h17Z';
 const face=path('M-34 -24L-19 -37H19L34 -24V1L25 12H17V20H-17V12H-25L-34 1Z',bg,4,ink)
  +path(eye,bg,lit?6:1,lit?'none':bg)
  +path('M0 -4l5 10H-5Z',bg,1,bg)
  +seq(5,i=>rect(-16+7*i,16,5,7,ink))
  +g(0,10*jaw,path('M-22 20v10l7 6H15l7-6V20H14v7H-14V20Z',bg,3,ink)+seq(5,i=>rect(-16+i*7,24,5,6,ink)));
 const sparks=beats.map((v,i)=>fade(g((i===1?-82:56)+(i===1?-14:14)*v,-20-20*v,transform(txt(0,0,'HA!',24,ink,hand),'rotate('+(i===1?-18:16)+')')),v)).join('');
 return fade(g(800,291-44*rise-7*jaw,transform(face,'rotate('+(jaw*7-3)+') scale('+(.55+.55*rise)+')')+sparks),rise);
}

function decorate(model,generation) {
 const f=Object.assign({},model),t=f.t;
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
 return f;
}
function render(f,seconds,animated,watch,generation,l){
 fx=animated;
 ambient=seconds;
 watched=watch;
 solo=generation===1&&f.accepted;
 const gates=f.state===1?span(f.t,0,.32):1;
 const boardTransform='translate(0 '+l.boardY+') scale(1 '+l.boardScale+')';
 const top=fade(transform(board(mix,f,l),boardTransform),gates)+loom(mix,f,l);
 const tabs=f.state===1?wakeTabs(f,l.deck):'';
 const alarm=f.alarm?alarmHeader(f,l):f.tracing?traceHeader():'';
 const content=g(l.margin,0,alarm+top+fullDeck(mix,f,l.deck)+tabs);
 return 'data:image/svg+xml;charset=utf-8,'+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="'+l.width+'" height="'+l.height+'" viewBox="0 0 '+l.width+' '+l.height+'">'+content+'</svg>');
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
  title='Access denied';label='BLACK ICE  /  SEALED';paint=err;
  prefix='ice@03';text=error;note='PROXY CHAIN DISCONNECTED  /  PATCH READY';
 }else if(f.held){
  title='Access granted';label='IDENTITY VERIFIED';paint=ink;owned=true;
  prefix='runner@03';text='session opened. welcome back.';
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
  set(8.8,'breaker:~','rebuild chain','ICEbreaker starts a fresh proxy chain',true);
  if(t>=9.7)set(9.7,'breaker:~','reload leech','Leech returns on a fresh proxy',true);
  if(t>=10.8)set(10.8,'leech:~','spawn ghost wraith','Ghost and Wraith rejoin the deck',true);
  if(t>=11.9)set(11.9,'breaker:~','detach --clean','ICEbreaker disconnects. Stay ghost.',true);
  if(t>=12.62)set(12.62,'runner@03','bind tty03','The terminal is yours again',true);
 }else{
  title='Black ICE';label='TRACE';progress=f.trace;
  set(2.8,'runner@03',['submit credential','scan face','scan fingerprint'][methodId],'Awaiting Militech response',true);
  if(t>=3.2)set(3.2,'ice@03','trace '+proxyNumber(f.workers[2],2),'Black ICE finds the outer proxy');
  if(t>=4.05)set(4.05,'ice@03','proxy burned','Leech is down. Two proxies left.');
  if(t>=5.2&&!f.accepted){
   title=error;label='CONTAINMENT';
   set(5.2,'ice@03',serviceFailed?'channel error':'reject credential','Militech is closing the route');
   if(t>=5.8)set(5.8,'ice@03','proxy burned','One proxy left. Wraith holds the line.');
   if(t>=6.55)set(6.55,'ice@03','seal tty03','Last proxy burned. The deck cuts the link.');
   if(t>=7.3){title='Emergency patch';set(7.3,'deck:~','load icebreaker','Routing ICEbreaker through the ejection bus',true);label='PATCH';progress=span(t,7.3,8.8)}
  }else if(t>=5.2){
   title='Counterattack';label='CAPTURE';progress=span(t,5.2,8.8);
   set(5.2,'ghost:~','jam trace','Ghost jams the trace. Two proxies still up.',true);
   if(t>=6.15)set(6.15,'ghost:~','restore leech','New proxy online. Leech is back.',true);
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
