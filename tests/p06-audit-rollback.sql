begin;
-- Forced failure scoped to this test transaction and four synthetic request IDs.
create function pg_temp.bdc_test_audit_failure() returns trigger language plpgsql as $$
begin
 if new.request_id in ('80000000-0000-4000-8000-000000000001','80000000-0000-4000-8000-000000000002','80000000-0000-4000-8000-000000000003','80000000-0000-4000-8000-000000000004') then raise exception 'SYNTHETIC_AUDIT_FAILURE';end if;
 return new;
end $$;
create trigger bdc_test_audit_failure before insert on public.bdc_cash_audit for each row execute function pg_temp.bdc_test_audit_failure();
set local role authenticated;
do $$ declare ownerid constant text:='20000000-0000-4000-8000-000000000001'; day_now date:=(now() at time zone 'Asia/Jakarta')::date;pid uuid;ver bigint;r1 uuid;r2 uuid;ex uuid;res jsonb;
begin
 perform set_config('request.jwt.claim.sub',ownerid,true);
 select id,version into pid,ver from public.bdc_cash_periods where status='OPEN';
 begin perform public.bdc_mutate('create','80000000-0000-4000-8000-000000000001',pid,ver,p_kind=>'receipt',p_date=>day_now,p_amount=>100);raise exception 'Unexpected create success';exception when others then if sqlerrm<>'SYNTHETIC_AUDIT_FAILURE' then raise;end if;end;
 if exists(select 1 from public.bdc_cash_transactions) or (select version from public.bdc_cash_periods where id=pid)<>ver then raise exception 'Create not rolled back';end if;
 raise notice 'PASS forced audit failure rolls back receipt and version';
 res:=public.bdc_mutate('create',gen_random_uuid(),pid,ver,p_kind=>'receipt',p_date=>day_now,p_amount=>5000000);
 r1:=(res->>'transaction_id')::uuid;ver:=(res->>'version')::bigint;
 res:=public.bdc_mutate('create',gen_random_uuid(),pid,ver,p_kind=>'expense',p_date=>day_now,p_amount=>4000000,p_description=>'Synthetic expense');
 ex:=(res->>'transaction_id')::uuid;ver:=(res->>'version')::bigint;
 res:=public.bdc_mutate('create',gen_random_uuid(),pid,ver,p_kind=>'receipt',p_date=>day_now,p_amount=>7500000);
 r2:=(res->>'transaction_id')::uuid;ver:=(res->>'version')::bigint;
 begin perform public.bdc_receipt_action('reserve','80000000-0000-4000-8000-000000000002',ex,gen_random_uuid(),'image/png',100);raise exception 'Unexpected reservation success';exception when others then if sqlerrm<>'SYNTHETIC_AUDIT_FAILURE' then raise;end if;end;
 if exists(select 1 from public.bdc_cash_attachments) or (select version from public.bdc_cash_periods where id=pid)<>ver then raise exception 'Receipt reservation not rolled back';end if;
 raise notice 'PASS forced audit failure rolls back attachment reservation';
 begin perform public.bdc_mutate('handover','80000000-0000-4000-8000-000000000003',pid,ver,p_date=>day_now,p_amount=>8500000,p_confirm=>true);raise exception 'Unexpected close success';exception when others then if sqlerrm<>'SYNTHETIC_AUDIT_FAILURE' then raise;end if;end;
 if exists(select 1 from public.bdc_cash_handovers) or (select count(*) from public.bdc_cash_periods)<>1 or (select status from public.bdc_cash_periods where id=pid)<>'OPEN' or (select version from public.bdc_cash_periods where id=pid)<>ver then raise exception 'Handover not rolled back';end if;
 raise notice 'PASS forced audit failure rolls back entire close/next period';
 res:=public.bdc_mutate('handover',gen_random_uuid(),pid,ver,p_date=>day_now,p_amount=>8500000,p_confirm=>true);ver:=(res->>'version')::bigint;
 begin perform public.bdc_correct_closed(pid,ver,jsonb_build_array(jsonb_build_object('transaction_id',r1,'amount','500000','description',''),jsonb_build_object('transaction_id',r2,'amount','12000000','description','')),'Reconciled but negative chronological balance',true,gen_random_uuid());raise exception 'Negative correction accepted';exception when others then if sqlerrm<>'NEGATIVE_BALANCE' then raise;end if;end;
 if exists(select 1 from public.bdc_correction_groups) then raise exception 'Negative correction partial commit';end if;
 raise notice 'PASS balanced total but negative running balance rejected';
 begin perform public.bdc_correct_closed(pid,ver,jsonb_build_array(jsonb_build_object('transaction_id',ex,'amount','4000000','description','Corrected')),'Synthetic audit failure',true,'80000000-0000-4000-8000-000000000004');raise exception 'Unexpected correction success';exception when others then if sqlerrm<>'SYNTHETIC_AUDIT_FAILURE' then raise;end if;end;
 if exists(select 1 from public.bdc_correction_groups) or exists(select 1 from public.bdc_correction_items) or (select description from public.bdc_effective_transactions where id=ex)<>'Synthetic expense' or (select version from public.bdc_cash_periods where id=pid)<>ver then raise exception 'Correction not rolled back';end if;
 raise notice 'PASS forced audit failure rolls back correction group, items and version';
end $$;
reset role;
rollback;
select 'Fixture rows remaining',count(*) from public.bdc_cash_transactions;
select 'Test trigger remaining',count(*) from pg_trigger where tgname='bdc_test_audit_failure';
select 'Personal ledger hash',md5(jsonb_agg(to_jsonb(t) order by t.id)::text) from public.transactions t;