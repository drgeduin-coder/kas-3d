import {moduleAccess,canOpen,localConfig,hostedConfig} from './module-access.mjs';
import {createBdcUI,renderCashBook} from './bdc-ui.mjs';
import {cashBook,amountInput,requestCache,rupiah,transactionDate} from './bdc-domain.mjs';
import {correctionForm} from './bdc-correction.mjs';
import {createAdminPanel} from './module-admin.mjs';
let db;
const $=id=>document.getElementById(id),view=$('view'),money=n=>new Intl.NumberFormat('id-ID',{style:'currency',currency:'IDR',maximumFractionDigits:0}).format(n),today=()=>new Intl.DateTimeFormat('sv-SE',{timeZone:'Asia/Jakarta'}).format(new Date());
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
let member=null,access={},activeModule=null,tx=[],cats=[],personalState=null,personalSessions=[],personalBookId='',page='dashboard',from=today().slice(0,7)+'-01',to=today(),busy=false,sessionEpoch=0;
const msg=s=>$('message').textContent=s||'';
function check(r){if(r.error)throw Error(r.error.message);return r.data}
async function run(fn){if(busy)return;busy=true;const epoch=sessionEpoch;msg('');try{await fn()}catch(e){msg(e.message||'Terjadi kesalahan')}finally{if(epoch!==sessionEpoch)clearSessionDisplay(true);busy=false}}
const personalRetry=requestCache();
const activated=()=>!!personalState?.activated_at;
const activeSession=()=>personalSessions.find(p=>p.status==='OPEN')||null;
async function personalAll(table,order,ascending=true){
 const all=[];for(let i=0;;i+=500){
  let q=db.from(table).select('*').order(order,{ascending});
  if(table==='personal_effective_transactions')q=q.order('id');
  const rows=check(await q.range(i,i+499));
  if(!Array.isArray(rows))throw Error('Data Kas Pribadi tidak valid.');
  all.push(...rows);if(rows.length<500)return all;
 }
}
function personalEvents(rows=tx,state=personalState,sessions=personalSessions){
 const result=rows.map(t=>({...t,amount:String(t.amount)}));
 if(state?.activated_at)result.push({id:'legacy-return',kind:'handover',transaction_date:state.legacy_closed_on,created_at:state.activated_at,amount:state.legacy_return_amount,description:'Pengembalian saldo lama kepada Owner',cancelled:false,personal_session_id:null});
 for(const p of sessions.filter(x=>x.status==='CLOSED'))result.push({id:'return-'+p.id,kind:'handover',transaction_date:p.closed_on,created_at:p.closed_at,amount:p.returned,description:'Pengembalian kepada Owner',cancelled:false,personal_session_id:p.id});
 return result.sort((a,b)=>b.transaction_date.localeCompare(a.transaction_date)||String(b.created_at??'').localeCompare(String(a.created_at??''))||a.id.localeCompare(b.id));
}
function ledgerRows(rows){return rows.map(t=>({...t,date:t.transaction_date,type:t.kind,category:cat(t),amount:String(t.amount)}))}
function verifyPersonalData(rows,state,sessions){
 const groups=new Map([['legacy',[]],...sessions.map(p=>[p.id,[]])]);
 for(const t of personalEvents(rows,state,sessions)){const g=groups.get(t.personal_session_id??'legacy');if(!g)throw Error('Sesi transaksi tidak ditemukan.');g.push({...t,date:t.transaction_date,type:t.kind})}
 const legacy=cashBook(groups.get('legacy'));
 if(legacy.debit!==BigInt(state.legacy_funding)||legacy.expenses!==BigInt(state.legacy_expenses)||legacy.handovers!==BigInt(state.legacy_return_amount??0)||legacy.balance!==BigInt(state.legacy_balance))throw Error('Saldo riwayat lama tidak cocok. Muat ulang data.');
 if((!state.activated_at&&sessions.length)||sessions.filter(p=>p.status==='OPEN').length>1)throw Error('Status sesi tidak valid.');
 for(const p of sessions){const m=cashBook(groups.get(p.id));if(m.debit!==BigInt(p.funding)||m.expenses!==BigInt(p.expenses)||m.handovers!==BigInt(p.returned)||m.balance!==BigInt(p.balance))throw Error('Ringkasan sesi tidak cocok. Muat ulang data.')}
}
async function load(){
 for(let attempt=0;attempt<2;attempt++){
  const before=check(await db.from('personal_cash_state').select('*').single());
  const nextCats=await personalAll('categories','name');
  const nextTx=await personalAll('personal_effective_transactions','transaction_date',false);
  const nextSessions=await personalAll('personal_session_summary','session_no',false);
  const after=check(await db.from('personal_cash_state').select('*').single());
  if(String(before.revision)!==String(after.revision))continue;
  verifyPersonalData(nextTx,after,nextSessions);
  cats=nextCats;tx=nextTx;personalState=after;personalSessions=nextSessions;return;
 }
 throw Error('Data kas berubah saat dimuat. Muat ulang dan coba kembali.');
}
async function personalMutate(action,data,revision,nextPage='book'){
 const params=personalRetry.params({p_action:action,p_expected_revision:revision,p_data:data});
 const res=await db.rpc('personal_cash_mutate',params);
 if(res.error){const labels={STALE_VERSION:'Data kas telah berubah. Kembali ke Buku Kas dan muat ulang sebelum mengulang tindakan.',CASH_MISMATCH:'Uang fisik tidak sama dengan saldo pembukuan.',NEGATIVE_BALANCE:'Pengeluaran melebihi saldo kas.',UNRECONCILED_HANDOVER:'Koreksi harus tetap sesuai pengembalian uang asli.',SESSION_CLOSED:'Sesi sudah ditutup.',LEGACY_LOCKED:'Riwayat lama sudah dikunci.',FUTURE_LEGACY_TRANSACTION:'Periksa transaksi lama bertanggal masa depan sebelum aktivasi.'};throw Error(labels[res.error.message]||res.error.message||'Transaksi gagal.')}
 personalRetry.clear();page=nextPage;view.textContent='Perubahan tersimpan. Memuat data terbaru...';
 try{await load();render();msg('Perubahan berhasil disimpan.')}catch{
  personalState=null;personalSessions=[];tx=[];view.textContent='Perubahan telah tersimpan, tetapi data terbaru belum dapat dimuat. Jangan mengulangi transaksi.';
  const retry=document.createElement('button');retry.textContent='Muat ulang';retry.onclick=()=>run(async()=>{await load();render()});view.append(retry);
  throw Error('Perubahan tersimpan. Muat ulang data.');
 }
}
const bdc=createBdcUI({root:$('bdcApp'),run,msg,today,isBusy:()=>busy});
const adminPanel=createAdminPanel({root:$('adminPanel'),run,msg,isBusy:()=>busy});
function moduleIcon(key){const ns='http://www.w3.org/2000/svg',svg=document.createElementNS(ns,'svg');svg.setAttribute('viewBox','0 0 24 24');svg.setAttribute('aria-hidden','true');svg.setAttribute('class','module-icon');const p=document.createElementNS(ns,'path');p.setAttribute('fill','none');p.setAttribute('stroke','currentColor');p.setAttribute('stroke-width','1.8');p.setAttribute('stroke-linejoin','round');p.setAttribute('d',key==='personal'?'M3 6h16a2 2 0 0 1 2 2v11H5a2 2 0 0 1-2-2V6zm18 5h-6v4h6M3 6l15-3v3':'M4 21V4h16v17M2 21h20M9 21v-6h6v6M12 7v5M9.5 9.5h5');svg.append(p);return svg}
function clearModule(){bdc.clear();adminPanel.clear();activeModule=null;view.innerHTML='';tx=[];cats=[];personalState=null;personalSessions=[];personalBookId='';personalRetry.clear();page='dashboard';from=today().slice(0,7)+'-01';to=today();$('app').hidden=true;$('bdcApp').hidden=true;$('home').hidden=true;document.body.removeAttribute('data-module')}
function clearSessionDisplay(showLogin=false){clearModule();member=null;access={};$('moduleCards').replaceChildren();$('launcher').hidden=true;$('identity').textContent='';$('logout').hidden=true;$('login').hidden=!showLogin}
function invalidateSession(){sessionEpoch++;clearSessionDisplay(true);msg('Sesi berakhir. Silakan masuk kembali.')}
function observeAuth(){db.auth.onAuthStateChange((event,session)=>{if(event==='SIGNED_OUT'||(member&&session?.user?.id!==member.user_id))invalidateSession()})}
async function verifyCurrentAccess(){const epoch=sessionEpoch;try{const session=check(await db.auth.getSession()).session;if(epoch!==sessionEpoch)return false;if(!session||session.user.id!==member?.user_id){await boot();return false}const fresh=check(await db.from('members').select('*').eq('user_id',session.user.id).maybeSingle());const rows=fresh?.active?check(await db.from('module_memberships').select('module_id,role').eq('user_id',session.user.id)):[];if(epoch!==sessionEpoch)return false;const next=moduleAccess(fresh,rows);if(!fresh?.active||['personal','bdc'].some(k=>access[k]!==next[k])){await boot();msg('Hak akses diperbarui. Silakan pilih modul kembali.');return false}member={...fresh,role:activeModule==='personal'?next.personal:fresh.role};return true}catch(e){if(epoch===sessionEpoch){clearSessionDisplay(true);msg('Sesi atau hak akses tidak dapat diverifikasi. Silakan masuk kembali.')}return false}}
function showLauncher(){clearModule();$('launcher').hidden=false;const cards=$('moduleCards');cards.replaceChildren();for(const [key,label,desc] of [['personal','Kas Pribadi 3D','Pembukuan kas keluarga'],['bdc','Kas Tunai BDC','Pembukuan kas klinik']]){if(!canOpen(access,key))continue;const b=document.createElement('button');b.type='button';b.className='module-card '+key;b.dataset.module=key;const title=document.createElement('strong');title.textContent=label;const caption=document.createElement('span');caption.textContent=desc;b.append(moduleIcon(key),title,caption);cards.append(b)}if(!cards.children.length)msg('Akun belum memiliki akses modul.');adminPanel.mount(db,access)}
async function openModule(key){if(!await verifyCurrentAccess())return;const epoch=sessionEpoch;if(!canOpen(access,key))throw Error('Akses modul tidak tersedia.');clearModule();if(key==='personal'){member={...member,role:access.personal};await load();if(epoch!==sessionEpoch)return;$('app').hidden=false;document.querySelectorAll('[data-owner]').forEach(x=>x.hidden=member.role!=='owner');render()}else{await bdc.mount(db,access.bdc,member.user_id);if(epoch!==sessionEpoch)return;$('bdcApp').hidden=false}activeModule=key;document.body.dataset.module=key;$('launcher').hidden=true;$('home').hidden=false}
async function boot(){const epoch=sessionEpoch;clearSessionDisplay();const session=check(await db.auth.getSession()).session;if(epoch!==sessionEpoch)return;$('login').hidden=!!session;$('logout').hidden=!session;if(!session)return;const fresh=check(await db.from('members').select('*').eq('user_id',session.user.id).maybeSingle());if(epoch!==sessionEpoch)return;if(!fresh?.active){msg('Akun belum diaktifkan oleh pemilik.');return}const rows=check(await db.from('module_memberships').select('module_id,role').eq('user_id',session.user.id));if(epoch!==sessionEpoch)return;member=fresh;access=moduleAccess(member,rows);$('identity').textContent=member.display_name;showLauncher()}
$('moduleCards').onclick=e=>{const key=e.target.closest('[data-module]')?.dataset.module;if(key)run(()=>openModule(key))};
$('home').onclick=()=>{if(busy||!member)return;if((view.querySelector('form')||bdc.isEditing())&&!confirm('Kembali ke Home? Perubahan yang belum disimpan akan hilang.'))return;msg('');run(boot)};
$('loginForm').onsubmit=e=>{e.preventDefault();run(async()=>{let f=new FormData(e.target);check(await db.auth.signInWithPassword({email:f.get('email'),password:f.get('password')}));e.target.reset();await boot()})};$('logout').onclick=()=>run(async()=>{check(await db.auth.signOut());await boot()});
$('nav').onclick=e=>{if(busy||activeModule!=='personal')return;const p=e.target.closest('[data-page]')?.dataset.page;if(p)personalGo(p)};
$('personalSettings').onclick=()=>{if(!busy&&activeModule==='personal'&&member?.role==='owner')personalGo('settings')};
const live=()=>personalEvents().filter(t=>!t.cancelled),sum=(a,k)=>a.filter(t=>t.kind===k).reduce((n,t)=>n+BigInt(t.amount),0n),balance=a=>sum(a,'funding')-sum(a,'expense')-sum(a,'handover'),period=()=>live().filter(t=>t.transaction_date>=from&&t.transaction_date<=to),cat=t=>t.kind==='handover'?'Pengembalian Owner':t.kind==='funding'?'Isi kas':cats.find(c=>c.id===t.category_id)?.name||'Kategori tidak tersedia';
function editablePersonal(t){return !!t&&!t.cancelled&&t.kind!=='handover'&&(member.role==='owner'||t.kind==='expense')&&(!activated()?t.personal_session_id==null:!!activeSession()&&t.personal_session_id===activeSession().id)}
function cancellablePersonal(t){return member.role==='owner'&&editablePersonal(t)&&(!activated()||t.kind==='expense')}
function sessionLabel(t){return t.personal_session_id?'Sesi '+(personalSessions.find(p=>p.id===t.personal_session_id)?.session_no??'?'):'Riwayat lama'}
function personalButton(label,action,secondary=false){const b=document.createElement('button');b.type='button';b.textContent=label;if(secondary)b.className='secondary';b.onclick=()=>{if(!busy)action()};return b}
function personalNavGroup(p){return ['expense','funding','history'].includes(p)?'history':['book','sessions','close'].includes(p)?'book':p}
function personalGo(next){
 if(busy||!personalState||!member)return;
 if(next==='settings'&&member.role!=='owner')return;
 if(view.querySelector('form')&&!confirm('Tinggalkan formulir ini? Perubahan yang belum disimpan akan hilang.'))return;
 page=next;msg('');render();
}
function personalActiveBook(){personalBookId=activeSession()?.id??(activated()?personalSessions[0]?.id??'legacy':'legacy');personalGo('book')}
function personalSectionActions(items){const box=document.createElement('div');box.className='workflow-actions';for(const [label,fn,secondary] of items)box.append(personalButton(label,fn,secondary));return box}
function personalTransactionActions(){
 const items=[];
 if(!activated()||activeSession())items.push(['Catat pengeluaran',()=>personalGo('expense')]);
 if(member.role==='owner'&&(!activated()||!activeSession()))items.push([activated()?'Buka sesi baru':'Isi kas lama',()=>personalGo('funding'),items.length>0]);
 return personalSectionActions(items);
}
function personalDashboard(){
 const p=activeSession(),legacy=!activated(),amount=p?BigInt(p.balance):legacy?BigInt(personalState.legacy_balance):0n;
 const funding=p?BigInt(p.funding):legacy?BigInt(personalState.legacy_funding):0n;
 const expenses=p?BigInt(p.expenses):legacy?BigInt(personalState.legacy_expenses):0n;
 const hero=document.createElement('section');hero.className='session-hero';
 const heading=document.createElement('div');heading.className='session-hero-label';
 heading.textContent=p?'Sesi '+p.session_no+' · Aktif':legacy?'Pembukuan lama · Belum diaktifkan':'Tidak ada sesi aktif';
 const label=document.createElement('span');label.textContent='Sisa uang kas';
 const saldo=document.createElement('strong');saldo.className='session-hero-balance';saldo.textContent=rupiah(amount);
 const stats=document.createElement('div');stats.className='session-hero-stats';
 for(const [k,v] of [['Modal kas',funding],['Pengeluaran',expenses]]){const item=document.createElement('div'),caption=document.createElement('span'),value=document.createElement('b');caption.textContent=k;value.textContent=rupiah(v);item.append(caption,value);stats.append(item)}
 hero.append(heading,label,saldo,stats);
 if(p&&funding>0n){const percentage=Number(expenses*1000n/funding)/10;const progress=document.createElement('progress');progress.max=100;progress.value=Math.min(100,Math.max(0,percentage));progress.setAttribute('aria-label','Persentase modal digunakan');const text=document.createElement('small');text.textContent=percentage.toLocaleString('id-ID',{maximumFractionDigits:1})+'% modal telah digunakan';hero.append(progress,text)}
 view.replaceChildren(hero);
 const notice=personalSessionNotice();if(notice)view.append(notice);
 const actions=[];
 if(legacy||p)actions.push(['Catat pengeluaran',()=>personalGo('expense')]);
 actions.push(['Lihat Buku Kas',personalActiveBook,actions.length>0]);
 view.append(personalSectionActions(actions));
 if(p){const box=document.createElement('div');box.className='panel workflow-close';const title=document.createElement('h3'),desc=document.createElement('p');title.textContent=member.role==='owner'?'Penutupan sesi':'Laporan untuk Owner';desc.textContent='Periksa pengeluaran dan sisa kas '+rupiah(amount)+'.';box.append(title,desc,personalButton(member.role==='owner'?'Periksa dan tutup sesi':'Lihat laporan penutupan',()=>personalGo('close'),true));view.append(box)}
 appendText('h3','Transaksi terakhir');const latest=personalEvents().filter(t=>!t.cancelled&&(p?t.personal_session_id===p.id:legacy?t.personal_session_id===null:true)).slice(0,5);
 const recent=document.createElement('div');recent.innerHTML=entries(latest);view.append(recent,personalButton('Lihat semua transaksi',()=>personalGo('history'),true));
}
function activePersonalBook(id){return cashBook(ledgerRows(personalEvents().filter(t=>(t.personal_session_id??'legacy')===id)))}
function selectedPersonalBook(){return personalSessions.find(p=>p.id===personalBookId)?.id??(personalBookId==='legacy'?'legacy':activeSession()?.id??personalSessions[0]?.id??'legacy')}
function appendText(tag,text){const n=document.createElement(tag);n.textContent=text;view.append(n);return n}
function filters(){return '<div class="filters"><label>Dari<input id="from" type="date" value="'+from+'"></label><label>Sampai<input id="to" type="date" value="'+to+'"></label></div>'}
function chart(rows){
  const total=sum(rows,'expense'), colors=['#18877c','#467eaf','#d18b32','#945aa4','#c45b63','#557d44','#65758a','#a47748'];
  if(!total)return '<div class="panel"><h3>Pengeluaran per kategori</h3>Belum ada pengeluaran</div>';
  const parts=cats.map((c,i)=>({name:c.name,n:sum(rows.filter(t=>t.category_id===c.id),'expense'),color:colors[i%colors.length]})).sort((a,b)=>a.n===b.n?0:a.n>b.n?-1:1);
  let offset=0n;
  const pct=n=>Number(n)*100/Number(total);
  const segments=parts.filter(x=>x.n>0).map(x=>{const start=offset;offset+=x.n;return x.color+' '+pct(start)+'% '+pct(offset)+'%'});
  return '<div class="panel"><h3>Pengeluaran per kategori</h3><div class="composition" style="display:flex;flex-wrap:wrap;align-items:center;justify-content:center;gap:24px;padding:16px 0"><div role="img" aria-label="Diagram komposisi pengeluaran" style="width:220px;height:220px;flex:0 0 220px;border-radius:50%;background:conic-gradient('+segments.join(',')+');display:grid;place-items:center"><div style="background:white;border-radius:50%;width:70%;height:70%;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:8px"><small>Total pengeluaran</small><strong style="font-size:16px">'+money(total)+'</strong></div></div><div style="flex:1 1 220px;min-width:0">'+parts.filter(x=>x.n>0).map(x=>'<div style="display:flex;align-items:flex-start;gap:10px;padding:8px 0"><span aria-hidden="true" style="width:12px;height:12px;margin-top:5px;border-radius:3px;flex-shrink:0;background:'+x.color+'"></span><div style="flex:1;overflow-wrap:anywhere"><b>'+esc(x.name)+'</b><div style="font-size:14px">'+money(x.n)+'</div></div><strong>'+ pct(x.n).toFixed(1).replace('.',',')+'%</strong></div>').join('')+'</div></div><h3>Rincian kategori</h3>'+parts.map(x=>'<div>'+esc(x.name)+' · '+money(x.n)+' ('+pct(x.n).toFixed(1).replace('.',',')+'%)</div><div class="bar"><i style="width:'+pct(x.n)+'%;background:'+x.color+'"></i></div>').join('')+'</div>';
}
function entries(rows,actions=false){return '<div class="panel">'+(rows.length?rows.map(t=>'<div class="entry"><div><b>'+esc(t.description)+'</b><small>'+esc(t.transaction_date)+' · '+esc(cat(t))+' · '+esc(sessionLabel(t))+(t.cancelled?' · Dibatalkan':activated()&&t.personal_session_id!==activeSession()?.id&&t.kind!=='handover'?' · Terkunci':'')+'</small></div><span class="amount '+(t.kind==='funding'?'in':'out')+'">'+(t.kind==='funding'?'+':'-')+money(BigInt(t.amount))+'</span>'+(actions&&editablePersonal(t)?'<div><button class="secondary" data-edit="'+esc(t.id)+'">Edit</button> '+(cancellablePersonal(t)?'<button data-cancel="'+esc(t.id)+'">Batalkan</button>':'')+'</div>':'')+'</div>').join(''):'Belum ada transaksi')+'</div>'}
function personalSessionNotice(){
 const box=document.createElement('div');box.className='panel personal-session-notice';
 const head=document.createElement('h3'),detail=document.createElement('p');
 if(!activated()){
  head.textContent='Sistem sesi belum aktif';
  detail.textContent='Isi kas dan pengeluaran saat ini masih masuk riwayat lama, bukan Sesi 1. '+(member.role==='owner'?'Cocokkan saldo lama '+rupiah(personalState.legacy_balance)+' dan konfirmasi pengembalian fisik sebelum membuka Sesi 1.':'Minta Owner menyelesaikan rekonsiliasi saldo lama sebelum memulai Sesi 1.');
  box.append(head,detail,personalButton(member.role==='owner'?'Aktifkan sistem sesi':'Lihat saldo untuk rekonsiliasi',()=>personalGo('close')));
 }else if(!activeSession()){
  const next=personalSessions.length?Math.max(...personalSessions.map(p=>p.session_no))+1:1;
  head.textContent='Sesi '+next+' belum dibuka';
  detail.textContent=member.role==='owner'?'Berikan modal baru kepada Admin, lalu buka sesi berikutnya.':'Tunggu Owner membuka sesi baru sebelum mencatat pengeluaran.';
  box.append(head,detail);
  if(member.role==='owner')box.append(personalButton('Buka Sesi '+next,()=>personalGo('funding')));
 }else return null;
 return box;
}
function renderPersonalBook(){
 personalBookId=selectedPersonalBook();const p=personalSessions.find(x=>x.id===personalBookId),model=activePersonalBook(personalBookId);
 view.innerHTML='<h2>Buku Kas Pribadi per Sesi</h2><label>Pilih sesi<select id="personal-book-session">'+personalSessions.map(x=>'<option value="'+esc(x.id)+'">Sesi '+x.session_no+' · '+(x.status==='OPEN'?'Aktif':'Ditutup')+'</option>').join('')+'<option value="legacy">Riwayat sebelum sistem sesi</option></select></label>';
 $('personal-book-session').value=personalBookId;
 $('personal-book-session').onchange=e=>{personalBookId=e.target.value;render()};
 appendText('p',p?'Dibuka '+p.opened_on+(p.closed_on?' · Ditutup '+p.closed_on:''):(activated()?'Riwayat lama telah direkonsiliasi dan dikunci.':'Riwayat lama, belum memakai sesi.'));
 const notice=personalSessionNotice();if(notice)view.append(notice);
 view.append(personalSectionActions([['Riwayat Sesi',()=>personalGo('sessions'),true]]),renderCashBook(model));
 if(p?.status==='OPEN'){appendText('h3','Uang yang harus dikembalikan: '+rupiah(model.balance));view.append(personalButton('Pemeriksaan penutupan',()=>personalGo('close')))}
 if(p?.status==='CLOSED'&&member.role==='owner'){
  appendText('p','Saat tutup: modal '+rupiah(p.original_funding)+', pengeluaran '+rupiah(p.original_expenses)+'. Pengembalian asli tetap '+rupiah(p.returned)+'.');
  view.append(personalButton('Koreksi sesi terkunci',()=>openPersonalCorrection(p),true));
 }
}
function openPersonalCorrection(p){
 if(member.role!=='owner'||p.status!=='CLOSED')return;
 const rows=ledgerRows(personalEvents().filter(t=>t.personal_session_id===p.id)).map(r=>({...r,period_id:p.id,transaction_no:r.date,type:r.type==='funding'?'receipt':r.type}));
 view.replaceChildren(correctionForm({period:{id:p.id,period_no:p.session_no,version:personalState.revision,handovers:p.returned},rows,submit:d=>run(()=>personalMutate('correct',{session_id:d.p_period_id,changes:d.p_changes,reason:d.p_reason,confirm:d.p_confirm},d.p_expected_version)),back:()=>personalGo('book')}));
}
function renderPersonalSessions(){
 view.innerHTML='<h2>Riwayat Sesi Kas Pribadi</h2>';view.append(personalButton('Kembali ke Buku Kas',()=>personalGo('book'),true));
 if(!personalSessions.length)appendText('p','Belum ada sesi baru.');
 for(const p of personalSessions){
  const box=document.createElement('div');box.className='panel';
  const head=document.createElement('h3');head.textContent='Sesi '+p.session_no+' · '+(p.status==='OPEN'?'Aktif':'Ditutup');
  const detail=document.createElement('p');detail.textContent='Modal '+rupiah(p.funding)+' | Pengeluaran '+rupiah(p.expenses)+' | Dikembalikan '+rupiah(p.returned)+' | Sisa '+rupiah(p.balance);
  box.append(head,detail,personalButton('Lihat Buku Kas',()=>{personalBookId=p.id;personalGo('book')},true));view.append(box);
 }
 view.append(personalButton('Riwayat sebelum sesi',()=>{personalBookId='legacy';personalGo('book')},true));
}
function renderPersonalClose(){
 const legacy=!activated(),p=activeSession();
 view.innerHTML='<h2>'+(legacy?'Rekonsiliasi saldo lama':'Penutupan Sesi Kas Pribadi')+'</h2>';view.append(personalButton('Kembali ke Buku Kas',()=>personalGo('book'),true));
 if(!legacy&&!p){appendText('p','Tidak ada sesi aktif. Owner dapat membuka sesi baru.');if(member.role==='owner')view.append(personalButton('Buka sesi baru',()=>personalGo('funding')));return}
 const expected=BigInt(legacy?personalState.legacy_balance:p.balance),revision=personalState.revision;
 appendText('p',legacy?'Riwayat lama tidak dipindahkan atau dihapus. Cocokkan uang fisik dan kembalikan saldo lama kepada Owner sebelum membuka Sesi 1.':'Sesi '+p.session_no+' · Periksa seluruh pengeluaran dan cocokkan uang fisik.');
 view.append(renderCashBook(activePersonalBook(legacy?'legacy':p.id)));
 appendText('h3','Uang yang harus diterima Owner: '+rupiah(expected));
 if(member.role!=='owner'){appendText('p','Tunjukkan laporan ini kepada Owner. Hanya Owner dapat mengonfirmasi penutupan.');return}
 if(expected<0n){appendText('p','Saldo negatif harus direkonsiliasi terlebih dahulu. Penutupan tidak tersedia.');return}
 const f=document.createElement('form');f.id='personal-close-form';
 f.innerHTML='<label>Uang fisik yang diterima (Rp)<input name="amount" type="text" inputmode="numeric" pattern="[0-9]+" required></label><p class="bdc-difference">Selisih: belum diisi</p><label class="bdc-check"><input type="checkbox" name="confirm" required> Saya telah memeriksa laporan dan menerima seluruh sisa uang.</label><button>Konfirmasi '+(legacy?'rekonsiliasi saldo lama':'penutupan sesi')+'</button>';
 const input=f.elements.namedItem('amount'),diff=f.querySelector('.bdc-difference'),submit=f.querySelector('button');submit.disabled=true;
 const refresh=()=>{try{const n=BigInt(amountInput(input.value,{handover:true}));diff.textContent='Selisih: '+rupiah(n-expected);submit.disabled=n!==expected||!f.elements.namedItem('confirm').checked}catch{diff.textContent='Selisih: nominal belum valid';submit.disabled=true}};
 f.oninput=refresh;f.onchange=refresh;
 f.onsubmit=e=>{e.preventDefault();if(busy)return;run(async()=>{const amount=amountInput(input.value,{handover:true});if(BigInt(amount)!==expected||!f.elements.namedItem('confirm').checked)throw Error('Jumlah fisik harus sama dengan saldo dan konfirmasi wajib dicentang.');if(!confirm(legacy?'Saldo lama akan dikunci tanpa menghapus transaksi. Lanjutkan?':'Tutup sesi ini dan kunci semua transaksinya?'))return;personalBookId=legacy?'legacy':p.id;await personalMutate(legacy?'activate':'close',{...(legacy?{}:{session_id:p.id}),amount,confirm:true},revision,'book')})};
 view.append(f);
}
function renderOpenSession(){
 if(member.role!=='owner')return;
 view.innerHTML='<h2>Buka Sesi Baru</h2>';view.append(personalButton('Kembali ke Transaksi',()=>personalGo('history'),true));
 const p=activeSession();if(p){appendText('p','Sesi '+p.session_no+' masih aktif. Tutup sesi tersebut sebelum menyerahkan modal baru.');view.append(personalButton('Periksa sesi aktif',()=>personalGo('close')));return}
 const revision=personalState.revision,f=document.createElement('form');f.id='personal-open-form';
 appendText('p','Sesi dimulai hari ini (WIB) dengan satu penyerahan modal dari Owner.');
 f.innerHTML='<label>Modal yang diberikan (Rp)<input type="text" name="amount" inputmode="numeric" pattern="[0-9]+" required></label><label>Catatan (opsional)<textarea name="note" maxlength="2000"></textarea></label><button>Buka sesi</button>';
 f.onsubmit=e=>{e.preventDefault();if(busy)return;run(async()=>{const data=new FormData(f),amount=amountInput(data.get('amount'));if(!confirm('Konfirmasi bahwa modal ini sudah diberikan kepada Admin?'))return;personalBookId='';await personalMutate('open',{amount,note:data.get('note')||''},revision,'book')})};view.append(f);
}
function render(){if(!personalState){view.textContent='Data kas belum tersedia. Muat ulang.';view.append(personalButton('Muat ulang',()=>run(async()=>{await load();render()})));return}document.querySelectorAll('#nav [data-page]').forEach(b=>{const selected=b.dataset.page===personalNavGroup(page);b.classList.toggle('active',selected);if(selected)b.setAttribute('aria-current','page');else b.removeAttribute('aria-current')});if(page==='dashboard'){personalDashboard();return}if(page==='book'){renderPersonalBook();return}if(page==='sessions'){renderPersonalSessions();return}if(page==='close'){renderPersonalClose();return}if(page==='funding'&&activated()){renderOpenSession();return}if(page==='expense'||page==='funding'){form(page);return}if(page==='settings'){if(member.role!=='owner')return;view.innerHTML='<h2>Kategori</h2><form id="category"><label>Nama kategori<input name="name" required maxlength="100"></label><button>Tambah kategori</button></form><div class="panel">'+cats.map(c=>'<div class="entry">'+esc(c.name)+' <button class="secondary" data-cat="'+c.id+'">Ubah nama</button></div>').join('')+'</div>';$('category').onsubmit=e=>{e.preventDefault();run(async()=>{check(await db.from('categories').insert({name:new FormData(e.target).get('name').trim()}));await load();render()})};return}
let rows=period();if(page==='history'){view.innerHTML='<h2>Transaksi</h2>'+filters()+entries(personalEvents().filter(t=>t.transaction_date>=from&&t.transaction_date<=to),true);view.insertBefore(personalTransactionActions(),view.querySelector('.filters'));if(activated()&&!activeSession()&&member.role!=='owner'){const notice=personalSessionNotice();if(notice)view.insertBefore(notice,view.querySelector('.filters'))}}else{let initial=balance(live().filter(t=>t.transaction_date<from));view.innerHTML='<h2>'+(page==='dashboard'?'Ringkasan kas':'Laporan kas')+'</h2><p>'+esc(activated()?(activeSession()?'Sesi '+activeSession().session_no+' aktif':'Belum ada sesi aktif'):'Riwayat lama · sistem sesi belum diaktifkan')+'</p>'+filters()+'<div class="metrics">'+[['Saldo kas saat ini',balance(live())],['Saldo awal periode',initial],['Kas masuk',sum(rows,'funding')],['Pengeluaran',sum(rows,'expense')],['Pengembalian Owner',sum(rows,'handover')],['Saldo akhir periode',initial+balance(rows)]].map(([k,v])=>'<div class="metric">'+k+'<strong>'+money(v)+'</strong></div>').join('')+'</div>'+chart(rows)+(page==='report'?'<button id="export">Unduh CSV (Excel)</button>':'')+'<h3>Transaksi '+(page==='dashboard'?'terakhir':'periode')+'</h3>'+entries(page==='dashboard'?rows.slice(0,5):rows)}
for(const id of ['from','to'])$(id).onchange=()=>{let a=$('from').value,b=$('to').value;if(!a||!b||a>b){msg('Periode tidak valid');return}from=a;to=b;msg('');render()};if($('export'))$('export').onclick=exportCsv}
function renderPersonalEdit(t){form(t.kind,t)}
function form(kind,t=null){if(kind==='funding'&&member.role!=='owner')return;if(t&&!editablePersonal(t)){msg('Transaksi tidak dapat diubah.');return}const p=activeSession(),revision=personalState.revision;if(activated()&&!p){view.innerHTML='<h2>Belum ada sesi aktif</h2><p>Owner harus membuka sesi baru sebelum pengeluaran dapat dicatat.</p>';return}view.innerHTML='<h2>'+(t?'Edit transaksi':kind==='expense'?'Catat pengeluaran':'Isi kas')+'</h2><form id="transaction"><label>Tanggal<input type="date" name="transaction_date" required value="'+esc(t?.transaction_date||today())+'"></label>'+(kind==='expense'?'<label>Kategori<select name="category_id" required><option value="">Pilih kategori</option>'+cats.filter(c=>c.active||c.id===t?.category_id).map(c=>'<option value="'+c.id+'" '+(c.id===t?.category_id?'selected':'')+'>'+esc(c.name)+'</option>').join('')+'</select></label>':'')+'<label>Keterangan<input name="description" required maxlength="500" value="'+esc(t?.description||'')+'"></label><label>Jumlah (Rp)<input type="number" inputmode="numeric" min="1" max="1000000000000" step="1" name="amount" required value="'+esc(t?.amount||'')+'"></label><label>Catatan<textarea name="note" maxlength="2000">'+esc(t?.note||'')+'</textarea></label><button>Simpan</button></form>';view.insertBefore(personalButton('Kembali ke Transaksi',()=>personalGo('history'),true),$('transaction'));if(!activated()){const notice=personalSessionNotice();if(notice)view.insertBefore(notice,$('transaction'))}if(activated()){const date=$('transaction').elements.namedItem('transaction_date');date.min=p.opened_on;date.max=kind==='funding'?p.opened_on:today()}$('transaction').onsubmit=e=>{e.preventDefault();run(async()=>{let f=new FormData(e.target),data={transaction_date:f.get('transaction_date'),category_id:f.get('category_id')||null,description:f.get('description').trim(),amount:Number(f.get('amount')),note:f.get('note')};if(activated()){
 const amount=amountInput(f.get('amount')),date=transactionDate(data.transaction_date,{opened_on:p.opened_on},today());
 personalBookId=p.id;await personalMutate(t?'edit':'create',{session_id:p.id,...(t?{transaction_id:t.id}:{}),date,amount,description:data.description,category_id:data.category_id,note:data.note},revision,'book');return;
 }if(t)check(await db.from('transactions').update(data).eq('id',t.id).eq('updated_at',t.updated_at).select('id').single());else check(await db.from('transactions').insert({...data,kind}));await load();page='history';render()})}}
view.onclick=e=>{let d=e.target.dataset;if(busy||activeModule!=='personal')return;if(d.edit){let t=tx.find(x=>x.id===d.edit);if(editablePersonal(t)){page=t.kind;renderPersonalEdit(t)}}if(d.cancel&&cancellablePersonal(tx.find(x=>x.id===d.cancel))&&confirm('Batalkan transaksi ini?'))run(async()=>{let t=tx.find(x=>x.id===d.cancel);if(activated()){personalBookId=t.personal_session_id;await personalMutate('cancel',{session_id:t.personal_session_id,transaction_id:t.id},personalState.revision,'book');return}check(await db.from('transactions').update({cancelled:true}).eq('id',t.id).eq('updated_at',t.updated_at).select('id').single());await load();render()});if(d.cat){let c=cats.find(x=>x.id===d.cat),name=prompt('Nama kategori',c.name);if(name?.trim())run(async()=>{check(await db.from('categories').update({name:name.trim()}).eq('id',c.id).select('id').single());await load();render()})}};
function exportCsv(){let quote=v=>'"'+String(v??'').replace(/^[=+@\-\t\r]/,"'$&").replaceAll('"','""')+'"';let lines=[['Tanggal','Jenis','Kategori','Keterangan','Jumlah','Catatan','Sesi'],...period().map(t=>[t.transaction_date,t.kind==='expense'?'Pengeluaran':t.kind==='handover'?'Pengembalian Owner':'Isi kas',cat(t),t.description,t.amount,t.note,sessionLabel(t)])];let url=URL.createObjectURL(new Blob(['\ufeff'+lines.map(r=>r.map(quote).join(';')).join('\r\n')],{type:'text/csv;charset=utf-8'}));let a=document.createElement('a');a.href=url;a.download='Kas-3D-'+from+'-'+to+'.csv';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000)}
const googleButton=$('googleLogin');if(googleButton)googleButton.onclick=()=>run(async()=>{check(await db.auth.signInWithOAuth({provider:'google',options:{redirectTo:new URL('./',location.href).href}}))});
window.addEventListener('focus',()=>{if(!member)return;run(async()=>{if(!await verifyCurrentAccess())return;const epoch=sessionEpoch;if(activeModule==='bdc'&&!bdc.isEditing()){await bdc.refresh();return}const canRefresh=()=>activeModule==='personal'&&member&&!$('transaction')&&['dashboard','history','report','book','sessions'].includes(page)&&!view.querySelector('form');if(canRefresh()){const before=page;await load();if(epoch===sessionEpoch&&canRefresh()&&page===before)render()}})});if('serviceWorker'in navigator&&['127.0.0.1','localhost'].includes(location.hostname))navigator.serviceWorker.register('./sw.js').catch(()=>{});$('login').hidden=true;run(async()=>{const cfg=['127.0.0.1','localhost'].includes(location.hostname)?localConfig(globalThis.CASH_MANAGER_CONFIG,location.hostname):hostedConfig(globalThis.CASH_MANAGER_CONFIG,location.hostname);const {createClient}=await import('https://esm.sh/@supabase/supabase-js@2.49.4');db=createClient(cfg.url,cfg.key);observeAuth();await boot()});