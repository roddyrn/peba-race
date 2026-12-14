/* Peba Race online beta. Shared Firebase, free-race mode. */
(()=>{
'use strict';
const el=id=>document.getElementById(id), status=msg=>{el('onlineStatus').textContent=msg};
const cfg={apiKey:window.PEBA_FIREBASE_API_KEY||'',authDomain:'peba-chess.firebaseapp.com',databaseURL:'https://peba-chess-default-rtdb.firebaseio.com',projectId:'peba-chess',appId:'1:548281302246:web:f724b9d6c375bca38d4f27'};
const root='pebaRaceV1', keysList=['left','right','gas','brake','gun','mis','mine','turbo','special'];
let sdk,db,auth,uid,roomId='',roomData=null,unsubs=[],disconnects=[],inputClock=0,snapshotClock=0,heartbeat=0,writing=false,sending=false,connected=false,lastSnapshotAt=0,firstFinish=null,ending=false,joining=false,lastSeq=-1,sequence=0,roomEpoch=0,targets=[],currentRoomMeta=null,stopping=false,joinedRace=false,offlineSince=0;
let rxTimes=[],intervalAvg=90,jitter=0,ackMs=0,snapshotAck=0,lastInputBits=-1,lastInputSent=0,inputPending=false,statsAt=0,frames=0,frameAt=performance.now(),fps=0,guestSlot=-1,localPrediction=null,serverOffset=0,clockKnown=false,snapshotAge=0,history=[],hostInputsAt=0;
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
 let apiKey=cfg.apiKey;
 if(!apiKey)throw Error('Build sem configuração Firebase. Verifique a variável VITE_FIREBASE_API_KEY na publicação.');
 status('Conectando ao Firebase…');
 const base='https://www.gstatic.com/firebasejs/10.12.5/';
 const [appMod,authMod,dbMod]=await Promise.all([import(base+'firebase-app.js'),import(base+'firebase-auth.js'),import(base+'firebase-database.js')]);
 sdk=dbMod;
 let app=appMod.getApps().find(a=>a.name==='[DEFAULT]')||appMod.initializeApp({...cfg,apiKey});
 auth=authMod.getAuth(app);await auth.authStateReady();
 if(!auth.currentUser)await authMod.signInAnonymously(auth);
 uid=auth.currentUser.uid;db=sdk.getDatabase(app);store('pebaRace.firebaseKey',apiKey);
 sdk.onValue(sdk.ref(db,'.info/connected'),snap=>{connected=snap.val()===true;offlineSince=connected?0:performance.now()});sdk.onValue(sdk.ref(db,'.info/serverTimeOffset'),snap=>{serverOffset=Number(snap.val())||0;clockKnown=true});
}
function identity(){let name=el('onlineName').value.trim().slice(0,24);if(!name)throw Error('Informe seu apelido.');store('pebaRace.name',name);return {name,car:Number(el('onlineCar').value)}}
function showPanel(){diagTest.hidden=true;el('onlinePanel').style.display='flex';el('onlineSetup').hidden=false;el('onlineRooms').replaceChildren();el('onlinePlayers').replaceChildren();el('onlineStart').hidden=true;el('onlineInvite').hidden=true;status('Crie uma sala ou entre por convite.')}
function showLobby(){diagTest.hidden=false;diagExport.hidden=false;el('onlineSetup').hidden=true;el('onlineRooms').replaceChildren();el('onlineInvite').hidden=false;el('onlineStart').hidden=!N.isHost;status('Sala '+roomId+'\nAguardando o host.')}
function parseCode(v){let input=v.trim();try{input=new URL(input).searchParams.get('room')||input}catch(_){}if(!/^[0-9a-f-]{36}$/i.test(input))throw Error('Código de sala inválido.');return input.toLowerCase()}
async function registerDisconnect(r){let d=sdk.onDisconnect(r);await d.remove();disconnects.push(d)}
async function create(){
 const who=identity();await init();if(roomId)await leave(false);
 roomId=crypto.randomUUID();roomEpoch++;diagLog=[];diagStarted=Date.now();N.isHost=true;
 let meta={host:uid,name:who.name,status:'lobby',track:Number(el('onlineTrack').value),public:el('onlinePublic').checked,expiresAt:Date.now()+30*60*1000};
 try{await sdk.set(rr('meta'),meta);if(meta.public){await sdk.set(ref('lobbies/'+roomId),{name:who.name,track:meta.track,expiresAt:meta.expiresAt});await registerDisconnect(ref('lobbies/'+roomId))}await registerDisconnect(rr());await sdk.set(rr('requests/'+uid),{...who,at:sdk.serverTimestamp()});showLobby();subscribeLobby()}catch(e){await leave(false);throw e}
}
async function join(v){
 const who=identity();await init();if(roomId)await leave(false);roomId=parseCode(v);roomEpoch++;diagLog=[];diagStarted=Date.now();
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
  if(!meta){abortRace('O host encerrou a sala.');return}currentRoomMeta=meta;if(meta.status==='lobby'){if(!N.isHost&&!guestWatchStarted)setupGuestRTC();renderLobby();}
  if(meta.status==='racing'||meta.status==='finished'){if(!N.isHost&&!N.active&&!stopping&&!joinedRace){let i=meta.roster?.[uid];if(!Number.isInteger(i)){status('Sala cheia. Você não foi incluído na corrida.');return}startGuest(meta,i).catch(e=>abortRace(e.message))}}
 });
 watch('requests',req=>{roomData=req||{};renderLobby();if(N.isHost&&currentRoomMeta?.status==='lobby')schedulePrepare()});
}
function orderedDrivers(req){return Object.entries(req||{}).sort((a,b)=>a[0]===uid&&N.isHost?-1:b[0]===uid&&N.isHost?1:a[0]===currentRoomMeta?.host?-1:b[0]===currentRoomMeta?.host?1:(a[1].at||0)-(b[1].at||0)||a[0].localeCompare(b[0])).slice(0,6)}
function renderLobby(){
 if(!roomId)return;let box=el('onlinePlayers');box.replaceChildren();let ordered=Object.entries(roomData||{}).sort((a,b)=>a[0]===currentRoomMeta?.host?-1:b[0]===currentRoomMeta?.host?1:(a[1].at||0)-(b[1].at||0)||a[0].localeCompare(b[0]));
 for(let [i,[id,p]] of ordered.entries()){let line=document.createElement('div');line.textContent=(i<6?'● ':'○ ')+p.name+' — '+(defs[p.car]?.name||'VESPER')+(id===currentRoomMeta?.host?' · HOST':i>=6?' · FILA':'');if(id!==currentRoomMeta?.host&&i<6){let p=N.isHost?peers.get(id):id===uid?rtcGuest:null;let tag=p?rtcReady(p)?'P2P '+(p.rtt?Math.round(p.rtt)+' ms':'conectado'):p.error?'FB · '+p.error:'WebRTC · '+p.pc.iceConnectionState: 'Aguardando teste';let small=document.createElement('small');small.style.display='block';small.textContent=tag;line.append(small)}box.append(line)}
 for(let i=Math.min(ordered.length,6);i<6;i++){let line=document.createElement('div');line.textContent='BOT '+(i+1)+' · automático';box.append(line)}
}
async function startHost(){
 if(!N.isHost||!roomId||currentRoomMeta?.status!=='lobby')throw Error('Somente o host pode iniciar a corrida.');
 let req=(await sdk.get(rr('requests'))).val()||{};if(!req[uid])throw Error('Host sem inscrição.');await preparePeers(req);let pending=orderedDrivers(req).filter(([id])=>id!==uid&&!rtcReady(peers.get(id)));if(pending.length&&!confirm(pending.length+' convidado(s) sem P2P. O Firebase pode apresentar atraso. Iniciar mesmo assim?')){status('Teste novamente as conexões antes da largada.');return}
 let others=Object.entries(req).filter(([id])=>id!==uid).sort((a,b)=>(a[1].at||0)-(b[1].at||0)||a[0].localeCompare(b[0])).slice(0,5);
 N.drivers=[[uid,req[uid]],...others].map(([id,p])=>({uid:id,name:String(p.name).slice(0,24),car:cl(Number(p.car)||0,0,2)}));
 let roster=Object.fromEntries(N.drivers.map((p,i)=>[p.uid,i]));
 if(currentRoomMeta.public)await sdk.remove(ref('lobbies/'+roomId));
 await sdk.update(rr('meta'),{status:'racing',roster});
 selected=currentRoomMeta.track;build();N.active=true;N.starting=true;joinedRace=true;firstFinish=null;ending=false;sequence=0;inputClock=snapshotClock=0;remote.clear();resetNetStats();
 try{start(N.drivers[0].car)}finally{N.starting=false}
 el('onlinePanel').style.display='none';showRaceBadge('ONLINE · HOST');watchInputs();for(const p of N.drivers.slice(1))if(!peers.has(p.uid))setupHostRTC(p.uid).catch(e=>logRTC('host.setup.error',{error:e.code||e.name}));sendSnapshot(false);
}
const remote=new Map(), peers=new Map();let rtcGuest=null,rtcRtt=0,rtcLastPing=0,rtcLastInput=-1,rtcInputAt=0,rtcSnapshotAt=0,rtcInputSeq=0,rtcFallbackAt=0;
let guestWatchStarted=false,prepareTimer=0,prepareChain=Promise.resolve(),diagLog=[],diagLast=0,diagRoom='',diagStarted=Date.now();
const diagTest=document.createElement('button'),diagExport=document.createElement('button');diagTest.textContent='TESTAR CONEXÕES';diagExport.textContent='EXPORTAR DIAGNÓSTICO';diagTest.hidden=true;diagExport.hidden=true;el('onlineBack').before(diagTest,diagExport);
function logRTC(event,detail={}){diagLog.push({at:new Date().toISOString(),event,...detail});if(diagLog.length>500)diagLog.shift()}
function peerSummary(p){return {connection:p.pc.connectionState,ice:p.pc.iceConnectionState,gathering:p.pc.iceGatheringState,signaling:p.pc.signalingState,fast:p.fast?.readyState||'ausente',reliable:p.reliable?.readyState||'ausente',rtt:p.rtt||null,error:p.error||null,localCandidates:p.localTypes||{},remoteCandidates:p.remoteTypes||{}}}
function exportDiagnostic(){let report={version:document.getElementById('pr-version')?.textContent||'dev',started:new Date(diagStarted).toISOString(),role:N.isHost?'host':'guest',firebaseConnected:connected,webRTC:!!window.RTCPeerConnection,secureContext:isSecureContext,platform:navigator.userAgent,peers:[...peers.values(),rtcGuest].filter(Boolean).map(peerSummary),events:diagLog};let url=URL.createObjectURL(new Blob([JSON.stringify(report,null,2)],{type:'application/json'}));let a=document.createElement('a');a.href=url;a.download='peba-race-conectividade-'+Date.now()+'.json';a.click();setTimeout(()=>URL.revokeObjectURL(url),3000)}
diagExport.onclick=exportDiagnostic;
function candidateTypes(sdp){let result={};for(const m of (sdp||'').matchAll(/ typ (host|srflx|prflx|relay)\b/g))result[m[1]]=(result[m[1]]||0)+1;return result}
function monitorPeer(p){p.localTypes={};p.remoteTypes={};let pc=p.pc;for(const ev of ['connectionstatechange','iceconnectionstatechange','icegatheringstatechange','signalingstatechange'])pc.addEventListener(ev,()=>{if(p.epoch!==roomEpoch)return;logRTC(ev,peerSummary(p));if(!N.active)renderLobby()});pc.addEventListener('icecandidate',e=>{if(e.candidate){let type=e.candidate.type||'unknown';p.localTypes[type]=(p.localTypes[type]||0)+1;logRTC('ice.local',{type,protocol:e.candidate.protocol||null})}else logRTC('ice.complete')});pc.addEventListener('icecandidateerror',e=>logRTC('ice.error',{code:e.errorCode}));}
function schedulePrepare(){clearTimeout(prepareTimer);prepareTimer=setTimeout(()=>{if(N.isHost&&currentRoomMeta?.status==='lobby')preparePeers(roomData).catch(e=>{logRTC('roster.error',{error:e.code||e.name});status('Falha ao preparar conexões: '+(e.code||e.message))})},250)}
function preparePeers(req){const epoch=roomEpoch;const work=async()=>{if(epoch!==roomEpoch||!N.isHost||currentRoomMeta?.status!=='lobby')return;let list=orderedDrivers(req);if(!list.some(([id])=>id===uid))return;let roster=Object.fromEntries(list.map(([id],i)=>[id,i]));let old=currentRoomMeta.roster||{};if(JSON.stringify(old)!==JSON.stringify(roster)){await sdk.update(rr('meta'),{roster});logRTC('roster.ready',{players:list.length})}if(epoch!==roomEpoch)return;for(const [id,p] of peers)if(!Object.hasOwn(roster,id)){p.pc.close();peers.delete(id)}for(const [id] of list)if(id!==uid&&!peers.has(id))setupHostRTC(id).catch(e=>{const p=peers.get(id);if(p)p.error=e.code||e.name;logRTC('offer.error',{error:e.code||e.name});renderLobby()})};prepareChain=prepareChain.catch(()=>{}).then(work);return prepareChain}
diagTest.onclick=()=>run(async()=>{if(!roomId)return;if(!N.isHost){status('Aguardando o host iniciar novo teste.');renderLobby();return}let req=(await sdk.get(rr('requests'))).val()||{};for(const [id,p] of peers)if(!rtcReady(p)){p.pc.close();peers.delete(id)}await preparePeers(req);status('Teste em andamento. Confira P2P na lista antes de iniciar.');renderLobby()});
const rtcConfig={iceServers:[{urls:'stun:stun.l.google.com:19302'},{urls:'stun:stun1.l.google.com:19302'}]};
function rtcReady(p){return p?.fast?.readyState==='open'&&p.pc.connectionState!=='failed'&&p.pc.connectionState!=='closed'}
function rtcSend(channel,msg){if(channel?.readyState!=='open'||channel.bufferedAmount>32768)return false;try{channel.send(msg);return true}catch(_){return false}}
function closeRTC(){for(const p of [...peers.values(),rtcGuest].filter(Boolean)){try{p.pc.close()}catch(_){}}peers.clear();rtcGuest=null;guestWatchStarted=false;clearTimeout(prepareTimer);rtcRtt=rtcLastPing=rtcInputAt=rtcSnapshotAt=rtcInputSeq=rtcFallbackAt=0;rtcLastInput=-1}
function gather(pc){if(pc.iceGatheringState==='complete')return Promise.resolve();return new Promise(resolve=>{let timer=setTimeout(done,10000);function done(){clearTimeout(timer);pc.removeEventListener('icegatheringstatechange',check);resolve()}function check(){if(pc.iceGatheringState==='complete')done()}pc.addEventListener('icegatheringstatechange',check)})}
function attachChannel(p,ch,isHost){if(ch.label==='race-fast')p.fast=ch;else if(ch.label==='race-reliable')p.reliable=ch;else{ch.close();return}
 ch.onerror=()=>logRTC('channel.error',{channel:ch.label});ch.onclose=()=>logRTC('channel.close',{channel:ch.label});ch.onmessage=e=>{if(p.epoch!==roomEpoch||typeof e.data!=='string'||e.data.length>48000)return;let m;try{m=JSON.parse(e.data)}catch(_){return}
 if(m.k==='ping'&&Number.isFinite(m.t)){rtcSend(ch,JSON.stringify({k:'pong',t:m.t}));return}if(m.k==='pong'&&Number.isFinite(m.t)){let ms=performance.now()-m.t;if(ms>=0&&ms<10000){p.rtt=p.rtt?p.rtt*.8+ms*.2:ms;if(!isHost)rtcRtt=p.rtt}return}if(isHost){if(m.k==='input'&&Number.isInteger(m.b)&&m.b>=0&&m.b<=511&&Number.isInteger(m.n)&&m.n>(p.inputSeq??-1)){p.inputSeq=m.n;p.inputAt=performance.now();remote.set(p.id,{bits:m.b,heading:Number.isFinite(m.h)&&Math.abs(m.h)<=Math.PI+.001?m.h:null,at:p.inputAt})}else if(m.k==='ping'&&Number.isFinite(m.t))rtcSend(ch,JSON.stringify({k:'pong',t:m.t}));}
 else if(m.k==='pong'&&Number.isFinite(m.t)){let ms=performance.now()-m.t;if(ms>=0&&ms<10000)rtcRtt=rtcRtt?rtcRtt*.8+ms*.2:ms}else if(m.v===1){rtcSnapshotAt=performance.now();acceptSnapshot(e.data,guestSlot)}
 };
 ch.onopen=()=>{if(p.epoch!==roomEpoch)return;logRTC('channel.open',{channel:ch.label});if(!N.active)renderLobby();if(!isHost){rtcLastInput=-1;rtcInputAt=0;sendRTCInput(true)}};
}
async function setupHostRTC(id){if(!window.RTCPeerConnection)return;let epoch=roomEpoch,p={id,epoch,pc:new RTCPeerConnection(rtcConfig)};peers.set(id,p);monitorPeer(p);let pc=p.pc;
 attachChannel(p,pc.createDataChannel('race-fast',{ordered:false,maxRetransmits:0}),true);attachChannel(p,pc.createDataChannel('race-reliable',{ordered:true}),true);
 let unsub=sdk.onValue(rr('rtc/'+id+'/answer'),async snap=>{let value=snap.val();if(!value||epoch!==roomEpoch||peers.get(id)!==p||pc.signalingState!=='have-local-offer')return;try{let answer=JSON.parse(value);if(answer.token!==p.token)return;p.remoteTypes=candidateTypes(answer.sdp);await pc.setRemoteDescription(answer);logRTC('answer.applied',{types:p.remoteTypes})}catch(e){p.error=e.name;logRTC('answer.error',{error:e.name})}},e=>{p.error=e.code;logRTC('answer.read.error',{error:e.code})});unsubs.push(unsub);
 p.token=crypto.randomUUID();await pc.setLocalDescription(await pc.createOffer());await gather(pc);if(epoch===roomEpoch&&peers.get(id)===p){await sdk.set(rr('rtc/'+id+'/offer'),JSON.stringify({...pc.localDescription.toJSON(),token:p.token}));logRTC('offer.published',{types:candidateTypes(pc.localDescription.sdp)})}
}
function setupGuestRTC(){if(guestWatchStarted)return;guestWatchStarted=true;if(!window.RTCPeerConnection){logRTC('rtc.unsupported');return}let epoch=roomEpoch;let u=sdk.onValue(rr('rtc/'+uid+'/offer'),async snap=>{let value=snap.val();if(!value||epoch!==roomEpoch)return;let offer;try{offer=JSON.parse(value)}catch(_){return}if(rtcGuest?.token===offer.token)return;if(rtcGuest)rtcGuest.pc.close();let p={id:uid,epoch,token:offer.token,pc:new RTCPeerConnection(rtcConfig)};rtcGuest=p;monitorPeer(p);try{p.remoteTypes=candidateTypes(offer.sdp);logRTC('offer.received',{types:p.remoteTypes});p.pc.ondatachannel=e=>attachChannel(p,e.channel,false);await p.pc.setRemoteDescription(offer);await p.pc.setLocalDescription(await p.pc.createAnswer());await gather(p.pc);if(epoch===roomEpoch&&rtcGuest===p){await sdk.set(rr('rtc/'+uid+'/answer'),JSON.stringify({...p.pc.localDescription.toJSON(),token:p.token}));logRTC('answer.published',{types:candidateTypes(p.pc.localDescription.sdp)})}}catch(e){p.error=e.code||e.name;logRTC('answer.publish.error',{error:p.error});p.pc.close();renderLobby()}},e=>{logRTC('offer.read.error',{error:e.code});status('Falha de sinalização: '+e.code)});unsubs.push(u)}
function sendRTCInput(force=false){if(!rtcReady(rtcGuest)||!N.active||N.isHost||state!=='race')return false;let b=inputBits(),now=performance.now();if(!force&&b===rtcLastInput&&now-rtcInputAt<50)return true;let ok=rtcSend(rtcGuest.fast,JSON.stringify({k:'input',b,h:Number.isFinite(key.heading)?Math.round(key.heading*1000)/1000:null,n:++rtcInputSeq}));if(ok){rtcLastInput=b;rtcInputAt=now}return ok}
function rtcHealthy(p,now=performance.now()){return rtcReady(p)&&now-(p.inputAt||0)<700}

function watchInputs(){let epoch=roomEpoch;const p=rr('inputs');for(let fn of [sdk.onChildAdded,sdk.onChildChanged])unsubs.push(fn(p,s=>{if(epoch===roomEpoch&&!rtcHealthy(peers.get(s.key)))remote.set(s.key,{bits:Number(s.val())&511,at:performance.now()})}));unsubs.push(sdk.onChildRemoved(p,s=>{if(!rtcHealthy(peers.get(s.key)))remote.delete(s.key)}))}
function hostControls(id){if(!N.active||!N.isHost||!id)return null;let data=remote.get(id);if(!data||performance.now()-data.at>1600)return null;return {...Object.fromEntries(keysList.map((k,i)=>[k,Boolean(data.bits&(1<<i))])),heading:data.heading??null}}
function showRaceBadge(t){el('onlineBadge').textContent=t;el('onlineBadge').style.display='block';el('onlineQuit').style.display='block'}
function hideRaceBadge(){el('onlineBadge').style.display=el('onlineQuit').style.display='none'}
async function startGuest(meta,i){
 if(N.active||joinedRace)return;joinedRace=true;N.active=true;N.isHost=false;ending=false;lastSeq=-1;lastSnapshotAt=performance.now();targets=[];resetNetStats();guestSlot=i;selected=meta.track;build();clearControls();audioInit();cars=[];player=null;state='menu';el('menu').style.display='none';el('result').style.display='none';el('onlinePanel').style.display='none';showRaceBadge('ONLINE · CONECTANDO');
 if(meta.status==='racing')await registerDisconnect(rr('inputs/'+uid));watch('snapshot',v=>{if(!rtcReady(rtcGuest)||performance.now()-rtcSnapshotAt>350){acceptSnapshot(v,i)}else{try{if(JSON.parse(v||'null')?.done)acceptSnapshot(v,i)}catch(_){}}});if(meta.status==='racing')setupGuestRTC();
}
function resetNetStats(){rxTimes=[];history=[];intervalAvg=90;jitter=ackMs=snapshotAck=snapshotAge=0;lastInputBits=-1;lastInputSent=0;inputPending=false;localPrediction=null;guestSlot=-1;statsAt=0;frames=0;frameAt=performance.now();fps=0;}function q(n,k=10){return Math.round(n*k)/k}function pack(){
 return JSON.stringify({v:1,n:++sequence,t:q(time,1000),c:q(count,100),done:ending,at:Date.now()+serverOffset,
 cars:cars.map(c=>[c.d.id,c.name,Math.round(c.x*10)/10,Math.round(c.y*10)/10,Math.round(c.a*1000)/1000,Math.round(c.v),Math.round(c.hp),c.lives,c.dead,c.place,Math.round(c.progress),c.gun,c.mis,c.mines,c.special,c.shield,c.engine,c.turbo,c.boost,c.finishTime,c.kills,c.oil]),
 oil,pickups,shots:shots.map(s=>[q(s.x),q(s.y),q(s.a,1000),s.type]),mines:mines.map(m=>[q(m.x),q(m.y)]),fx:fx.slice(-36).map(p=>[q(p.x),q(p.y),q(p.t,100)])})
}
async function sendSnapshot(final){
 if(!roomId)return;let now=performance.now();let epoch=roomEpoch,p=rr('snapshot'),payload=pack();for(const peer of peers.values())rtcSend(final?peer.reliable:peer.fast,payload);const fallback=N.drivers.slice(1).some(d=>!rtcHealthy(peers.get(d.uid),now));if(!final&&!fallback&&now-rtcFallbackAt<1000)return;if(sending&&!final)return;if(!connected){if(final)throw Error('Host desconectado antes de concluir a corrida.');return;}rtcFallbackAt=now;if(payload.length>48000){abortRace('Estado da corrida excedeu o limite.');return}
 let sent=performance.now();sending=true;try{await sdk.set(p,payload);snapshotAck=snapshotAck?(.8*snapshotAck+.2*(performance.now()-sent)):performance.now()-sent}catch(e){if(final)throw e;if(epoch===roomEpoch&&!stopping)abortRace('Falha na sincronização: '+e.message)}finally{if(epoch===roomEpoch)sending=false}
}
function acceptSnapshot(raw,i){
 if(!raw||N.isHost||!N.active)return;let p;try{p=JSON.parse(raw)}catch(_){return}
 if(p.v!==1||!Number.isInteger(p.n)||p.n<=lastSeq||!Array.isArray(p.cars)||p.cars.length!==6)return;
 let now=performance.now();if(lastSeq>=0){let gap=now-lastSnapshotAt;intervalAvg=.85*intervalAvg+.15*gap;jitter=.85*jitter+.15*Math.abs(gap-intervalAvg)}lastSeq=p.n;lastSnapshotAt=now;rxTimes.push(now);while(rxTimes.length&&rxTimes[0]<now-2000)rxTimes.shift();if(clockKnown&&Number.isFinite(p.at))snapshotAge=cl(Date.now()+serverOffset-p.at,0,2000);time=p.t;count=p.c;oil=p.oil||[];pickups=p.pickups||[];
 history.push({at:now,cars:p.cars.map(a=>({x:a[2],y:a[3],a:a[4],v:a[5],dead:a[8],lives:a[7],place:a[9]}))});while(history.length>30||history.length>2&&history[0].at<now-1800)history.shift();
 const next=p.cars.map((a,j)=>{let old=cars[j],d=tune(defs.find(d=>d.id===a[0])||defs[0],{});targets[j]={x:a[2],y:a[3],a:a[4],v:a[5],at:now};return {d,name:a[1],x:old&&Math.hypot(old.x-a[2],old.y-a[3])<250?old.x:a[2],y:old&&Math.hypot(old.x-a[2],old.y-a[3])<250?old.y:a[3],a:old?old.a:a[4],v:a[5],hp:a[6],lives:a[7],dead:a[8],place:a[9],progress:a[10],gun:a[11],mis:a[12],mines:a[13],special:a[14],shield:a[15],engine:a[16],turbo:a[17],boost:a[18],finishTime:a[19],kills:a[20],oil:a[21]}})
 cars=next;player=cars[i];let target=targets[i];if(!localPrediction||player.dead||!player.lives||player.place||count>0||Math.hypot(localPrediction.x-target.x,localPrediction.y-target.y)>220||localPrediction.lives!==player.lives){localPrediction={x:target.x,y:target.y,a:target.a,v:target.v,lives:player.lives}}else{let ahead=cl(snapshotAge/1000,0,.15);let tx=target.x+Math.cos(target.a)*target.v*ahead,ty=target.y+Math.sin(target.a)*target.v*ahead;localPrediction.tx=tx;localPrediction.ty=ty;localPrediction.ta=target.a;localPrediction.tv=target.v}Object.assign(player,{x:localPrediction.x,y:localPrediction.y,a:localPrediction.a,v:localPrediction.v});shots=(p.shots||[]).map(a=>({x:a[0],y:a[1],a:a[2],type:a[3]}));mines=(p.mines||[]).map(a=>({x:a[0],y:a[1]}));fx=(p.fx||[]).map(a=>({x:a[0],y:a[1],t:a[2]}));
 if(state!=='race'&&!p.done){state='race';el('menu').style.display='none';el('result').style.display='none';el('hud').style.display='flex';el('map').style.display='block';el('touch').style.display=('ontouchstart'in window||navigator.maxTouchPoints)?'flex':'none';camX=player.x;camY=player.y;document.querySelector('[data-k=gun]').style.display=player.d.gun?'inline-block':'none';document.querySelector('[data-k=mis]').style.display=player.d.mis?'inline-block':'none'}
 if(p.done){onlineResults();return}el('banner').textContent=count>0?String(Math.ceil(count)):time<.8?'GO!':'';
}
function inputBits(){let input=key;if(Number.isFinite(key.heading)&&player){let a=targets[guestSlot]?.a??player.a,d=driveControls(key,a);input={...key,left:d.steer<-.12,right:d.steer>.12,gas:!d.brake,brake:!!d.brake}}return keysList.reduce((n,k,i)=>n+(input[k]?1<<i:0),0)}
async function sendInput(force=false){
 if(!roomId||!N.active||N.isHost||state!=='race')return;if(sendRTCInput(force)&&performance.now()-rtcSnapshotAt<500)return;if(!connected)return;
 let bits=inputBits(),now=performance.now();
 if(!force&&bits===lastInputBits&&now-lastInputSent<180)return;
 if(writing){inputPending=true;return}
 heartbeat^=512;let epoch=roomEpoch;writing=true;lastInputBits=bits;lastInputSent=now;
 try{await sdk.set(rr('inputs/'+uid),bits|heartbeat);let ms=performance.now()-now;ackMs=ackMs?ackMs*.8+ms*.2:ms}catch(e){if(epoch===roomEpoch&&N.active&&currentRoomMeta?.status==='racing')status(e.message)}finally{if(epoch===roomEpoch){writing=false;if(inputPending){inputPending=false;if(inputBits()!==lastInputBits)sendInput(true)}}}
}
function predictLocal(dt,now){
 let c=player,p=localPrediction,t=targets[guestSlot];if(!c||!p||!t)return;
 if(count>0||c.dead||!c.lives||c.place){Object.assign(p,{x:t.x,y:t.y,a:t.a,v:t.v});Object.assign(c,{x:p.x,y:p.y,a:p.a,v:p.v});return}
 const age=now-lastSnapshotAt;if(age>900){p.v*=Math.exp(-dt*5);return}
 let n=nearest(p.x,p.y),off=n.d>98,{steer,gas,brake,absolute}=driveControls(key,p.a),max=c.d.max*(.62+.38*c.hp/c.d.hp)*c.engine*(off?.5:1)*(track.sand?.94:1);
 if(c.boost>0&&!off)max*=1.5;
 p.a+=steer*c.d.turn*cl(Math.abs(p.v)/100,absolute?.48:0,1)*dt*(absolute?1:p.v<0?-1:1)*(c.oil?.45:1);
 p.v+=((gas*c.d.acc*c.engine*(c.boost>0?1.65:1))-brake*c.d.acc*(p.v>5?2:.7)-p.v*c.d.acc/c.d.max*(off?2:1))*dt;
 p.v=cl(p.v,0,max);p.x=cl(p.x+Math.cos(p.a)*p.v*dt,25,track.w-25);p.y=cl(p.y+Math.sin(p.a)*p.v*dt,25,track.h-25);
 let near=nearest(p.x,p.y);if(near.d>138){let a=pts[near.idx];p.x=a.x+(p.x-a.x)/near.d*138;p.y=a.y+(p.y-a.y)/near.d*138;p.v*=.66}
 if(Number.isFinite(p.tx)){let elapsed=cl((now-t.at)/1000,0,.25),tx=p.tx+Math.cos(p.ta)*p.tv*elapsed,ty=p.ty+Math.sin(p.ta)*p.tv*elapsed;let err=Math.hypot(tx-p.x,ty-p.y),f=1-Math.exp(-dt*(err>80?8:err>25?3:1.1));p.x+=(tx-p.x)*f;p.y+=(ty-p.y)*f;if(!steer&&!absolute)p.a+=ang(p.ta-p.a)*(1-Math.exp(-dt*2));if(!gas&&!brake)p.v+=(p.tv-p.v)*(1-Math.exp(-dt*2))}
 Object.assign(c,{x:p.x,y:p.y,a:p.a,v:p.v})
}
function interpolateOthers(now){
 if(!history.length)return;
 let delay=cl(intervalAvg*1.35+jitter*1.5,rtcReady(rtcGuest)?45:100,360),renderTime=now-delay,lo=history[0],hi=null;
 for(let f of history){if(f.at<=renderTime)lo=f;else{hi=f;break}}
 if(!hi)hi=history[history.length-1];let f=hi.at===lo.at?0:cl((renderTime-lo.at)/(hi.at-lo.at),0,1);
 for(let i=0;i<cars.length;i++){if(i===guestSlot)continue;let c=cars[i],a=lo.cars[i],b=hi.cars[i];if(!a||!b)continue;if(a.dead||b.dead||a.lives!==b.lives||Math.hypot(a.x-b.x,a.y-b.y)>220){Object.assign(c,{x:b.x,y:b.y,a:b.a});continue}
 let extra=hi===lo&&!b.dead&&!b.place?cl((renderTime-hi.at)/1000,0,.18):0;c.x=a.x+(b.x-a.x)*f+Math.cos(b.a)*b.v*extra;c.y=a.y+(b.y-a.y)*f+Math.sin(b.a)*b.v*extra;c.a=a.a+ang(b.a-a.a)*f}
}
function netStats(now){
 frames++;if(now-frameAt>=1000){fps=Math.round(frames*1000/(now-frameAt));frames=0;frameAt=now}
 if(now-statsAt<500)return;statsAt=now;while(rxTimes.length&&rxTimes[0]<now-2000)rxTimes.shift();
 let hz=rxTimes.length>1?Math.round((rxTimes.length-1)*1000/Math.max(1,rxTimes[rxTimes.length-1]-rxTimes[0])):0;
 let age=Math.round(now-lastSnapshotAt),mode=N.isHost?'HOST':'CLIENTE';
 let direct=rtcReady(rtcGuest)&&now-rtcSnapshotAt<500;let net=N.isHost?'P2P '+[...peers.values()].filter(p=>rtcHealthy(p,now)).length+'/'+Math.max(0,N.drivers.length-1):((direct?'P2P '+Math.round(rtcRtt):'FB '+Math.round(ackMs))+'ms · RX '+hz+'Hz · J '+Math.round(jitter)+'ms');
 el('onlineBadge').textContent=mode+' · '+fps+' loop/s · '+net+(!N.isHost&&age>500?' · SINAL FRACO':'');
}
function tick(dt){
 let now=performance.now();if(!N.active){if(roomId&&currentRoomMeta?.status==='lobby'&&now-diagLast>1000){diagLast=now;for(const p of [...peers.values(),rtcGuest].filter(Boolean))if(rtcReady(p))rtcSend(p.fast,JSON.stringify({k:'ping',t:now}));renderLobby()}return}netStats(now);
 if(N.isHost&&offlineSince&&performance.now()-offlineSince>5000){abortRace('Conexão do host interrompida.');return}
 if(N.isHost){
  if(state!=='race'||ending)return;
  let humans=cars.filter(c=>c.onlineUid);let any=humans.some(c=>c.place||!c.lives);if(any&&firstFinish===null)firstFinish=time;
  if(humans.every(c=>c.place||!c.lives)||firstFinish!==null&&time-firstFinish>45||time>600){finishHost();return}
  snapshotClock+=dt;if(snapshotClock>=1/30){snapshotClock%=1/30;sendSnapshot(false)}
 }else{
  if(performance.now()-lastSnapshotAt>12000){abortRace('Host sem resposta. A partida foi encerrada.');return}
  if(state!=='race')return;
  predictLocal(dt,now);interpolateOthers(now);if(rtcReady(rtcGuest)&&now-rtcLastPing>1000){rtcLastPing=now;rtcSend(rtcGuest.fast,JSON.stringify({k:'ping',t:now}))}if(rtcReady(rtcGuest)&&now-rtcSnapshotAt<500)sendRTCInput();else if(inputBits()!==lastInputBits)sendInput(true);else if(now-lastInputSent>=180)sendInput()
 }
}
async function finishHost(){if(ending)return;ending=true;try{await sendSnapshot(true);if(roomId)await sdk.update(rr('meta'),{status:'finished'});onlineResults()}catch(e){abortRace(e.message)}}
function onlineResults(){let exportBtn=el('raceDiagResult');if(!exportBtn){exportBtn=btn('EXPORTAR DIAGNÓSTICO',exportDiagnostic);exportBtn.id='raceDiagResult';el('result').append(exportBtn)}exportBtn.hidden=false;
 N.active=false;state='result';clearControls();hideRaceBadge();el('hud').style.display=el('map').style.display=el('touch').style.display='none';el('banner').textContent='';el('result').style.display='flex';
 el('summary').textContent='CORRIDA ONLINE LIVRE · sem alteração de carreira';
 let table=el('table');table.replaceChildren();let head=document.createElement('tr');for(let t of ['POS','PILOTO','VOLTAS','TEMPO']){let th=document.createElement('th');th.textContent=t;head.append(th)}table.append(head);order().forEach((c,i)=>{let tr=document.createElement('tr');for(let t of [(i+1)+'º',c.name+(c===player?' (VOCÊ)':''),cl(Math.floor(c.progress/length),0,3)+'/3',formatRaceTime(c.finishTime??null)]){let td=document.createElement('td');td.textContent=t;tr.append(td)}table.append(tr)})
}
async function leave(show=true){
 if(stopping)return;stopping=true;roomEpoch++;let old=roomId,host=N.isHost;N.active=false;N.isHost=false;N.starting=false;joinedRace=false;roomId='';currentRoomMeta=null;roomData=null;cleanupWatch();closeRTC();clearControls();hideRaceBadge();writing=sending=false;
 const registrations=disconnects.splice(0);if(db&&old&&connected){try{await Promise.race([(async()=>{if(host){await sdk.remove(ref('lobbies/'+old)).catch(()=>{});await sdk.remove(ref('rooms/'+old))}else{await sdk.remove(ref('rooms/'+old+'/inputs/'+uid)).catch(()=>{});await sdk.remove(ref('rooms/'+old+'/requests/'+uid)).catch(()=>{})}for(let d of registrations)await d.cancel().catch(()=>{})})(),new Promise(resolve=>setTimeout(resolve,1800))])}catch(_){}}stopping=false;if(show){onlineResultMenu();showPanel()}
}
function abortRace(msg){if(stopping)return;N.active=false;state='menu';clearControls();leave(true).then(()=>status(msg))}
menu=function(){if(roomId)leave(false);hideRaceBadge();return onlineResultMenu()};
for(const event of ['pointerdown','pointerup','pointercancel','touchstart','touchend','keydown','keyup','blur'])window.addEventListener(event,()=>{if(N.active&&!N.isHost)queueMicrotask(()=>{if(rtcReady(rtcGuest)){if(inputBits()!==rtcLastInput)sendRTCInput(true)}else if(inputBits()!==lastInputBits)sendInput(true)})},{passive:true});el('onlineName').value=read('pebaRace.name');el('onlineApiKey').value=read('pebaRace.firebaseKey');
el('onlineOpen').onclick=()=>{showPanel();let invited=new URL(location.href).searchParams.get('room');if(invited)el('onlineCode').value=invited};
el('onlineCreate').onclick=()=>run(create);el('onlineList').onclick=()=>run(listRooms);el('onlineJoin').onclick=()=>run(()=>join(el('onlineCode').value));
el('onlineStart').onclick=()=>run(startHost);el('onlineBack').onclick=()=>run(async()=>{await leave(false);el('onlinePanel').style.display='none';onlineResultMenu()});
el('onlineQuit').onclick=()=>{if(confirm('Sair da corrida online?'))run(()=>leave(true))};
el('onlineInvite').onclick=()=>run(async()=>{let u=new URL(location.href);u.searchParams.set('room',roomId);try{await navigator.clipboard.writeText(u.href);status('Convite copiado.')}catch(_){el('onlineCode').value=u.href;el('onlineSetup').hidden=false;status('Copie o link de convite no campo Código.')}});
if(new URL(location.href).searchParams.has('room'))el('onlineOpen').click();
})();
