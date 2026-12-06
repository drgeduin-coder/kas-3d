begin;
insert into auth.users(id,email) values
('30000000-0000-4000-8000-000000000001','fixture-dual-admin@example.invalid'),
('30000000-0000-4000-8000-000000000002','fixture-bdc-admin@example.invalid'),
('30000000-0000-4000-8000-000000000003','fixture-inactive@example.invalid'),
('30000000-0000-4000-8000-000000000004','fixture-outsider@example.invalid');
insert into public.members(user_id,role,display_name,active) values
('30000000-0000-4000-8000-000000000001','admin','Synthetic dual admin',true),
('30000000-0000-4000-8000-000000000002','admin','Synthetic BDC admin',true),
('30000000-0000-4000-8000-000000000003','owner','Synthetic inactive',false);
insert into public.module_memberships(module_id,user_id,role) values
('personal','30000000-0000-4000-8000-000000000001','admin'),
('bdc','30000000-0000-4000-8000-000000000001','admin'),
('bdc','30000000-0000-4000-8000-000000000002','admin'),
('personal','30000000-0000-4000-8000-000000000003','owner'),
('bdc','30000000-0000-4000-8000-000000000003','owner');
set local role authenticated;
select set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',true);
do $$ begin
 if (select count(*) from public.module_memberships) <> 2 or (select count(*) from public.cash_modules) <> 2 or (select count(*) from public.transactions) <> 2 or (select count(*) from public.transaction_audit) <> 2 then raise exception 'Owner backfill regression'; end if;
 raise notice 'PASS owner backfill and existing read';
 insert into public.transactions(kind,amount,description) values ('funding',100000,'P02 synthetic owner funding');
 raise notice 'PASS owner funding preserved';
end $$;
select set_config('request.jwt.claim.sub','30000000-0000-4000-8000-000000000001',true);
do $$ begin
 if (select count(*) from public.module_memberships) <> 2 or (select count(*) from public.transactions) <> 3 then raise exception 'Dual admin regression'; end if;
 insert into public.transactions(kind,category_id,amount,description) select 'expense',id,1000,'P02 synthetic admin expense' from public.categories where name='Makanan';
 update public.transactions set amount=2000 where description='P02 synthetic admin expense';
 if (select amount from public.transactions where description='P02 synthetic admin expense') is distinct from 2000 then raise exception 'Admin edit failed'; end if;
 raise notice 'PASS dual admin read insert edit';
 begin insert into public.transactions(kind,amount,description) values ('funding',1,'Forbidden'); raise exception 'Admin funding allowed'; exception when insufficient_privilege then null; end;
 begin update public.transactions set cancelled=true where description='P02 synthetic admin expense'; raise exception 'Admin cancel allowed'; exception when insufficient_privilege then null; end;
 if exists(select 1 from public.transaction_audit) then raise exception 'Admin audit exposed'; end if;
 raise notice 'PASS personal admin restrictions preserved';
end $$;
select set_config('request.jwt.claim.sub','30000000-0000-4000-8000-000000000002',true);
do $$ declare changed integer; begin
 if (select count(*) from public.module_memberships) <> 1 or (select count(*) from public.cash_modules) <> 1 or not exists(select 1 from public.module_memberships where module_id='bdc') then raise exception 'BDC scope mismatch'; end if;
 if exists(select 1 from public.transactions) or exists(select 1 from public.categories) or exists(select 1 from public.transaction_audit) then raise exception 'Personal data exposed'; end if;
 raise notice 'PASS BDC-only personal data denied';
 begin insert into public.transactions(kind,amount,description) values ('funding',1,'Forbidden'); raise exception 'Cross-module funding allowed'; exception when insufficient_privilege then null; end;
 update public.transactions set amount=1 where description='P02 synthetic owner funding';
 get diagnostics changed=row_count; if changed<>0 then raise exception 'Cross-module update allowed'; end if;
 begin insert into public.module_memberships(module_id,user_id,role) values ('personal','30000000-0000-4000-8000-000000000002','owner'); raise exception 'Membership escalation allowed'; exception when insufficient_privilege then null; end;
 raise notice 'PASS BDC-only mutation and escalation denied';
end $$;
select set_config('request.jwt.claim.sub','30000000-0000-4000-8000-000000000003',true);
do $$ begin if exists(select 1 from public.module_memberships) or exists(select 1 from public.transactions) then raise exception 'Inactive access allowed'; end if; raise notice 'PASS inactive denied'; end $$;
select set_config('request.jwt.claim.sub','30000000-0000-4000-8000-000000000004',true);
do $$ begin if exists(select 1 from public.module_memberships) or exists(select 1 from public.transactions) then raise exception 'Outsider access allowed'; end if; raise notice 'PASS outsider denied'; end $$;
reset role;
rollback;
select 'PASS rollback ledger count',count(*),sum(amount) from public.transactions;