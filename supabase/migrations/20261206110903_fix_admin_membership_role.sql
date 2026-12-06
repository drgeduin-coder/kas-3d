create or replace function bdc_private.set_admin_access(p_module text,p_target uuid,p_grant boolean,p_expected boolean,p_reason text,p_request_id uuid)
 returns jsonb language plpgsql security definer set search_path='' as $$
declare actor_id uuid:=auth.uid(); target_role text; target_active boolean; v_membership_role text; granted boolean; payload_json jsonb; journal_payload jsonb; result_json jsonb;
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
 select mm.role into v_membership_role from public.module_memberships mm where mm.module_id=p_module and mm.user_id=p_target;
 if v_membership_role='owner' then raise exception 'OWNER_PROTECTED';end if;
 granted:=v_membership_role='admin';granted:=coalesce(granted,false);
 if p_expected<>granted then raise exception 'STALE_MEMBERSHIP';end if;
 if p_grant=granted then raise exception 'NO_CHANGE';end if;
 if p_grant then insert into public.module_memberships(module_id,user_id,role) values(p_module,p_target,'admin');else delete from public.module_memberships where module_id=p_module and user_id=p_target and role='admin';end if;
 insert into public.module_access_audit(module_id,target_user,actor,granted_before,granted_after,reason,request_id) values(p_module,p_target,actor_id,granted,p_grant,trim(p_reason),p_request_id);
 result_json:=jsonb_build_object('module_id',p_module,'user_id',p_target,'granted',p_grant);
 insert into bdc_private.access_requests(actor,request_id,payload,result) values(actor_id,p_request_id,payload_json,result_json);
 return result_json;
end $$;
