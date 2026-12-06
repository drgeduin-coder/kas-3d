import {createBdcUI} from '../bdc-ui.mjs';
const day='2026-12-06';
const root=document.getElementById('bdc'),message=document.getElementById('message');
let busy=false,calls=[],errors=[];
function msg(s){message.textContent=s||''}
async function run(fn){if(busy)return;busy=true;try{await fn()}catch(e){msg(e.message);errors.push(e.message)}finally{busy=false}}
let data={bdc_period_summary:[{id:'p1',period_no:1,status:'OPEN',version:1,opened_on:day,receipts:'0',expenses:'0',handovers:'0',balance:'0',entry_count:0}],bdc_cash_transactions:[],bdc_cash_handovers:[]};
const db={from(table){return{select(){return this},order(){return this},range(a,b){return Promise.resolve({data:structuredClone(data[table].slice(a,b+1)),error:null})}}},async rpc(name,p){if(name!=='bdc_mutate')throw Error('Wrong RPC');calls.push(p);const open=data.bdc_period_summary.find(x=>x.status==='OPEN');if(p.p_period_id!==open.id||p.p_expected_version!==open.version)throw Error('Stale fixture request');if(p.p_operation==='create'){const id='t'+calls.length,amount=Number(p.p_amount);data.bdc_cash_transactions.push({id,period_id:open.id,kind:p.p_kind,transaction_date:p.p_date,amount,description:p.p_description,cashier:p.p_cashier,note:p.p_note,created_by:'synthetic-user',created_at:day+'T10:00:00Z',cancelled:false});open.version++;open.entry_count++;open.receipts=String(BigInt(open.receipts)+(p.p_kind==='receipt'?BigInt(amount):0n));open.expenses=String(BigInt(open.expenses)+(p.p_kind==='expense'?BigInt(amount):0n));open.balance=String(BigInt(open.receipts)-BigInt(open.expenses));return {data:{transaction_id:id},error:null}}if(p.p_operation==='handover'){if(p.p_amount!==open.balance||!p.p_confirm)throw Error('Bad handover payload');data.bdc_cash_handovers.push({id:'h1',period_id:open.id,handover_date:p.p_date,note:p.p_note,confirmed_by:'synthetic-owner',confirmed_at:day+'T11:00:00Z'});open.status='CLOSED';open.version++;open.handovers=p.p_amount;open.balance='0';data.bdc_period_summary.unshift({id:'p2',period_no:2,status:'OPEN',version:1,opened_on:day,receipts:'0',expenses:'0',handovers:'0',balance:'0',entry_count:0});return {data:{next_period_id:'p2'},error:null}}throw Error('Unexpected fixture mutation')}};
const ui=createBdcUI({root,run,msg,today:()=>day,isBusy:()=>busy});
function ok(v,label){if(!v)throw Error(label)}
function nav(text){const b=[...root.querySelectorAll('nav button')].find(x=>x.textContent===text);ok(b,'Missing nav '+text);b.click()}
function set(f,name,v){f.elements.namedItem(name).value=v}
async function wait(){for(let n=0;n<100&&busy;n++)await new Promise(r=>setTimeout(r,10));ok(!busy,'UI busy timeout')}
window.confirm=()=>true;
try{
 await ui.mount(db,'owner');ok(root.textContent.includes('Periode aktif #1'),'Owner dashboard absent');
 nav('Penerimaan');let f=root.querySelector('form');set(f,'amount','12500000');set(f,'description','<img src=x onerror=alert(1)>');set(f,'cashier','Kasir sintetis');set(f,'note','Pagi');f.requestSubmit();await wait();ok(calls.length===1&&calls[0].p_kind==='receipt'&&calls[0].p_amount==='12500000'&&calls[0].p_cashier==='Kasir sintetis'&&calls[0].p_request_id,'Receipt payload mismatch');ok(!root.querySelector('img')&&root.textContent.includes('<img src=x onerror=alert(1)>'),'Unsafe HTML rendering');
 nav('Pengeluaran');f=root.querySelector('form');set(f,'amount','2750000');set(f,'description','Bahan klinik');f.requestSubmit();await wait();ok(calls.length===2&&calls[1].p_kind==='expense','Expense payload mismatch');
 nav('Penyerahan');f=root.querySelector('form');set(f,'amount','9750001');f.elements.namedItem('confirm').checked=true;f.requestSubmit();await wait();ok(calls.length===2&&message.textContent.includes('harus sama'),'Mismatch reached API');set(f,'amount','9750000');set(f,'note','Diterima sintetis');f.requestSubmit();await wait();ok(calls.length===3&&calls[2].p_operation==='handover'&&calls[2].p_confirm===true,'Handover payload mismatch');ok(root.textContent.includes('Periode aktif #2'),'New period dashboard absent');
 nav('Riwayat');ok(root.textContent.includes('Terkunci')&&!Array.from(root.querySelectorAll('button')).some(x=>x.textContent==='Edit'||x.textContent==='Batalkan'),'Closed rows editable');
 nav('Laporan');ok(root.textContent.includes('Saldo awal rentang')&&root.textContent.includes('Penyerahan Owner'),'Report totals absent');
 await ui.mount(db,'admin');ok(!Array.from(root.querySelectorAll('nav button')).some(x=>x.textContent==='Penyerahan'),'Admin handover visible');
 ui.clear();ok(root.children.length===0,'Clear left visible content');
 document.getElementById('result').textContent='PASS BDC actual UI adapter: receipt, expense, mismatch, handover, lock, report, admin, clear, text escaping';
}catch(e){document.getElementById('result').textContent='FAIL '+e.message}
