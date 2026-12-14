/* Peba Race online beta. Shared Firebase, free-race mode. */
(()=>{
'use strict';
const el=id=>document.getElementById(id), status=msg=>{el('onlineStatus').textContent=msg};
const cfg={apiKey:'',authDomain:'peba-chess.firebaseapp.com',databaseURL:'https://peba-chess-default-rtdb.firebaseio.com',projectId:'peba-chess',appId:'1:548281302246:web:f724b9d6c375bca38d4f27'};
const root='pebaRaceV1', keysList=['left','right','gas','brake','gun','mis','mine','turbo','special'];
let sdk,db,auth,uid,roomId='',roomData=null,unsubs=[],disconnects=[],inputClock=0,snapshotClock=0,heartbeat=0,writing=false,sending=false,connected=false,lastSnapshotAt=0,firstFinish=null,ending=false,joining=false,lastSeq=-1,sequence=0,roomEpoch=0,targets=[],currentRoomMeta=null,stopping=false,joinedRace=false,offlineSince=0;
const N=window.raceNet={active:false,isHost:false,starting:false,drivers:[],hostControls, tick};
const onlineResultMenu=menu;
const store=(k,v)=>{try{localStorage.setItem(k,v)}catch(_){}};
const read=k=>{try{return localStorage.getItem(k)||''}catch(_){return ''}};
const btn=(label,action)=>{let b=document.createElement('button');b.textContent=label;b.onclick=()=>run(action);return b};
function run(fn){if(joining)return;joining=true;Promise.resolve().then(fn).catch(e=>status(e?.message||String(e))).finally(()=>joining=false)}
function ref(path){return sdk.ref(db,root+'/'+path)}
function rr(path=''){return ref('rooms/'+roomId+(path?'/'+path:''))}
function watch(path,fn){let epoch=roomEpoch;let u=sdk.onValue(rr(path),snap=>{if(epoch===roomEpoch)fn(snap.val())},e=>{if(epoch===roomEpoch){status(e.message);if(N.active)abortRace('Conexão da sala indisponível.')}});unsubs.push(u)}
function cleanupWatch(){for(let f of unsubs.splice(0))try{f()}catch(_){}}
async function init(){
 if(db&&uid)return;
 let apiKey=el('onlineApiKey').value.trim()||read('pebaRace.firebaseKey');
 if(!apiKey)throw Error('Informe a Web API Key do projeto Firebase peba-chess na configuração do primeiro acesso.');
 status('Conectando ao Firebase…');
 const base='https://www.gstatic.com/firebasejs/10.12.5/';
 const [appMod,authMod,dbMod]=await Promise.all([import(base+'firebase-app.js'),import(base+'firebase-auth.js'),import(base+'firebase-database.js')]);
 sdk=dbMod;
 let app=appMod.getApps().find(a=>a.name==='[DEFAULT]')||appMod.initializeApp({...cfg,apiKey});
 auth=authMod.getAuth(app);await auth.authStateReady();
 if(!auth.currentUser)await authMod.signInAnonymously(auth);
 uid=auth.currentUser.uid;db=sdk.getDatabase(app);store('pebaRace.firebaseKey',apiKey);
 sdk.onValue(sdk.ref(db,'.info/connected'),snap=>{connected=snap.val()===true;offlineSince=connected?0:performance.now()});
}
function identity(){let name=el('onlineName').value.trim().slice(0,24);if(!name)throw Error('Informe seu apelido.');store('pebaRace.name',name);return {name,car:Number(el('onlineCar').value)}}
function showPanel(){el('onlinePanel').style.display='flex';el('onlineSetup').hidden=false;el('onlineRooms').replaceChildren();el('onlinePlayers').replaceChildren();el('onlineStart').hidden=true;el('onlineInvite').hidden=true;status('Crie uma sala ou entre por convite.')}
function showLobby(){el('onlineSetup').hidden=true;el('onlineRooms').replaceChildren();el('onlineInvite').hidden=false;el('onlineStart').hidden=!N.isHost;status('Sala '+roomId+'\nAguardando o host.')}
function parseCode(v){let input=v.trim();try{input=new URL(input).searchParams.get('room')||input}catch(_){}if(!/^[0-9a-f-]{36}$/i.test(input))throw Error('Código de sala inválido.');return input.toLowerCase()}
async function registerDisconnect(r){let d=sdk.onDisconnect(r);await d.remove();disconnects.push(d)}
async function create(){
 const who=identity();await init();if(roomId)await leave(false);
 roomId=crypto.randomUUID();roomEpoch++;N.isHost=true;
 let meta={host:uid,name:who.name,status:'lobby',track:Number(el('onlineTrack').value),public:el('onlinePublic').checked,expiresAt:Date.now()+30*60*1000};
 try{await sdk.set(rr('meta'),meta);if(meta.public){await sdk.set(ref('lobbies/'+roomId),{name:who.name,track:meta.track,expiresAt:meta.expiresAt});await registerDisconnect(ref('lobbies/'+roomId))}await registerDisconnect(rr());await sdk.set(rr('requests/'+uid),{...who,at:sdk.serverTimestamp()});showLobby();subscribeLobby()}catch(e){await leave(false);throw e}
}
async function join(v){
 const who=identity();await init();if(roomId)await leave(false);roomId=parseCode(v);roomEpoch++;
 try{let meta=(await sdk.get(rr('meta'))).val();if(!meta||meta.expiresAt<=Date.now())throw Error('Sala inexistente ou expirada.');N.isHost=meta.host===uid;
 if(meta.status!=='lobby'&&!Object.prototype.hasOwnProperty.call(meta.roster||{},uid))throw Error('A corrida já começou ou a sala está cheia.');
 if(meta.status==='lobby'){await sdk.set(rr('requests/'+uid),{...who,at:sdk.serverTimestamp()});await registerDisconnect(rr('requests/'+uid))}
 showLobby();subscribeLobby()}catch(e){await leave(false);throw e}
}
async function listRooms(){
 await init();let snap=await sdk.get(sdk.query(ref('lobbies'),sdk.orderByChild('expiresAt'),sdk.limitToLast(50)));let box=el('onlineRooms');box.replaceChildren();
 let entries=Object.entries(snap.val()||{}).filter(([,v])=>v.expiresAt>Date.now());for(let [id,v] of entries)box.append(btn(v.name+' · '+(tracks[v.track]?.name||'RALLY'),()=>join(id)));
 status(entries.length?entries.length+' salas disponíveis.':'Nenhuma sala pública disponível.');
}
function subscribeLobby(){
 watch('meta',meta=>{
  if(!meta){abortRace('O host encerrou a sala.');return}currentRoomMeta=meta;
  if(meta.status==='racing'||meta.status==='finished'){if(!N.isHost&&!N.active&&!stopping&&!joinedRace){let i=meta.roster?.[uid];if(!Number.isInteger(i)){status('Sala cheia. Você não foi incluído na corrida.');return}startGuest(meta,i).catch(e=>abortRace(e.message))}}
 });
 watch('requests',req=>{roomData=req||{};renderLobby()});
}
function renderLobby(){
 if(!roomId)return;let box=el('onlinePlayers');box.replaceChildren();let ordered=Object.entries(roomData||{}).sort((a,b)=>a[0]===currentRoomMeta?.host?-1:b[0]===currentRoomMeta?.host?1:(a[1].at||0)-(b[1].at||0)||a[0].localeCompare(b[0]));
 for(let [i,[id,p]] of ordered.entries()){let line=document.createElement('div');line.textContent=(i<6?'● ':'○ ')+p.name+' — '+(defs[p.car]?.name||'VESPER')+(id===currentRoomMeta?.host?' · HOST':i>=6?' · FILA':'');box.append(line)}
 for(let i=Math.min(ordered.length,6);i<6;i++){let line=document.createElement('div');line.textContent='BOT '+(i+1)+' · automático';box.append(line)}
}
async function startHost(){
 if(!N.isHost||!roomId||currentRoomMeta?.status!=='lobby')throw Error('Somente o host pode iniciar a corrida.');
 let req=(await sdk.get(rr('requests'))).val()||{};if(!req[uid])throw Error('Host sem inscrição.');
 let others=Object.entries(req).filter(([id])=>id!==uid).sort((a,b)=>(a[1].at||0)-(b[1].at||0)||a[0].localeCompare(b[0])).slice(0,5);
 N.drivers=[[uid,req[uid]],...others].map(([id,p])=>({uid:id,name:String(p.name).slice(0,24),car:cl(Number(p.car)||0,0,2)}));
 let roster=Object.fromEntries(N.drivers.map((p,i)=>[p.uid,i]));
 if(currentRoomMeta.public)await sdk.remove(ref('lobbies/'+roomId));
 await sdk.update(rr('meta'),{status:'racing',roster});
 selected=currentRoomMeta.track;build();N.active=true;N.starting=true;joinedRace=true;firstFinish=null;ending=false;sequence=0;inputClock=snapshotClock=0;remote.clear();
 try{start(N.drivers[0].car)}finally{N.starting=false}
 el('onlinePanel').style.display='none';showRaceBadge('ONLINE · HOST');watchInputs();sendSnapshot(false);
}
const remote=new Map();
function watchInputs(){let epoch=roomEpoch;const p=rr('inputs');for(let fn of [sdk.onChildAdded,sdk.onChildChanged])unsubs.push(fn(p,s=>{if(epoch===roomEpoch)remote.set(s.key,{bits:Number(s.val())&511,at:performance.now()})}));unsubs.push(sdk.onChildRemoved(p,s=>remote.delete(s.key)))}
function hostControls(id){if(!N.active||!N.isHost||!id)return null;let data=remote.get(id);if(!data||performance.now()-data.at>1600)return null;return Object.fromEntries(keysList.map((k,i)=>[k,Boolean(data.bits&(1<<i))]))}
function showRaceBadge(t){el('onlineBadge').textContent=t;el('onlineBadge').style.display='block';el('onlineQuit').style.display='block'}
function hideRaceBadge(){el('onlineBadge').style.display=el('onlineQuit').style.display='none'}
async function startGuest(meta,i){
 if(N.active||joinedRace)return;joinedRace=true;N.active=true;N.isHost=false;ending=false;lastSeq=-1;lastSnapshotAt=performance.now();targets=[];selected=meta.track;build();clearControls();audioInit();cars=[];player=null;state='menu';el('menu').style.display='none';el('result').style.display='none';el('onlinePanel').style.display='none';showRaceBadge('ONLINE · CONECTANDO');
 if(meta.status==='racing')await registerDisconnect(rr('inputs/'+uid));watch('snapshot',v=>acceptSnapshot(v,i));
}
function pack(){
 return JSON.stringify({v:1,n:++sequence,t:Math.round(time*1000)/1000,c:count,done:ending,
 cars:cars.map(c=>[c.d.id,c.name,Math.round(c.x*10)/10,Math.round(c.y*10)/10,Math.round(c.a*1000)/1000,Math.round(c.v),Math.round(c.hp),c.lives,c.dead,c.place,Math.round(c.progress),c.gun,c.mis,c.mines,c.special,c.shield,c.engine,c.turbo,c.boost,c.finishTime,c.kills,c.oil]),
 oil,pickups,shots:shots.map(s=>[s.x,s.y,s.a,s.type]),mines:mines.map(m=>[m.x,m.y]),fx:fx.slice(-60).map(p=>[p.x,p.y,p.t])})
}
async function sendSnapshot(final){
 if(sending&&!final||!roomId)return;if(!connected){if(final)throw Error('Host desconectado antes de concluir a corrida.');return;}
 let epoch=roomEpoch,p=rr('snapshot'),payload=pack();if(payload.length>48000){abortRace('Estado da corrida excedeu o limite.');return}
 sending=true;try{await sdk.set(p,payload)}catch(e){if(final)throw e;if(epoch===roomEpoch&&!stopping)abortRace('Falha na sincronização: '+e.message)}finally{if(epoch===roomEpoch)sending=false}
}
function acceptSnapshot(raw,i){
 if(!raw||N.isHost||!N.active)return;let p;try{p=JSON.parse(raw)}catch(_){return}
 if(p.v!==1||!Number.isInteger(p.n)||p.n<=lastSeq||!Array.isArray(p.cars)||p.cars.length!==6)return;
 lastSeq=p.n;lastSnapshotAt=performance.now();time=p.t;count=p.c;oil=p.oil||[];pickups=p.pickups||[];
 const next=p.cars.map((a,j)=>{let old=cars[j],d=tune(defs.find(d=>d.id===a[0])||defs[0],{});targets[j]={x:a[2],y:a[3],a:a[4]};return {d,name:a[1],x:old&&Math.hypot(old.x-a[2],old.y-a[3])<250?old.x:a[2],y:old&&Math.hypot(old.x-a[2],old.y-a[3])<250?old.y:a[3],a:old?old.a:a[4],v:a[5],hp:a[6],lives:a[7],dead:a[8],place:a[9],progress:a[10],gun:a[11],mis:a[12],mines:a[13],special:a[14],shield:a[15],engine:a[16],turbo:a[17],boost:a[18],finishTime:a[19],kills:a[20],oil:a[21]}})
 cars=next;player=cars[i];shots=(p.shots||[]).map(a=>({x:a[0],y:a[1],a:a[2],type:a[3]}));mines=(p.mines||[]).map(a=>({x:a[0],y:a[1]}));fx=(p.fx||[]).map(a=>({x:a[0],y:a[1],t:a[2]}));
 if(state!=='race'&&!p.done){state='race';el('menu').style.display='none';el('result').style.display='none';el('hud').style.display='flex';el('map').style.display='block';el('touch').style.display=('ontouchstart'in window||navigator.maxTouchPoints)?'flex':'none';camX=player.x;camY=player.y;document.querySelector('[data-k=gun]').style.display=player.d.gun?'inline-block':'none';document.querySelector('[data-k=mis]').style.display=player.d.mis?'inline-block':'none'}
 if(p.done){onlineResults();return}el('banner').textContent=count>0?String(Math.ceil(count)):time<.8?'GO!':'';showRaceBadge('ONLINE · CLIENTE')
}
async function sendInput(){
 if(writing||!connected||!roomId)return;let bits=keysList.reduce((n,k,i)=>n+(key[k]?1<<i:0),0);heartbeat^=512;let epoch=roomEpoch;writing=true;try{await sdk.set(rr('inputs/'+uid),bits|heartbeat)}catch(e){if(epoch===roomEpoch&&N.active&&currentRoomMeta?.status==='racing')status(e.message)}finally{if(epoch===roomEpoch)writing=false}
}
function tick(dt){
 if(!N.active)return;
 if(N.isHost&&offlineSince&&performance.now()-offlineSince>5000){abortRace('Conexão do host interrompida.');return}
 if(N.isHost){
  if(state!=='race'||ending)return;
  let humans=cars.filter(c=>c.onlineUid);let any=humans.some(c=>c.place||!c.lives);if(any&&firstFinish===null)firstFinish=time;
  if(humans.every(c=>c.place||!c.lives)||firstFinish!==null&&time-firstFinish>45||time>600){finishHost();return}
  snapshotClock+=dt;if(snapshotClock>=1/12){snapshotClock=0;sendSnapshot(false)}
 }else{
  if(performance.now()-lastSnapshotAt>12000){abortRace('Host sem resposta. A partida foi encerrada.');return}
  if(state!=='race')return;
  for(let i=0;i<cars.length;i++){let c=cars[i],t=targets[i];if(!t)continue;let f=Math.min(1,dt*18);c.x+=(t.x-c.x)*f;c.y+=(t.y-c.y)*f;c.a+=ang(t.a-c.a)*f}
  inputClock+=dt;if(inputClock>=1/12){inputClock=0;sendInput()}
 }
}
async function finishHost(){if(ending)return;ending=true;try{await sendSnapshot(true);if(roomId)await sdk.update(rr('meta'),{status:'finished'});onlineResults()}catch(e){abortRace(e.message)}}
function onlineResults(){
 N.active=false;state='result';clearControls();hideRaceBadge();el('hud').style.display=el('map').style.display=el('touch').style.display='none';el('banner').textContent='';el('result').style.display='flex';
 el('summary').textContent='CORRIDA ONLINE LIVRE · sem alteração de carreira';
 let table=el('table');table.replaceChildren();let head=document.createElement('tr');for(let t of ['POS','PILOTO','VOLTAS','TEMPO']){let th=document.createElement('th');th.textContent=t;head.append(th)}table.append(head);order().forEach((c,i)=>{let tr=document.createElement('tr');for(let t of [(i+1)+'º',c.name+(c===player?' (VOCÊ)':''),cl(Math.floor(c.progress/length),0,3)+'/3',formatRaceTime(c.finishTime??null)]){let td=document.createElement('td');td.textContent=t;tr.append(td)}table.append(tr)})
}
async function leave(show=true){
 if(stopping)return;stopping=true;roomEpoch++;let old=roomId,host=N.isHost;N.active=false;N.isHost=false;N.starting=false;joinedRace=false;roomId='';currentRoomMeta=null;roomData=null;cleanupWatch();clearControls();hideRaceBadge();writing=sending=false;
 const registrations=disconnects.splice(0);if(db&&old&&connected){try{await Promise.race([(async()=>{if(host){await sdk.remove(ref('lobbies/'+old)).catch(()=>{});await sdk.remove(ref('rooms/'+old))}else{await sdk.remove(ref('rooms/'+old+'/inputs/'+uid)).catch(()=>{});await sdk.remove(ref('rooms/'+old+'/requests/'+uid)).catch(()=>{})}for(let d of registrations)await d.cancel().catch(()=>{})})(),new Promise(resolve=>setTimeout(resolve,1800))])}catch(_){}}stopping=false;if(show){onlineResultMenu();showPanel()}
}
function abortRace(msg){if(stopping)return;N.active=false;state='menu';clearControls();leave(true).then(()=>status(msg))}
menu=function(){if(roomId)leave(false);hideRaceBadge();return onlineResultMenu()};
el('onlineName').value=read('pebaRace.name');el('onlineApiKey').value=read('pebaRace.firebaseKey');
el('onlineOpen').onclick=()=>{showPanel();let invited=new URL(location.href).searchParams.get('room');if(invited)el('onlineCode').value=invited};
el('onlineCreate').onclick=()=>run(create);el('onlineList').onclick=()=>run(listRooms);el('onlineJoin').onclick=()=>run(()=>join(el('onlineCode').value));
el('onlineStart').onclick=()=>run(startHost);el('onlineBack').onclick=()=>run(async()=>{await leave(false);el('onlinePanel').style.display='none';onlineResultMenu()});
el('onlineQuit').onclick=()=>{if(confirm('Sair da corrida online?'))run(()=>leave(true))};
el('onlineInvite').onclick=()=>run(async()=>{let u=new URL(location.href);u.searchParams.set('room',roomId);try{await navigator.clipboard.writeText(u.href);status('Convite copiado.')}catch(_){el('onlineCode').value=u.href;el('onlineSetup').hidden=false;status('Copie o link de convite no campo Código.')}});
if(new URL(location.href).searchParams.has('room'))el('onlineOpen').click();
})();
