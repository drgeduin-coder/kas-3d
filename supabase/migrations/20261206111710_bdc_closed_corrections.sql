-- Corrections append versions; original transaction and handover rows remain immutable.
create table public.bdc_correction_groups (
 id uuid primary key default gen_random_uuid(),
 period_id uuid not null references public.bdc_cash_periods(id),
 version bigint not null,
 actor uuid not null references auth.users(id),
 request_id uuid not null,
 reason text not null check(length(trim(reason)) between 1 and 2000),
 before_totals jsonb not null,
 after_totals jsonb not null,
 created_at timestamptz not null default clock_timestamp(),
 unique(period_id,version),unique(actor,request_id)
);
create table public.bdc_correction_items (
 group_id uuid not null references public.bdc_correction_groups(id),
 transaction_id uuid not null references public.bdc_cash_transactions(id),
 before_amount bigint not null,
 after_amount bigint not null check(after_amount between 1 and 1000000000000),
 before_description text not null,
 after_description text not null check(length(after_description)<=500),
 primary key(group_id,transaction_id)
);
create index bdc_correction_items_tx_idx on public.bdc_correction_items(transaction_id);
alter table public.bdc_correction_groups enable row level security;
alter table public.bdc_correction_items enable row level security;
revoke all on public.bdc_correction_groups,public.bdc_correction_items from public,anon,authenticated;
grant select on public.bdc_correction_groups,public.bdc_correction_items to authenticated;
create policy bdc_correction_group_read on public.bdc_correction_groups for select to authenticated using(exists(select 1 from public.module_memberships m where m.module_id='bdc' and m.user_id=(select auth.uid())));
create policy bdc_correction_item_read on public.bdc_correction_items for select to authenticated using(exists(select 1 from public.bdc_correction_groups g where g.id=group_id));
create view public.bdc_effective_transactions with(security_invoker=true) as
select t.id,t.transaction_no,t.period_id,t.kind,t.transaction_date,coalesce(c.after_amount,t.amount) amount,
 coalesce(c.after_description,t.description) description,t.cashier,t.note,t.created_by,t.created_at,t.updated_by,t.updated_at,t.version,t.cancelled,t.cancelled_by,t.cancelled_at,
 t.amount original_amount,t.description original_description,c.group_id correction_group_id
from public.bdc_cash_transactions t left join lateral(
 select i.after_amount,i.after_description,i.group_id from public.bdc_correction_items i join public.bdc_correction_groups g on g.id=i.group_id where i.transaction_id=t.id order by g.version desc limit 1
)c on true;
revoke all on public.bdc_effective_transactions from public,anon,authenticated;
grant select on public.bdc_effective_transactions to authenticated;
create or replace view public.bdc_period_summary with(security_invoker=true) as
select p.id,p.period_no,p.status,p.version,p.opened_on,p.opened_at,p.closed_on,p.closed_at,p.closed_by,
 coalesce(t.receipts,0)::text receipts,coalesce(t.expenses,0)::text expenses,coalesce(h.amount,0)::text handovers,
 (coalesce(t.receipts,0)-coalesce(t.expenses,0)-coalesce(h.amount,0))::text balance,coalesce(t.entry_count,0) entry_count,
 p.closed_receipts::text original_receipts,p.closed_expenses::text original_expenses
from public.bdc_cash_periods p left join lateral(
 select sum(x.amount) filter(where x.kind='receipt') receipts,sum(x.amount) filter(where x.kind='expense') expenses,count(*) entry_count from public.bdc_effective_transactions x where x.period_id=p.id and not x.cancelled
)t on true left join public.bdc_cash_handovers h on h.period_id=p.id;
alter table public.bdc_cash_audit drop constraint bdc_cash_audit_operation_check;
alter table public.bdc_cash_audit add constraint bdc_cash_audit_operation_check check(operation in ('create','edit','cancel','handover','correction'));
create function bdc_private.correct_closed(p_period_id uuid,p_expected_version bigint,p_changes jsonb,p_reason text,p_confirm boolean,p_request_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor_id uuid:=auth.uid(); p public.bdc_cash_periods%rowtype; g public.bdc_correction_groups%rowtype;
 payload_json jsonb; journal_payload jsonb; result_json jsonb; old_totals jsonb; new_totals jsonb;
 change_row jsonb; t public.bdc_effective_transactions%rowtype; new_amount numeric; new_description text;
 receipts numeric; expenses numeric; changed_count integer:=0; ids uuid[]:='{}'; txid uuid;
begin
 if actor_id is null then raise exception 'FORBIDDEN' using errcode='42501';end if;
 perform 1 from public.cash_modules where id='bdc' for update;
 if not exists(select 1 from public.module_memberships mm join public.members m on m.user_id=mm.user_id where mm.module_id='bdc' and mm.role='owner' and mm.user_id=actor_id and m.active) then raise exception 'FORBIDDEN' using errcode='42501';end if;
 if p_period_id is null or p_expected_version is null or p_request_id is null or p_confirm is distinct from true or length(trim(coalesce(p_reason,''))) not between 1 and 2000 or jsonb_typeof(p_changes) is distinct from 'array' then raise exception 'VALIDATION_ERROR';end if;
 if jsonb_array_length(p_changes) not between 1 and 50 then raise exception 'VALIDATION_ERROR';end if;
 payload_json:=jsonb_build_object('operation','correction','period_id',p_period_id,'expected_version',p_expected_version,'changes',p_changes,'reason',p_reason,'confirm',p_confirm);
 select j.payload,j.result into journal_payload,result_json from bdc_private.request_journal j where j.actor=actor_id and j.request_id=p_request_id;
 if found then if journal_payload is distinct from payload_json then raise exception 'REQUEST_CONFLICT';end if;return result_json;end if;
 select * into p from public.bdc_cash_periods where id=p_period_id and status='CLOSED' for update;
 if not found then raise exception 'PERIOD_NOT_CLOSED';end if;
 if p.version<>p_expected_version then raise exception 'STALE_VERSION';end if;
 select jsonb_build_object('receipts',s.receipts,'expenses',s.expenses,'handover',s.handovers) into old_totals from public.bdc_period_summary s where s.id=p.id;
 insert into public.bdc_correction_groups(period_id,version,actor,request_id,reason,before_totals,after_totals)
 values(p.id,p.version+1,actor_id,p_request_id,trim(p_reason),old_totals,old_totals) returning * into g;
 for change_row in select value from jsonb_array_elements(p_changes) loop
  if jsonb_typeof(change_row)<>'object' or jsonb_typeof(change_row->'transaction_id') is distinct from 'string' or jsonb_typeof(change_row->'amount') not in ('number','string') or jsonb_typeof(change_row->'description') is distinct from 'string' or (change_row - array['transaction_id','amount','description']) <> '{}'::jsonb then raise exception 'VALIDATION_ERROR';end if;
  if (change_row->>'transaction_id') !~ '^[0-9a-fA-F-]{36}$' or (change_row->>'amount') !~ '^[0-9]{1,13}$' then raise exception 'VALIDATION_ERROR';end if;
  txid:=(change_row->>'transaction_id')::uuid;new_amount:=(change_row->>'amount')::numeric;new_description:=trim(change_row->>'description');
  if txid=any(ids) or new_amount not between 1 and 1000000000000 or length(new_description)>500 then raise exception 'VALIDATION_ERROR';end if;
  ids:=array_append(ids,txid);
  select * into t from public.bdc_effective_transactions where id=txid and period_id=p.id and not cancelled;
  if not found or (t.kind='expense' and new_description='') then raise exception 'VALIDATION_ERROR';end if;
  if t.amount=new_amount and t.description=new_description then raise exception 'NO_CHANGE';end if;
  insert into public.bdc_correction_items(group_id,transaction_id,before_amount,after_amount,before_description,after_description) values(g.id,t.id,t.amount,new_amount::bigint,t.description,new_description);
  changed_count:=changed_count+1;
 end loop;
 select coalesce(sum(amount) filter(where kind='receipt'),0),coalesce(sum(amount) filter(where kind='expense'),0) into receipts,expenses from public.bdc_effective_transactions where period_id=p.id and not cancelled;
 if receipts-expenses<>p.closed_handover then raise exception 'UNRECONCILED_HANDOVER';end if;
 if exists(select 1 from(select sum(case when kind='receipt' then amount else -amount end) over(order by transaction_date,transaction_no rows unbounded preceding) running_balance from public.bdc_effective_transactions where period_id=p.id and not cancelled) x where running_balance<0) then raise exception 'NEGATIVE_BALANCE';end if;
 new_totals:=jsonb_build_object('receipts',receipts::text,'expenses',expenses::text,'handover',p.closed_handover::text);
 update public.bdc_correction_groups set after_totals=new_totals where id=g.id;
 update public.bdc_cash_periods set version=version+1 where id=p.id;
 result_json:=jsonb_build_object('correction_id',g.id,'period_id',p.id,'version',g.version,'changed',changed_count,'totals',new_totals);
 insert into public.bdc_cash_audit(period_id,actor,operation,request_id,before_data,after_data)
 values(p.id,actor_id,'correction',p_request_id,old_totals,jsonb_build_object('group_id',g.id,'reason',g.reason,'totals',new_totals,'changes',p_changes));
 insert into bdc_private.request_journal(actor,request_id,payload,result) values(actor_id,p_request_id,payload_json,result_json);
 return result_json;
end $$;
create function public.bdc_correct_closed(p_period_id uuid,p_expected_version bigint,p_changes jsonb,p_reason text,p_confirm boolean,p_request_id uuid)
returns jsonb language sql security invoker set search_path='' as $$select bdc_private.correct_closed(p_period_id,p_expected_version,p_changes,p_reason,p_confirm,p_request_id)$$;
revoke all on function bdc_private.correct_closed(uuid,bigint,jsonb,text,boolean,uuid),public.bdc_correct_closed(uuid,bigint,jsonb,text,boolean,uuid) from public,anon,authenticated;
grant execute on function bdc_private.correct_closed(uuid,bigint,jsonb,text,boolean,uuid),public.bdc_correct_closed(uuid,bigint,jsonb,text,boolean,uuid) to authenticated;
