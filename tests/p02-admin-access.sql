begin;
insert into auth.users(id,email) values
('50000000-0000-4000-8000-000000000001','fixture-new-admin@example.invalid'),
('50000000-0000-4000-8000-000000000002','fixture-personal-only@example.invalid');
insert into public.members(user_id,role,display_name) values
('50000000-0000-4000-8000-000000000001','admin','Synthetic new admin'),
('50000000-0000-4000-8000-000000000002','admin','Synthetic personal admin');
insert into public.module_memberships(module_id,user_id,role) values('personal','50000000-0000-4000-8000-000000000002','admin');
set local role authenticated;
do $$ declare owner_id constant text:='20000000-0000-4000-8000-000000000001'; target constant uuid:='50000000-0000-4000-8000-000000000001'; personal_id constant text:='50000000-0000-4000-8000-000000000002'; req uuid:=gen_random_uuid(); a jsonb;b jsonb;
begin
 perform set_config('request.jwt.claim.sub',owner_id,true);
 a:=public.set_module_admin_access('bdc',target,true,false,'Synthetic BDC grant',req);
 b:=public.set_module_admin_access('bdc',target,true,false,'Synthetic BDC grant',req);
 if a is distinct from b or (select count(*) from public.module_access_audit)<>1 or (select count(*) from public.module_admin_roster('bdc'))<>1 then raise exception 'Grant/replay audit mismatch';end if;
 if not exists(select 1 from public.bdc_actor_labels() l where l.user_id=target and l.display_name='Synthetic new admin') or exists(select 1 from public.bdc_actor_labels() l where l.user_id=personal_id::uuid) then raise exception 'Actor labels scope mismatch';end if;
 raise notice 'PASS owner grant, roster, scoped labels, idempotency';
 begin perform public.set_module_admin_access('bdc',target,false,false,'Stale revoke',gen_random_uuid());raise exception 'Stale grant state accepted';exception when others then if sqlerrm<>'STALE_MEMBERSHIP' then raise;end if;end;
 begin perform public.set_module_admin_access('bdc',owner_id::uuid,false,true,'Forbidden owner revoke',gen_random_uuid());raise exception 'Owner revoked';exception when others then if sqlerrm not in ('ADMIN_ACCOUNT_NOT_ELIGIBLE','OWNER_PROTECTED') then raise;end if;end;
 perform set_config('request.jwt.claim.sub',target::text,true);
 if (select count(*) from public.module_memberships)<>1 or exists(select 1 from public.transactions) then raise exception 'Grant leaked personal';end if;
 begin perform public.set_module_admin_access('personal',target,true,false,'Forbidden',gen_random_uuid());raise exception 'Admin escalation accepted';exception when insufficient_privilege then null;end;
 begin perform public.module_admin_roster('bdc');raise exception 'Admin roster exposed';exception when insufficient_privilege then null;end;
 if exists(select 1 from public.module_access_audit) then raise exception 'Admin audit visible';end if;
 raise notice 'PASS BDC-only isolation and admin management denial';
 perform set_config('request.jwt.claim.sub',personal_id,true);
 begin perform public.bdc_actor_labels();raise exception 'Personal-only sees BDC actors';exception when insufficient_privilege then null;end;
 perform set_config('request.jwt.claim.sub',owner_id,true);
 perform public.set_module_admin_access('bdc',target,false,true,'Synthetic revoke',gen_random_uuid());
 if (select count(*) from public.module_access_audit)<>2 or exists(select 1 from public.module_admin_roster('bdc')) then raise exception 'Revoke audit mismatch';end if;
 perform set_config('request.jwt.claim.sub',target::text,true);
 if exists(select 1 from public.bdc_period_summary) or exists(select 1 from public.module_memberships) then raise exception 'Revocation ineffective';end if;
 raise notice 'PASS revoke immediate database denial and audit';
end $$;
reset role;
rollback;
select 'Post-test access audit',count(*) from public.module_access_audit;