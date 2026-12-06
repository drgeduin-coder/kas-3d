-- Module owners manage admin memberships, never global account roles or owner grants.
create table public.module_access_audit(
 id bigint generated always as identity primary key,
 module_id text not null references public.cash_modules(id),
 target_user uuid not null references public.members(user_id),
 actor uuid not null references auth.users(id),
 granted_before boolean not null,
 granted_after boolean not null,
 reason text not null check(length(trim(reason)) between 1 and 500),
 request_id uuid not null,
 occurred_at timestamptz not null default clock_timestamp(),
 unique(actor,request_id),
 check(granted_before<>granted_after)
);
alter table public.module_access_audit enable row level security;
revoke all on public.module_access_audit from public,anon,authenticated;
grant select on public.module_access_audit to authenticated;
create policy module_access_audit_owner on public.module_access_audit for select to authenticated using(exists(select 1 from public.module_memberships m where m.module_id=module_access_audit.module_id and m.role='owner' and m.user_id=(select auth.uid())));
create table bdc_private.access_requests(
 actor uuid not null references auth.users(id),
 request_id uuid not null,
 payload jsonb not null,
 result jsonb not null,
 primary key(actor,request_id)
);
alter table bdc_private.access_requests enable row level security;
revoke all on bdc_private.access_requests from public,anon,authenticated;
create function bdc_private.actor_labels() returns table(user_id uuid,display_name text)
 language plpgsql stable security definer set search_path='' as $$
begin
 if not exists(select 1 from public.module_memberships mm join public.members m on m.user_id=mm.user_id where mm.module_id='bdc' and m.active and mm.user_id=auth.uid()) then raise exception 'FORBIDDEN' using errcode='42501';end if;
 return query select m.user_id,m.display_name from public.members m where
 exists(select 1 from public.module_memberships mm where mm.module_id='bdc' and mm.user_id=m.user_id)
 or exists(select 1 from public.bdc_cash_transactions t where t.created_by=m.user_id or t.updated_by=m.user_id or t.cancelled_by=m.user_id)
 or exists(select 1 from public.bdc_cash_handovers h where h.confirmed_by=m.user_id);
end $$;
create function public.bdc_actor_labels() returns table(user_id uuid,display_name text) language sql stable security invoker set search_path='' as $$select * from bdc_private.actor_labels()$$;
create function bdc_private.admin_roster(p_module text) returns table(user_id uuid,display_name text,active boolean)
 language plpgsql stable security definer set search_path='' as $$
begin
 if not exists(select 1 from public.module_memberships mm join public.members m on m.user_id=mm.user_id where mm.module_id=p_module and mm.role='owner' and m.active and mm.user_id=auth.uid()) then raise exception 'FORBIDDEN' using errcode='42501';end if;
 return query select m.user_id,m.display_name,m.active from public.module_memberships mm join public.members m on m.user_id=mm.user_id where mm.module_id=p_module and mm.role='admin' order by m.display_name,m.user_id;
end $$;
create function public.module_admin_roster(p_module text) returns table(user_id uuid,display_name text,active boolean) language sql stable security invoker set search_path='' as $$select * from bdc_private.admin_roster(p_module)$$;
create function bdc_private.set_admin_access(p_module text,p_target uuid,p_grant boolean,p_expected boolean,p_reason text,p_request_id uuid)
 returns jsonb language plpgsql security definer set search_path='' as $$
declare actor_id uuid:=auth.uid(); target_role text; target_active boolean; current_role text; granted boolean; payload_json jsonb; journal_payload jsonb; result_json jsonb;
begin
 if actor_id is null then raise exception 'FORBIDDEN' using errcode='42501';end if;
 if p_module is null or p_module not in ('personal','bdc') or p_target is null or p_grant is null or p_expected is null or p_request_id is null or length(trim(coalesce(p_reason,''))) not between 1 and 500 then raise exception 'VALIDATION_ERROR';end if;
 perform 1 from public.cash_modules where id=p_module for update;
 if not exists(select 1 from public.module_memberships mm join public.members m on m.user_id=mm.user_id where mm.module_id=p_module and mm.role='owner' and m.active and mm.user_id=actor_id) then raise exception 'FORBIDDEN' using errcode='42501';end if;
 payload_json:=jsonb_build_object('module',p_module,'target',p_target,'grant',p_grant,'expected',p_expected,'reason',p_reason);
 select j.payload,j.result into journal_payload,result_json from bdc_private.access_requests j where j.actor=actor_id and j.request_id=p_request_id;
 if found then if journal_payload is distinct from payload_json then raise exception 'REQUEST_CONFLICT';end if;return result_json;end if;
 select m.role,m.active into target_role,target_active from public.members m where m.user_id=p_target;
 if not found or target_role<>'admin' or (p_grant and not target_active) then raise exception 'ADMIN_ACCOUNT_NOT_ELIGIBLE';end if;
 select mm.role into current_role from public.module_memberships mm where mm.module_id=p_module and mm.user_id=p_target;
 if current_role='owner' then raise exception 'OWNER_PROTECTED';end if;
 granted:=current_role='admin';granted:=coalesce(granted,false);
 if p_expected<>granted then raise exception 'STALE_MEMBERSHIP';end if;
 if p_grant=granted then raise exception 'NO_CHANGE';end if;
 if p_grant then insert into public.module_memberships(module_id,user_id,role) values(p_module,p_target,'admin');else delete from public.module_memberships where module_id=p_module and user_id=p_target and role='admin';end if;
 insert into public.module_access_audit(module_id,target_user,actor,granted_before,granted_after,reason,request_id) values(p_module,p_target,actor_id,granted,p_grant,trim(p_reason),p_request_id);
 result_json:=jsonb_build_object('module_id',p_module,'user_id',p_target,'granted',p_grant);
 insert into bdc_private.access_requests(actor,request_id,payload,result) values(actor_id,p_request_id,payload_json,result_json);
 return result_json;
end $$;
create function public.set_module_admin_access(p_module text,p_target uuid,p_grant boolean,p_expected boolean,p_reason text,p_request_id uuid) returns jsonb language sql security invoker set search_path='' as $$select bdc_private.set_admin_access(p_module,p_target,p_grant,p_expected,p_reason,p_request_id)$$;
revoke all on function bdc_private.actor_labels(),public.bdc_actor_labels(),bdc_private.admin_roster(text),public.module_admin_roster(text),bdc_private.set_admin_access(text,uuid,boolean,boolean,text,uuid),public.set_module_admin_access(text,uuid,boolean,boolean,text,uuid) from public,anon,authenticated;
grant execute on function bdc_private.actor_labels(),public.bdc_actor_labels(),bdc_private.admin_roster(text),public.module_admin_roster(text),bdc_private.set_admin_access(text,uuid,boolean,boolean,text,uuid),public.set_module_admin_access(text,uuid,boolean,boolean,text,uuid) to authenticated;
