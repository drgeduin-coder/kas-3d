import {reportModel,makePdf,makeXlsx} from '../bdc-export.mjs';
import {reportTotals} from '../bdc-domain.mjs';
const p={id:'p',period_no:1,status:'OPEN',opened_on:'2026-12-01',receipts:'5000000',expenses:'0',handovers:'0',balance:'5000000'};
const result=document.getElementById('result');
function ok(x,m){if(!x)throw Error(m)}
function rows(n){return Array.from({length:n},(_,i)=>({id:'t'+i,transaction_no:i+1,period:p,period_id:'p',type:'receipt',date:'2026-12-06',amount:'1000',description:'Penerimaan sintetis '+(i+1),cashier:'Kasir sintetis',note:i%8===0?'Catatan panjang untuk menguji perpindahan halaman. '.repeat(15):'Catatan sintetis',actorLabel:'Admin Sintetis',created_at:'2026-12-06T08:00:00Z',cancelled:false}))}
function model(n){const r=rows(n);return reportModel(reportTotals(r,{}),{},[{...p,receipts:String(n*1000),balance:String(n*1000)}])}
function capture(id,a){let s='';for(let i=0;i<a.length;i+=8192)s+=String.fromCharCode(...a.slice(i,i+8192));const pre=document.createElement('pre');pre.id=id;pre.hidden=true;pre.textContent=btoa(s);document.body.append(pre)}
try{const m=model(64);const pdf=makePdf(m);const count=Number(new TextDecoder('latin1').decode(pdf).match(/\/Type \/Pages \/Count (\d+)/)?.[1]);ok(count>2&&count<200,'Unexpected PDF page count');const large=model(5000),xlsx=makeXlsx(large);ok(large.totals[4][1]===5000000n,'Incorrect large total');let refused=false;try{makeXlsx({...large,rows:{length:50001}})}catch{refused=true}ok(refused,'XLSX limit not enforced');refused=false;try{makePdf({...m,rows:{length:3001}})}catch{refused=true}ok(refused,'PDF limit not enforced');capture('pdf',pdf);capture('xlsx',xlsx);result.textContent='PASS '+count+' PDF pages and 5000 XLSX transactions; limits enforced'}catch(e){result.textContent='FAIL '+e.message}
