-- SYNTHETIC LOCAL STAGING ONLY.
-- Run AFTER draft schema, inside the SAME explicit BEGIN / ROLLBACK transaction.
-- No committed fixture changes; ON_ERROR_STOP and connection close on failure.
do $$
declare own uuid; adm uuid; cat uuid;
begin
 if (select activated_at is not null from public.personal_cash_control where singleton) or exists(select 1 from public.personal_cash_sessions) then raise exception 'TEST_REQUIRES_UNACTIVATED_FIXTURE';end if;
 select mm.user_id into own from public.module_memberships mm join public.members m on m.user_id=mm.user_id where mm.module_id='personal' and mm.role='owner' and m.active order by mm.user_id limit 1;
 select mm.user_id into adm from public.module_memberships mm join public.members m on m.user_id=mm.user_id where mm.module_id='personal' and mm.role='admin' and m.active and exists(select 1 from public.module_memberships b where b.module_id='bdc' and b.user_id=mm.user_id) order by mm.user_id limit 1;
 select id into cat from public.categories where active order by id limit 1;
 -- Reuse an existing synthetic admin; grant only missing module access inside this
 -- rollback-only transaction. Never promote, demote or replace an owner.
 if adm is null then
  select m.user_id into adm from public.members m
   where m.active and m.role='admin'
   and not exists(select 1 from public.module_memberships x where x.user_id=m.user_id and x.role='owner')
   order by m.user_id limit 1;
  if adm is not null then
   insert into public.module_memberships(module_id,user_id,role)
    values('personal',adm,'admin'),('bdc',adm,'admin')
    on conflict(module_id,user_id) do nothing;
   raise notice 'TEST: TEMPORARY SYNTHETIC ADMIN MEMBERSHIPS (ROLLBACK ONLY)';
  end if;
 end if;
 if own is null or adm is null or cat is null then raise exception 'TEST_FIXTURE_ROLE_OR_CATEGORY_MISSING';end if;
 if not exists(select 1 from public.module_memberships where module_id='personal' and user_id=adm and role='admin') or not exists(select 1 from public.module_memberships where module_id='bdc' and user_id=adm and role='admin') then raise exception 'TEST_FIXTURE_ADMIN_ACCESS_MISMATCH';end if;
 if (select legacy_balance::numeric<0 from public.personal_cash_state) or exists(select 1 from public.transactions where not cancelled and transaction_date>(now() at time zone 'Asia/Jakarta')::date) then raise exception 'TEST_LEGACY_FIXTURE_NOT_RECONCILABLE';end if;
 perform set_config('cashbook_test.owner',own::text,true);
 perform set_config('cashbook_test.admin',adm::text,true);
 perform set_config('cashbook_test.category',cat::text,true);
 perform set_config('cashbook_test.bdc_count',(select count(*)::text from public.bdc_cash_transactions),true);
 perform set_config('cashbook_test.legacy_count',(select count(*)::text from public.transactions),true);
end $$;

set local role authenticated;
do $$
declare own text:=current_setting('cashbook_test.owner'); adm text:=current_setting('cashbook_test.admin');
 cat text:=current_setting('cashbook_test.category'); d date:=(now() at time zone 'Asia/Jakarta')::date;
 rev bigint; oldrev bigint; physical text; legacy_before numeric; req uuid; res jsonb; again jsonb;
 p1 uuid; p2 uuid; expense_id uuid; fund_id uuid; n integer; p record; original record;
begin
 perform set_config('request.jwt.claim.sub',own,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',own,'role','authenticated')::text,true);
 select revision::bigint,legacy_balance::numeric into rev,legacy_before from public.personal_cash_state;
 -- Old client works before cutover, with unchanged data model.
 insert into public.transactions(kind,transaction_date,amount,description) values('funding',d,500000,'SYNTHETIC pre-session funding');
 if (select legacy_balance::numeric from public.personal_cash_state)<>legacy_before+500000 then raise exception 'TEST_LEGACY_FUNDING';end if;
 perform set_config('request.jwt.claim.sub',adm,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',adm,'role','authenticated')::text,true);
 insert into public.transactions(kind,transaction_date,category_id,amount,description) values('expense',d,cat::uuid,425000,'SYNTHETIC pre-session expense');
 select revision::bigint,legacy_balance into rev,physical from public.personal_cash_state;
 if physical::numeric<>legacy_before+75000 then raise exception 'TEST_LEGACY_EXPENSE';end if;
 begin
  perform public.personal_cash_mutate('activate',rev,gen_random_uuid(),jsonb_build_object('amount',physical,'confirm',true));
  raise exception 'TEST_ADMIN_ACTIVATE_ALLOWED';
 exception when insufficient_privilege then null;end;
 perform set_config('request.jwt.claim.sub',own,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',own,'role','authenticated')::text,true);
 begin
  perform public.personal_cash_mutate('activate',rev,gen_random_uuid(),jsonb_build_object('amount',(physical::numeric+1)::text,'confirm',true));
  raise exception 'TEST_MISMATCH_ACTIVATION_ALLOWED';
 exception when raise_exception then if sqlerrm<>'CASH_MISMATCH' then raise;end if;end;
 req:=gen_random_uuid();
 res:=public.personal_cash_mutate('activate',rev,req,jsonb_build_object('amount',physical,'confirm',true));
 again:=public.personal_cash_mutate('activate',rev,req,jsonb_build_object('amount',physical,'confirm',true));
 if again is distinct from res or (select legacy_balance from public.personal_cash_state)<>'0' or (select count(*) from public.transactions)<>current_setting('cashbook_test.legacy_count')::bigint+2 then raise exception 'TEST_LEGACY_ACTIVATION';end if;
 raise notice 'PASS: LEGACY_PRESERVED_AND_RECONCILED; ADMIN_ACTIVATE_DENIED; IDEMPOTENT_ACTIVATION';
 select revision::bigint into rev from public.personal_cash_state;
 res:=public.personal_cash_mutate('open',rev,gen_random_uuid(),jsonb_build_object('amount','500000'));
 p1:=(res->>'session_id')::uuid;fund_id:=(res->>'transaction_id')::uuid;
 select * into p from public.personal_session_summary where id=p1;
 if p.session_no<>1 or p.balance<>'500000' then raise exception 'TEST_OPEN_SESSION_1';end if;
 select revision::bigint into rev from public.personal_cash_state;
 begin
  perform public.personal_cash_mutate('open',rev,gen_random_uuid(),jsonb_build_object('amount','500000'));
  raise exception 'TEST_DOUBLE_OPEN_ALLOWED';
 exception when raise_exception then if sqlerrm<>'OPEN_SESSION_EXISTS' then raise;end if;end;
 perform set_config('request.jwt.claim.sub',adm,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',adm,'role','authenticated')::text,true);
 res:=public.personal_cash_mutate('create',rev,gen_random_uuid(),jsonb_build_object('session_id',p1,'date',d,'amount','425000','description','SYNTHETIC session expense','category_id',cat));
 expense_id:=(res->>'transaction_id')::uuid;
 select revision::bigint into oldrev from public.personal_cash_state;
 res:=public.personal_cash_mutate('edit',oldrev,gen_random_uuid(),jsonb_build_object('session_id',p1,'transaction_id',expense_id,'date',d,'amount','420000','description','SYNTHETIC edited expense','category_id',cat));
 select revision::bigint into rev from public.personal_cash_state;
 begin
  perform public.personal_cash_mutate('edit',oldrev,gen_random_uuid(),jsonb_build_object('session_id',p1,'transaction_id',expense_id,'date',d,'amount','425000','description','SYNTHETIC stale','category_id',cat));
  raise exception 'TEST_STALE_EDIT_ALLOWED';
 exception when raise_exception then if sqlerrm<>'STALE_VERSION' then raise;end if;end;
 res:=public.personal_cash_mutate('edit',rev,gen_random_uuid(),jsonb_build_object('session_id',p1,'transaction_id',expense_id,'date',d,'amount','425000','description','SYNTHETIC final expense','category_id',cat));
 select revision::bigint into rev from public.personal_cash_state;
 begin
  perform public.personal_cash_mutate('create',rev,gen_random_uuid(),jsonb_build_object('session_id',p1,'date',d,'amount','75001','description','SYNTHETIC overspend','category_id',cat));
  raise exception 'TEST_NEGATIVE_BALANCE_ALLOWED';
 exception when raise_exception then if sqlerrm<>'NEGATIVE_BALANCE' then raise;end if;end;
 begin
  perform public.personal_cash_mutate('close',rev,gen_random_uuid(),jsonb_build_object('session_id',p1,'amount','75000','confirm',true));
  raise exception 'TEST_ADMIN_CLOSE_ALLOWED';
 exception when insufficient_privilege then null;end;
 begin
  perform public.personal_cash_mutate('edit',rev,gen_random_uuid(),jsonb_build_object('session_id',p1,'transaction_id',fund_id,'date',d,'amount','500001','description','SYNTHETIC unauthorized funding edit'));
  raise exception 'TEST_ADMIN_FUNDING_EDIT_ALLOWED';
 exception when insufficient_privilege then null;end;
 update public.transactions set description='SYNTHETIC direct API bypass' where id=expense_id;
 get diagnostics n=row_count;
 if n<>0 then raise exception 'TEST_DIRECT_UPDATE_ALLOWED';end if;
 begin
  insert into public.transactions(kind,transaction_date,category_id,amount,description) values('expense',d,cat::uuid,1,'SYNTHETIC old client write');
  raise exception 'TEST_DIRECT_INSERT_ALLOWED';
 exception when insufficient_privilege then null;when raise_exception then if sqlerrm<>'LEGACY_LOCKED' then raise;end if;end;
 if (select balance from public.personal_session_summary where id=p1)<>'75000' then raise exception 'TEST_ACTIVE_BALANCE';end if;
 raise notice 'PASS: SESSION_1_OPEN_AND_EDIT; OVERSPEND_DENIED; STALE_DENIED; ADMIN_CLOSE_AND_FUNDING_EDIT_DENIED; DIRECT_WRITES_DENIED';

 perform set_config('request.jwt.claim.sub',own,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',own,'role','authenticated')::text,true);
 begin
  perform public.personal_cash_mutate('close',rev,gen_random_uuid(),jsonb_build_object('session_id',p1,'amount','74000','confirm',true));
  raise exception 'TEST_MISMATCH_CLOSE_ALLOWED';
 exception when raise_exception then if sqlerrm<>'CASH_MISMATCH' then raise;end if;end;
 req:=gen_random_uuid();
 res:=public.personal_cash_mutate('close',rev,req,jsonb_build_object('session_id',p1,'amount','75000','confirm',true));
 again:=public.personal_cash_mutate('close',rev,req,jsonb_build_object('session_id',p1,'amount','75000','confirm',true));
 select * into p from public.personal_session_summary where id=p1;
 if again is distinct from res or p.status<>'CLOSED' or p.balance<>'0' or p.returned<>'75000' or p.original_funding<>'500000' or p.original_expenses<>'425000' then raise exception 'TEST_CLOSED_BALANCE';end if;
 select revision::bigint into rev from public.personal_cash_state;
 begin
  perform public.personal_cash_mutate('edit',rev,gen_random_uuid(),jsonb_build_object('session_id',p1,'transaction_id',expense_id,'date',d,'amount','1','description','SYNTHETIC closed edit','category_id',cat));
  raise exception 'TEST_CLOSED_EDIT_ALLOWED';
 exception when raise_exception then if sqlerrm<>'SESSION_CLOSED' then raise;end if;end;
 res:=public.personal_cash_mutate('open',rev,gen_random_uuid(),jsonb_build_object('amount','500000'));p2:=(res->>'session_id')::uuid;
 select * into p from public.personal_session_summary where id=p2;
 if p.session_no<>2 or p.balance<>'500000' then raise exception 'TEST_OPEN_SESSION_2';end if;
 raise notice 'PASS: EXACT_CLOSE; IDEMPOTENT_CLOSE; CLOSED_LOCK; NEXT_SESSION_INDEPENDENT';

 select revision::bigint into rev from public.personal_cash_state;
 begin
  perform public.personal_cash_mutate('correct',rev,gen_random_uuid(),jsonb_build_object('session_id',p1,'reason','SYNTHETIC mismatch','confirm',true,'changes',jsonb_build_array(jsonb_build_object('transaction_id',expense_id,'amount','426000','description','SYNTHETIC bad correction'))));
  raise exception 'TEST_UNBALANCED_CORRECTION_ALLOWED';
 exception when raise_exception then if sqlerrm<>'UNRECONCILED_HANDOVER' then raise;end if;end;
 res:=public.personal_cash_mutate('correct',rev,gen_random_uuid(),jsonb_build_object('session_id',p1,'reason','SYNTHETIC balanced correction','confirm',true,'changes',jsonb_build_array(jsonb_build_object('transaction_id',expense_id,'amount','426000','description','SYNTHETIC corrected expense'),jsonb_build_object('transaction_id',fund_id,'amount','501000','description','SYNTHETIC corrected funding'))));
 select * into p from public.personal_session_summary where id=p1;
 select * into original from public.transactions where id=expense_id;
 if p.funding<>'501000' or p.expenses<>'426000' or p.returned<>'75000' or p.balance<>'0' or original.amount<>425000 or p.original_funding<>'500000' or p.original_expenses<>'425000' then raise exception 'TEST_CORRECTION_AUDIT';end if;
 if (select count(*) from public.personal_correction_groups where session_id=p1)<>1 or (select count(*) from public.personal_cash_audit where session_id=p1 and operation='correct')<>1 then raise exception 'TEST_CORRECTION_AUDIT_MISSING';end if;
 if (select balance from public.personal_session_summary where id=p2)<>'500000' then raise exception 'TEST_SESSION_CROSS_CONTAMINATION';end if;
 raise notice 'PASS: CLOSED_CORRECTION_BALANCED_AND_AUDITED; ORIGINALS_UNCHANGED';
 -- Spend entire second session and verify physical-zero closure.
 select revision::bigint into rev from public.personal_cash_state;
 res:=public.personal_cash_mutate('create',rev,gen_random_uuid(),jsonb_build_object('session_id',p2,'date',d,'amount','500000','description','SYNTHETIC full spend','category_id',cat));
 select revision::bigint into rev from public.personal_cash_state;
 res:=public.personal_cash_mutate('close',rev,gen_random_uuid(),jsonb_build_object('session_id',p2,'amount','0','confirm',true));
 if not exists(select 1 from public.personal_session_summary where id=p2 and status='CLOSED' and returned='0' and balance='0') then raise exception 'TEST_ZERO_CLOSE';end if;
 raise notice 'PASS: ZERO_CASH_CLOSE';
end $$;

reset role;
-- Scoped temporary role isolation within the rolled-back synthetic transaction.
delete from public.module_memberships where module_id='personal' and user_id=current_setting('cashbook_test.admin')::uuid;
set local role authenticated;
do $$
declare adm text:=current_setting('cashbook_test.admin');
begin
 perform set_config('request.jwt.claim.sub',adm,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',adm,'role','authenticated')::text,true);
 if exists(select 1 from public.personal_cash_state) or exists(select 1 from public.personal_session_summary) or exists(select 1 from public.personal_effective_transactions) or exists(select 1 from public.personal_correction_groups) then raise exception 'TEST_BDC_ONLY_PERSONAL_LEAK';end if;
 begin
  perform public.personal_cash_mutate('open',0,gen_random_uuid(),jsonb_build_object('amount','500000'));
  raise exception 'TEST_BDC_ONLY_MUTATION_ALLOWED';
 exception when insufficient_privilege then null;end;
 if (select count(*) from public.bdc_cash_transactions)<>current_setting('cashbook_test.bdc_count')::bigint then raise exception 'TEST_BDC_COUNT_CHANGED';end if;
 raise notice 'PASS: BDC_ONLY_PERSONAL_DENIED; BDC_UNCHANGED';
end $$;
reset role;
set local role anon;
do $$
begin
 perform set_config('request.jwt.claim.sub','',true);
 perform set_config('request.jwt.claims','{}',true);
 begin
  perform 1 from public.personal_cash_state;
  raise exception 'TEST_ANON_READ_ALLOWED';
 exception when insufficient_privilege then null;end;
 begin
  perform public.personal_cash_mutate('open',0,gen_random_uuid(),jsonb_build_object('amount','500000'));
  raise exception 'TEST_ANON_RPC_ALLOWED';
 exception when insufficient_privilege then null;end;
 raise notice 'PASS: ANONYMOUS_READ_AND_RPC_DENIED';
end $$;
reset role;
select 'PASS: PERSONAL_SESSION_ROLLBACK_SUITE' as verification;
-- Caller must ROLLBACK immediately. No COMMIT permitted.
