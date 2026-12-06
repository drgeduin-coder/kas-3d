begin;
insert into auth.users(id,email) values
('40000000-0000-4000-8000-000000000001','bdc-fixture-admin@example.invalid'),
('40000000-0000-4000-8000-000000000002','bdc-fixture-personal@example.invalid'),
('40000000-0000-4000-8000-000000000003','bdc-fixture-outsider@example.invalid');
insert into public.members(user_id,role,display_name) values
('40000000-0000-4000-8000-000000000001','admin','Synthetic BDC admin'),
('40000000-0000-4000-8000-000000000002','owner','Synthetic personal owner');
insert into public.module_memberships(module_id,user_id,role) values
('bdc','40000000-0000-4000-8000-000000000001','admin'),
('personal','40000000-0000-4000-8000-000000000002','owner');
set local role authenticated;
do $$
declare
 owner_id constant text:='20000000-0000-4000-8000-000000000001';
 admin_id constant text:='40000000-0000-4000-8000-000000000001';
 personal_id constant text:='40000000-0000-4000-8000-000000000002';
 outsider_id constant text:='40000000-0000-4000-8000-000000000003';
 today date:=(now() at time zone 'Asia/Jakarta')::date;
 pid uuid; pver bigint; r1 uuid; r2 uuid; exp uuid; tmp uuid; req uuid; close_req uuid;
 res jsonb; replay jsonb; close_res jsonb; next_id uuid; initial_period bigint;
begin
 perform set_config('request.jwt.claim.sub',owner_id,true);
 select id,version,period_no into pid,pver,initial_period from public.bdc_cash_periods where status='OPEN';
 if pid is null or (select balance from public.bdc_period_summary where id=pid)<>'0' then raise exception 'Initial zero balance missing'; end if;
 raise notice 'PASS initial single OPEN zero balance';
 perform set_config('request.jwt.claim.sub',personal_id,true);
 if exists(select 1 from public.bdc_period_summary) or exists(select 1 from public.bdc_cash_transactions) then raise exception 'Personal-only sees BDC'; end if;
 begin perform public.bdc_mutate('create',gen_random_uuid(),pid,pver,p_kind=>'receipt',p_date=>today,p_amount=>1);raise exception 'Personal-only mutation allowed'; exception when insufficient_privilege then null;end;
 perform set_config('request.jwt.claim.sub',outsider_id,true);
 if exists(select 1 from public.bdc_cash_periods) then raise exception 'Outsider sees BDC';end if;
 begin perform public.bdc_mutate('create',gen_random_uuid(),pid,pver,p_kind=>'receipt',p_date=>today,p_amount=>1);raise exception 'Outsider mutation allowed'; exception when insufficient_privilege then null;end;
 raise notice 'PASS BDC personal-only/outsider read and RPC denied';
 perform set_config('request.jwt.claim.sub',admin_id,true);
 begin insert into public.bdc_cash_transactions(period_id,kind,transaction_date,amount,created_by,updated_by) values(pid,'receipt',today,1,admin_id::uuid,admin_id::uuid);raise exception 'Direct write allowed';exception when insufficient_privilege then null;end;
 if exists(select 1 from public.transactions) then raise exception 'BDC-only sees personal';end if;
 raise notice 'PASS direct BDC write and personal read denied';
 begin perform public.bdc_mutate('create',gen_random_uuid(),pid,pver,p_kind=>'expense',p_date=>today,p_amount=>1,p_description=>'test');raise exception 'Negative accepted';exception when others then if sqlerrm<>'NEGATIVE_BALANCE' then raise;end if;end;
 begin perform public.bdc_mutate('create',gen_random_uuid(),pid,pver,p_kind=>'receipt',p_date=>today,p_amount=>1.25);raise exception 'Fraction accepted';exception when others then if sqlerrm<>'VALIDATION_ERROR' then raise;end if;end;
 begin perform public.bdc_mutate('create',gen_random_uuid(),pid,pver,p_kind=>'receipt',p_date=>today+1,p_amount=>1);raise exception 'Future date accepted';exception when others then if sqlerrm<>'INVALID_DATE' then raise;end if;end;
 raise notice 'PASS negative, fractional and future-date rejection';
 req:=gen_random_uuid();
 res:=public.bdc_mutate('create',req,pid,pver,p_kind=>'receipt',p_date=>today,p_amount=>5000000,p_cashier=>'Synthetic cashier');
 r1:=(res->>'transaction_id')::uuid;
 replay:=public.bdc_mutate('create',req,pid,pver,p_kind=>'receipt',p_date=>today,p_amount=>5000000,p_cashier=>'Synthetic cashier');
 if replay is distinct from res then raise exception 'Replay changed result';end if;
 begin perform public.bdc_mutate('create',req,pid,pver,p_kind=>'receipt',p_date=>today,p_amount=>5000001,p_cashier=>'Synthetic cashier');raise exception 'Conflicting replay accepted';exception when others then if sqlerrm<>'REQUEST_CONFLICT' then raise;end if;end;
 begin perform public.bdc_mutate('create',gen_random_uuid(),pid,pver,p_kind=>'receipt',p_date=>today,p_amount=>1);raise exception 'Stale version accepted';exception when others then if sqlerrm<>'STALE_VERSION' then raise;end if;end;
 pver:=(res->>'version')::bigint;
 raise notice 'PASS idempotent replay, conflict, stale version';
 res:=public.bdc_mutate('create',gen_random_uuid(),pid,pver,p_kind=>'receipt',p_date=>today,p_amount=>7500000);
 r2:=(res->>'transaction_id')::uuid;pver:=(res->>'version')::bigint;
 res:=public.bdc_mutate('create',gen_random_uuid(),pid,pver,p_kind=>'expense',p_date=>today,p_amount=>2750000,p_description=>'Synthetic clinical expense');
 exp:=(res->>'transaction_id')::uuid;pver:=(res->>'version')::bigint;
 if (select balance from public.bdc_period_summary where id=pid)<>'9750000' then raise exception 'Incorrect balance';end if;
 raise notice 'PASS receipt 5m+7.5m minus expense 2.75m = 9.75m';
 begin perform public.bdc_mutate('edit',gen_random_uuid(),pid,pver,p_transaction_id=>exp,p_kind=>'expense',p_date=>today,p_amount=>13000000,p_description=>'Invalid edit');raise exception 'Negative edit accepted';exception when others then if sqlerrm<>'NEGATIVE_BALANCE' then raise;end if;end;
 res:=public.bdc_mutate('edit',gen_random_uuid(),pid,pver,p_transaction_id=>exp,p_kind=>'expense',p_date=>today,p_amount=>10000000,p_description=>'Synthetic test edit');
 pver:=(res->>'version')::bigint;
 begin perform public.bdc_mutate('cancel',gen_random_uuid(),pid,pver,p_transaction_id=>r1);raise exception 'Negative cancel accepted';exception when others then if sqlerrm<>'NEGATIVE_BALANCE' then raise;end if;end;
 res:=public.bdc_mutate('edit',gen_random_uuid(),pid,pver,p_transaction_id=>exp,p_kind=>'expense',p_date=>today,p_amount=>2750000,p_description=>'Synthetic clinical expense');pver:=(res->>'version')::bigint;
 res:=public.bdc_mutate('create',gen_random_uuid(),pid,pver,p_kind=>'expense',p_date=>today,p_amount=>1000,p_description=>'Synthetic temporary expense');tmp:=(res->>'transaction_id')::uuid;pver:=(res->>'version')::bigint;
 res:=public.bdc_mutate('cancel',gen_random_uuid(),pid,pver,p_transaction_id=>tmp);pver:=(res->>'version')::bigint;
 if (select balance from public.bdc_period_summary where id=pid)<>'9750000' then raise exception 'Edit/cancel balance mismatch';end if;
 if exists(select 1 from public.bdc_cash_audit) then raise exception 'Admin audit exposed';end if;
 raise notice 'PASS valid edit/cancel and negative edit/cancel rollback; admin audit denied';
 begin perform public.bdc_mutate('handover',gen_random_uuid(),pid,pver,p_date=>today,p_amount=>9750000,p_confirm=>true);raise exception 'Admin handover allowed';exception when insufficient_privilege then null;end;
 perform set_config('request.jwt.claim.sub',owner_id,true);
 begin perform public.bdc_mutate('handover',gen_random_uuid(),pid,pver,p_date=>today,p_amount=>9750001,p_confirm=>true);raise exception 'Mismatch accepted';exception when others then if sqlerrm<>'HANDOVER_MISMATCH' then raise;end if;end;
 begin perform public.bdc_mutate('handover',gen_random_uuid(),pid,pver,p_date=>today,p_amount=>9750000,p_confirm=>false);raise exception 'Unconfirmed handover allowed';exception when others then if sqlerrm<>'VALIDATION_ERROR' then raise;end if;end;
 raise notice 'PASS owner-only handover, exact amount and confirmation required';
 close_req:=gen_random_uuid();close_res:=public.bdc_mutate('handover',close_req,pid,pver,p_date=>today,p_amount=>9750000,p_note=>'Synthetic handover',p_confirm=>true);
 next_id:=(close_res->>'next_period_id')::uuid;
 if (select count(*) from public.bdc_cash_periods where status='OPEN')<>1 or (select count(*) from public.bdc_cash_handovers where period_id=pid)<>1 or (select status from public.bdc_cash_periods where id=pid)<>'CLOSED' or (select balance from public.bdc_period_summary where id=pid)<>'0' or (select balance from public.bdc_period_summary where id=next_id)<>'0' or (select period_no from public.bdc_cash_periods where id=next_id)<=initial_period then raise exception 'Atomic close incorrect';end if;
 replay:=public.bdc_mutate('handover',close_req,pid,pver,p_date=>today,p_amount=>9750000,p_note=>'Synthetic handover',p_confirm=>true);
 if replay is distinct from close_res then raise exception 'Close replay incorrect';end if;
 begin perform public.bdc_mutate('handover',gen_random_uuid(),pid,pver,p_date=>today,p_amount=>9750000,p_confirm=>true);raise exception 'Duplicate close allowed';exception when others then if sqlerrm<>'PERIOD_CLOSED' then raise;end if;end;
 begin perform public.bdc_mutate('edit',gen_random_uuid(),pid,pver,p_transaction_id=>exp,p_kind=>'expense',p_date=>today,p_amount=>1,p_description=>'Closed edit');raise exception 'Closed edit allowed';exception when others then if sqlerrm<>'PERIOD_CLOSED' then raise;end if;end;
 if (select count(*) from public.bdc_cash_audit where period_id=pid)<>8 or (select count(*) from public.bdc_cash_audit where period_id=pid and actor=admin_id::uuid)<>7 or (select count(*) from public.bdc_cash_audit where period_id=pid and operation='handover' and actor=owner_id::uuid)<>1 then raise exception 'Audit count or actor mismatch';end if;
 raise notice 'PASS atomic close/next OPEN, duplicate replay, closed edit rejection, exact audit';
 perform set_config('request.jwt.claim.sub',admin_id,true);
 if (select count(*) from public.bdc_period_summary)<>2 then raise exception 'Admin cannot read closed history';end if;
 res:=public.bdc_mutate('create',gen_random_uuid(),next_id,(close_res->>'next_version')::bigint,p_kind=>'receipt',p_date=>today,p_amount=>1000);
 if (select balance from public.bdc_period_summary where id=next_id)<>'1000' or (select balance from public.bdc_period_summary where id=pid)<>'0' then raise exception 'Period isolation failed';end if;
 raise notice 'PASS admin history and new period receipt; old period unchanged';
end $$;
reset role;
rollback;
select 'BDC fixture rollback',count(*) from public.bdc_cash_transactions;
select 'Active period count',count(*) from public.bdc_cash_periods where status='OPEN';