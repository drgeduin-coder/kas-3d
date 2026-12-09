import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const read=name=>readFileSync(new URL('../'+name,import.meta.url),'utf8');
const app=read('app.js'),bdc=read('bdc-ui.mjs'),html=read('index.html');
function part(src,start,end){const a=src.indexOf(start),b=src.indexOf(end,a);assert.ok(a>=0&&b>a,'source anchor '+start);return src.slice(a,b)}
function node(tag,text='',className=''){return {tag,textContent:text,className,children:[],attrs:{},classList:{toggle(k,v){this[k]=v}},append(...v){this.children.push(...v)},replaceChildren(...v){this.children=v},setAttribute(k,v){this.attrs[k]=v}}}
function find(n,p){if(p(n))return n;for(const c of n.children??[]){const r=find(c,p);if(r)return r}}
const labels=['Dashboard','Transaksi','Buku Kas','Laporan'];
test('personal has four primary tabs, owner-only settings outside nav',()=>{
 const nav=part(html,'<nav id="nav"','</nav>');
 assert.deepEqual([...nav.matchAll(/data-page="([^"]+)">([^<]+)/g)].map(m=>m[2]),labels);
 assert.match(html,/id="personalSettings"[^>]+data-owner hidden/);
 assert.doesNotMatch(nav,/data-owner|settings|funding|close|sessions/);
 const group=new Function(part(app,'function personalNavGroup(','function personalGo(')+';return personalNavGroup')();
 for(const p of ['expense','funding','history'])assert.equal(group(p),'history');
 for(const p of ['book','close','sessions'])assert.equal(group(p),'book');
});
function personalFixture({legacy=false,active=false,role='owner',closed=1}={}){
 const calls=[],view=node('view'),document={createElement:node};
 const p=active?{id:'active',session_no:2,balance:'75000',funding:'500000',expenses:'425000'}:null;
 const personalState={legacy_balance:'75000',legacy_funding:'500000',legacy_expenses:'425000'};
 const personalSessions=legacy?[]:Array.from({length:closed},(_,i)=>({session_no:i+1}));
 const button=(label,fn)=>({tag:'button',textContent:label,click:fn,children:[]});
 const deps={document,view,personalState,personalSessions,member:{role},activated:()=>!legacy,activeSession:()=>p,rupiah:v=>'Rp'+v,personalGo:x=>calls.push(x),personalActiveBook:()=>calls.push('active-book'),personalButton:button,personalEvents:()=>[],entries:()=>'',appendText:(t,x)=>view.append(node(t,x))};
 const src=part(app,'function personalSectionActions(','function activePersonalBook(')+part(app,'function personalSessionNotice(','function renderPersonalBook(');
 const api=new Function(...Object.keys(deps),src+';return {personalDashboard,personalTransactionActions,personalSessionNotice}')(...Object.values(deps));
 return {api,view,calls,button:label=>find(view,n=>n.tag==='button'&&n.textContent===label)};
}
test('personal active owner dashboard displays exact balance and opens correct actions',()=>{
 const f=personalFixture({active:true});f.api.personalDashboard();
 assert.equal(find(f.view,n=>n.className==='session-hero-balance').textContent,'Rp75000');
 f.button('Catat pengeluaran').click();f.button('Lihat Buku Kas').click();f.button('Periksa dan tutup sesi').click();
 assert.deepEqual(f.calls,['expense','active-book','close']);assert.equal(f.button('Buka Sesi 2'),undefined);
});
test('personal next session owner CTA, admin read-only waiting, legacy notice',()=>{
 const own=personalFixture();own.api.personalDashboard();own.button('Buka Sesi 2').click();assert.deepEqual(own.calls,['funding']);assert.equal(own.button('Catat pengeluaran'),undefined);
 const admin=personalFixture({role:'admin'});admin.api.personalDashboard();assert.equal(admin.button('Buka Sesi 2'),undefined);assert.equal(admin.button('Catat pengeluaran'),undefined);
 const legacy=personalFixture({legacy:true});legacy.api.personalDashboard();legacy.button('Aktifkan sistem sesi').click();assert.deepEqual(legacy.calls,['close']);
});
test('personal admin active session sees report, no owner close or funding action',()=>{
 const f=personalFixture({active:true,role:'admin'});f.api.personalDashboard();f.button('Lihat laporan penutupan').click();assert.deepEqual(f.calls,['close']);assert.equal(f.button('Periksa dan tutup sesi'),undefined);
 const actions=f.api.personalTransactionActions();assert.deepEqual(actions.children.map(n=>n.textContent),['Catat pengeluaran']);
 assert.match(app,/if\(member\.role!=='owner'\)\{appendText\('p','Tunjukkan laporan ini kepada Owner/);
});
function bdcFixture(role,page='handover'){
 const view=node('view'),nav=node('nav'),calls=[];
 const deps={h:node,btn:(label,fn)=>({tag:'button',textContent:label,click:fn,children:[],attrs:{},classList:{toggle(k,v){this[k]=v}},setAttribute(k,v){this.attrs[k]=v}}),view,nav,page,role,active:{id:'p',period_no:1,balance:'7650000',receipts:'8500000',expenses:'850000'},events:[],bookPeriodId:'',navigate:x=>calls.push(x),rupiah:v=>'Rp'+v,renderEntries:()=>node('entries')};
 const api=new Function(...Object.keys(deps),part(bdc,' function navGroup(',' function metrics(')+';return {setNav,renderDashboard,navGroup}')(...Object.values(deps));api.setNav();api.renderDashboard();
 return {api,nav,view,calls,button:label=>find(view,n=>n.tag==='button'&&n.textContent===label)};
}
test('BDC four tabs for both roles with contextual highlights',()=>{
 for(const role of ['admin','owner']){
  const f=bdcFixture(role);assert.deepEqual(f.nav.children.map(n=>n.textContent),labels);
  assert.equal(f.nav.children[2].attrs['aria-current'],'page');
  assert.equal(f.api.navGroup('expense'),'history');assert.equal(f.api.navGroup('sessions'),'book');
  assert.equal(find(f.view,n=>n.className==='session-hero-balance').textContent,'Rp7650000');
  f.button('Catat penerimaan').click();f.button('Catat pengeluaran').click();f.button('Lihat Buku Kas').click();
  assert.deepEqual(f.calls,['receipt','expense','book']);
  if(role==='owner'){f.button('Periksa penyerahan').click();assert.equal(f.calls.at(-1),'handover')}
  else assert.equal(f.button('Periksa penyerahan'),undefined);
 }
});
test('session history, closed correction and receipt proof stay reachable',()=>{
 assert.match(app,/Riwayat Sesi',\(\)=>personalGo\('sessions'\)/);
 assert.match(app,/Koreksi sesi terkunci',\(\)=>openPersonalCorrection\(p\)/);
 assert.match(bdc,/Riwayat Sesi',\(\)=>navigate\('sessions'\)/);
 assert.match(bdc,/role==='owner'&&p\.status==='CLOSED'\)view\.append\(btn\('Koreksi sesi terkunci'/);
 assert.match(bdc,/openReceipt\(r,'book'\)/);
 assert.match(bdc,/Lihat audit log/);
});
