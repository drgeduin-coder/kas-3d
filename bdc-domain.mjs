export const rupiah=value=>new Intl.NumberFormat('id-ID',{style:'currency',currency:'IDR',maximumFractionDigits:0}).format(BigInt(value));
export function amountInput(raw,{handover=false}={}){const s=String(raw??'').trim();if(!/^\d{1,24}$/.test(s))throw Error('Nominal harus berupa rupiah bulat.');const n=BigInt(s);if(n<(handover?0n:1n)||(!handover&&n>1000000000000n))throw Error('Nominal di luar batas.');return n.toString()}
export function validDate(s){if(typeof s!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(s))return false;const d=new Date(s+'T00:00:00Z');return !Number.isNaN(d.valueOf())&&d.toISOString().slice(0,10)===s}
export function checkRange(from,to){if((from&&!validDate(from))||(to&&!validDate(to))||(from&&to&&from>to))throw Error('Rentang tanggal tidak valid.')}
export function transactionDate(s,period,today){if(!validDate(s)||s<period.opened_on||s>today)throw Error('Tanggal di luar periode aktif.');return s}
export function eventRows(periods,transactions,handovers){const byId=new Map(periods.map(p=>[p.id,p]));return [...transactions.map(t=>({...t,period:byId.get(t.period_id),date:t.transaction_date,actor:t.created_by,type:t.kind,amount:String(t.amount)})),...handovers.map(h=>{const p=byId.get(h.period_id);if(!p)throw Error('Periode penyerahan tidak ditemukan.');return {...h,period:p,date:h.handover_date,actor:h.confirmed_by,type:'handover',description:'Penyerahan Owner',amount:p.handovers,cancelled:false}})].sort((a,b)=>b.date.localeCompare(a.date)||String(b.created_at??b.confirmed_at).localeCompare(String(a.created_at??a.confirmed_at)))}
const direction={receipt:1n,expense:-1n,handover:-1n};
export function reportTotals(rows,{periodId='',from='',to=''}={}){checkRange(from,to);const selected=rows.filter(r=>!periodId||r.period_id===periodId);let opening=0n,receipts=0n,expenses=0n,handovers=0n;const filtered=[];for(const r of selected){if(from&&r.date<from){if(!r.cancelled)opening+=BigInt(r.amount)*direction[r.type];continue}if(to&&r.date>to)continue;filtered.push(r);if(r.cancelled)continue;const n=BigInt(r.amount);if(r.type==='receipt')receipts+=n;else if(r.type==='expense')expenses+=n;else if(r.type==='handover')handovers+=n}return{opening,receipts,expenses,handovers,closing:opening+receipts-expenses-handovers,rows:filtered}}
export function historyRows(rows,{periodId='',from='',to='',type='',search='',status='',actor=''}={}){checkRange(from,to);const q=search.trim().toLowerCase(),a=actor.trim().toLowerCase();return rows.filter(r=>(!periodId||r.period_id===periodId)&&(!from||r.date>=from)&&(!to||r.date<=to)&&(!type||r.type===type)&&(!status||(status==='cancelled'?r.cancelled:status==='closed'?!r.cancelled&&r.period?.status==='CLOSED':!r.cancelled&&r.period?.status==='OPEN'))&&(!a||[r.actor,r.actorLabel].some(v=>String(v??'').toLowerCase().includes(a)))&&(!q||[r.description,r.cashier,r.note,r.transaction_no,r.period?.period_no].some(v=>String(v??'').toLowerCase().includes(q))))}
export function stablePeriods(a,b){const signature=rows=>JSON.stringify(rows.map(p=>[p.id,String(p.version),p.status]).sort((x,y)=>x[0].localeCompare(y[0])));return signature(a)===signature(b)}
export function requestCache(makeId=()=>crypto.randomUUID()){let previous=null;return {params(data){const key=JSON.stringify(data);if(!previous||previous.key!==key)previous={key,id:makeId()};return{...data,p_request_id:previous.id}},clear(){previous=null}}}

// Bookkeeping uses exact integer rupiah. A handover is a cash outflow, not an operating expense.
export function cashBook(rows,opening=0n){
 const rank=r=>r.type==='handover'?2:r.type==='funding'&&r.personal_session_id?0:1;
 const compareNo=(a,b)=>{if(a.transaction_no==null||b.transaction_no==null)return 0;const x=BigInt(a.transaction_no),y=BigInt(b.transaction_no);return x<y?-1:x>y?1:0};
 const ordered=[...rows].sort((a,b)=>a.date.localeCompare(b.date)||rank(a)-rank(b)||compareNo(a,b)||String(a.created_at??a.confirmed_at??'').localeCompare(String(b.created_at??b.confirmed_at??''))||String(a.id??'').localeCompare(String(b.id??'')));
 let balance=BigInt(opening),debit=0n,credit=0n,expenses=0n,handovers=0n;
 const entries=ordered.map(r=>{
  if(!validDate(r.date)||!['receipt','funding','expense','handover'].includes(r.type))throw Error('Data buku kas tidak valid.');
  const amount=BigInt(r.amount);
  if(amount<0n)throw Error('Nominal buku kas tidak valid.');
  const incoming=r.type==='receipt'||r.type==='funding';
  const d=!r.cancelled&&incoming?amount:0n,c=!r.cancelled&&!incoming?amount:0n;
  if(!r.cancelled&&r.type==='expense')expenses+=amount;
  if(!r.cancelled&&r.type==='handover')handovers+=amount;
  debit+=d;credit+=c;balance+=d-c;
  return {...r,debit:d,credit:c,balance};
 });
 return {opening:BigInt(opening),debit,credit,expenses,handovers,balance,entries};
}
