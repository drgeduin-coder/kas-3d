import test from 'node:test';
import assert from 'node:assert/strict';
import {cashBook} from '../bdc-domain.mjs';
const row=(id,date,type,amount,extra={})=>({id,date,type,amount,...extra});
test('personal funding, expenses, cash returned, closed balance',()=>{
 const rows=[row('a','2026-12-09','funding','500000'),row('b','2026-12-09','expense','120000'),row('c','2026-12-10','expense','75000'),row('d','2026-12-11','expense','150000'),row('e','2026-12-13','expense','80000')];
 const active=cashBook(rows);
 assert.deepEqual([active.debit,active.credit,active.expenses,active.handovers,active.balance],[500000n,425000n,425000n,0n,75000n]);
 const closed=cashBook([row('h','2026-12-13','handover','75000'),...rows]);
 assert.deepEqual([closed.debit,closed.credit,closed.expenses,closed.handovers,closed.balance],[500000n,500000n,425000n,75000n,0n]);
 assert.equal(closed.entries.at(-1).type,'handover');
});
test('BDC effective amounts, cancelled row, zero handover',()=>{
 const m=cashBook([row('x','2026-12-09','expense','1000',{cancelled:true}),row('r','2026-12-08','receipt','8500000'),row('e','2026-12-09','expense','8500000',{original_amount:'8000000',correction_group_id:'c'}),row('h','2026-12-09','handover','0')]);
 assert.deepEqual([m.debit,m.credit,m.expenses,m.handovers,m.balance],[8500000n,8500000n,8500000n,0n,0n]);
 assert.equal(m.entries.find(x=>x.id==='x').credit,0n);
});
test('opening balance and large exact integer arithmetic',()=>{
 const m=cashBook([row('r','2026-12-09','receipt','9007199254740993'),row('e','2026-12-10','expense','2')],10n);
 assert.equal(m.balance,9007199254741001n);
 assert.equal(cashBook([]).balance,0n);
 assert.throws(()=>cashBook([row('x','2026-12-09','expense','-1')]));
 assert.throws(()=>cashBook([row('x','2026-02-31','expense','1')]));
});
test('same-date BDC sequence and personal initial funding are deterministic',()=>{
 const b=cashBook([row('a','2026-12-09','expense','10',{transaction_no:10}),row('z','2026-12-09','receipt','20',{transaction_no:2})]);
 assert.equal(b.entries[0].id,'z');
 assert.equal(b.entries[0].balance,20n);
 const p=cashBook([row('a','2026-12-09','expense','10',{personal_session_id:'one'}),row('z','2026-12-09','funding','20',{personal_session_id:'one'})]);
 assert.equal(p.entries[0].id,'z');
 assert.equal(p.balance,10n);
});
