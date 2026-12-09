-- DEVELOPMENT DRAFT ONLY. Not a migration until locally generated and verified.
-- Additive schema; no existing financial rows moved, modified or deleted.
-- Activation requires explicit owner reconciliation of legacy physical cash.
create schema personal_private;
revoke all on schema personal_private from public,anon,authenticated;
grant usage on schema personal_private to authenticated;

create table public.personal_cash_control(
 singleton boolean primary key default true check(singleton),
 revision bigint not null default 0 check(revision>=0),
 activated_at timestamptz,
 activated_by uuid references auth.users(id),
 legacy_closed_on date,
 legacy_return_amount numeric check(legacy_return_amount>=0 and trunc(legacy_return_amount)=legacy_return_amount),
 check((activated_at is null and activated_by is null and legacy_closed_on is null and legacy_return_amount is null)
    or (activated_at is not null and activated_by is not null and legacy_closed_on is not null and legacy_return_amount is not null))
);
insert into public.personal_cash_control(singleton) values(true);

create table public.personal_cash_sessions(
 id uuid primary key default gen_random_uuid(),
 session_no integer not null unique check(session_no>0),
 status text not null default 'OPEN' check(status in ('OPEN','CLOSED')),
 opened_on date not null,
 opened_at timestamptz not null default clock_timestamp(),
 opened_by uuid not null references auth.users(id),
 closed_on date,
 closed_at timestamptz,
 closed_by uuid references auth.users(id),
 returned numeric check(returned>=0 and trunc(returned)=returned),
 original_funding numeric check(original_funding>=0 and trunc(original_funding)=original_funding),
 original_expenses numeric check(original_expenses>=0 and trunc(original_expenses)=original_expenses),
 check((status='OPEN' and closed_on is null and closed_at is null and closed_by is null and returned is null and original_funding is null and original_expenses is null)
 or (status='CLOSED' and closed_on is not null and closed_on>=opened_on and closed_at is not null and closed_by is not null and returned is not null and original_funding is not null and original_expenses is not null and original_funding-original_expenses=returned))
);
create unique index personal_one_open_session on public.personal_cash_sessions(status) where status='OPEN';
alter table public.transactions add column personal_session_id uuid references public.personal_cash_sessions(id);
create index personal_tx_session_date on public.transactions(personal_session_id,transaction_date,created_at,id);
create unique index personal_one_funding_per_session on public.transactions(personal_session_id) where personal_session_id is not null and kind='funding';

create table public.personal_correction_groups(
 id uuid primary key default gen_random_uuid(),
 session_id uuid not null references public.personal_cash_sessions(id),
 revision bigint not null unique,
 actor uuid not null references auth.users(id),
 request_id uuid not null,
 reason text not null check(length(trim(reason)) between 1 and 2000),
 before_totals jsonb not null,
 after_totals jsonb not null,
 created_at timestamptz not null default clock_timestamp(),
 unique(actor,request_id)
);
create table public.personal_correction_items(
 group_id uuid not null references public.personal_correction_groups(id),
 transaction_id uuid not null references public.transactions(id),
 before_amount bigint not null,
 after_amount bigint not null check(after_amount between 1 and 1000000000000),
 before_description text not null,
 after_description text not null check(length(trim(after_description)) between 1 and 500),
 primary key(group_id,transaction_id)
);
create index personal_correction_tx_idx on public.personal_correction_items(transaction_id);
create table public.personal_cash_audit(
 id bigint generated always as identity primary key,
 session_id uuid references public.personal_cash_sessions(id),
 actor uuid not null references auth.users(id),
 operation text not null check(operation in ('activate','open','close','correct')),
 request_id uuid not null,
 before_data jsonb,
 after_data jsonb not null,
 occurred_at timestamptz not null default clock_timestamp(),
 unique(actor,request_id)
);
create table personal_private.request_journal(
 actor uuid not null references auth.users(id), request_id uuid not null,
 payload jsonb not null, result jsonb not null, created_at timestamptz not null default clock_timestamp(),
 primary key(actor,request_id)
);
alter table personal_private.request_journal enable row level security;
revoke all on personal_private.request_journal from public,anon,authenticated;

alter table public.personal_cash_control enable row level security;
alter table public.personal_cash_sessions enable row level security;
alter table public.personal_correction_groups enable row level security;
alter table public.personal_correction_items enable row level security;
alter table public.personal_cash_audit enable row level security;
revoke all on public.personal_cash_control,public.personal_cash_sessions,public.personal_correction_groups,public.personal_correction_items,public.personal_cash_audit from public,anon,authenticated;
grant select on public.personal_cash_control,public.personal_cash_sessions,public.personal_correction_groups,public.personal_correction_items,public.personal_cash_audit to authenticated;
create policy personal_control_read on public.personal_cash_control for select to authenticated using(exists(select 1 from public.module_memberships m where m.module_id='personal' and m.user_id=(select auth.uid())));
create policy personal_session_read on public.personal_cash_sessions for select to authenticated using(exists(select 1 from public.module_memberships m where m.module_id='personal' and m.user_id=(select auth.uid())));
create policy personal_correction_group_read on public.personal_correction_groups for select to authenticated using(exists(select 1 from public.module_memberships m where m.module_id='personal' and m.user_id=(select auth.uid())));
create policy personal_correction_item_read on public.personal_correction_items for select to authenticated using(exists(select 1 from public.personal_correction_groups g where g.id=group_id));
create policy personal_cash_audit_read on public.personal_cash_audit for select to authenticated using(exists(select 1 from public.module_memberships m where m.module_id='personal' and m.user_id=(select auth.uid()) and m.role='owner'));

-- Old direct client writes remain available BEFORE explicit activation only.
-- No new column-write grants. Once activated, all writes use the checked RPC.
create policy personal_legacy_insert_guard on public.transactions as restrictive for insert to authenticated
 with check(personal_session_id is null and exists(select 1 from public.personal_cash_control c where c.activated_at is null));
create policy personal_legacy_update_guard on public.transactions as restrictive for update to authenticated
 using(personal_session_id is null and exists(select 1 from public.personal_cash_control c where c.activated_at is null))
 with check(personal_session_id is null and exists(select 1 from public.personal_cash_control c where c.activated_at is null));

create view public.personal_effective_transactions with(security_invoker=true) as
select t.id,t.kind,t.transaction_date,t.category_id,coalesce(c.after_amount,t.amount) amount,
 coalesce(c.after_description,t.description) description,t.note,t.created_by,t.created_at,t.updated_at,t.cancelled,t.personal_session_id,
 t.amount original_amount,t.description original_description,c.group_id correction_group_id
from public.transactions t left join lateral(
 select i.after_amount,i.after_description,i.group_id from public.personal_correction_items i
 join public.personal_correction_groups g on g.id=i.group_id where i.transaction_id=t.id order by g.revision desc limit 1
)c on true;
create view public.personal_cash_state with(security_invoker=true) as
select c.revision::text revision,c.activated_at,c.activated_by,c.legacy_closed_on,c.legacy_return_amount::text legacy_return_amount,
 coalesce(t.funding,0)::text legacy_funding,coalesce(t.expenses,0)::text legacy_expenses,
 (coalesce(t.funding,0)-coalesce(t.expenses,0)-coalesce(c.legacy_return_amount,0))::text legacy_balance
from public.personal_cash_control c left join lateral(
 select sum(amount) filter(where kind='funding') funding,sum(amount) filter(where kind='expense') expenses
 from public.personal_effective_transactions where personal_session_id is null and not cancelled
)t on true;
create view public.personal_session_summary with(security_invoker=true) as
select p.id,p.session_no,p.status,p.opened_on,p.opened_at,p.opened_by,p.closed_on,p.closed_at,p.closed_by,
 coalesce(t.funding,0)::text funding,coalesce(t.expenses,0)::text expenses,coalesce(p.returned,0)::text returned,
 (coalesce(t.funding,0)-coalesce(t.expenses,0)-coalesce(p.returned,0))::text balance,
 p.original_funding::text original_funding,p.original_expenses::text original_expenses
from public.personal_cash_sessions p left join lateral(
 select sum(amount) filter(where kind='funding') funding,sum(amount) filter(where kind='expense') expenses
 from public.personal_effective_transactions where personal_session_id=p.id and not cancelled
)t on true;
revoke all on public.personal_effective_transactions,public.personal_cash_state,public.personal_session_summary from public,anon,authenticated;
grant select on public.personal_effective_transactions,public.personal_cash_state,public.personal_session_summary to authenticated;

-- Serialize old and new writes against activation/close. No legacy row can be
-- assigned to a session, and no closed transaction can be edited in place.
create function personal_private.guard_tx() returns trigger language plpgsql security definer set search_path='' as $$
declare c public.personal_cash_control%rowtype; p public.personal_cash_sessions%rowtype;
begin
 perform 1 from public.cash_modules where id='personal' for update;
 select * into strict c from public.personal_cash_control where singleton;
 if tg_op='UPDATE' then
  if new.personal_session_id is distinct from old.personal_session_id then raise exception 'SESSION_IMMUTABLE';end if;
 end if;
 if c.activated_at is null then
  if new.personal_session_id is not null then raise exception 'SESSION_NOT_ACTIVATED';end if;
 else
  if new.personal_session_id is null then raise exception 'LEGACY_LOCKED';end if;
  select * into p from public.personal_cash_sessions where id=new.personal_session_id and status='OPEN';
  if not found then raise exception 'SESSION_CLOSED';end if;
  if new.transaction_date<p.opened_on or new.transaction_date>(now() at time zone 'Asia/Jakarta')::date then raise exception 'DATE_OUTSIDE_SESSION';end if;
  if new.kind='funding' and (new.cancelled or new.transaction_date<>p.opened_on) then raise exception 'FUNDING_REQUIRED';end if;
 end if;
 update public.personal_cash_control set revision=revision+1 where singleton;
 return new;
end $$;
revoke all on function personal_private.guard_tx() from public,anon,authenticated;
create trigger personal_session_guard before insert or update on public.transactions for each row execute function personal_private.guard_tx();

create function personal_private.mutate(p_action text,p_expected_revision bigint,p_request_id uuid,p_data jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor_id uuid:=auth.uid(); actor_role text; c public.personal_cash_control%rowtype;
 p public.personal_cash_sessions%rowtype; t public.personal_effective_transactions%rowtype;
 today_date date:=(now() at time zone 'Asia/Jakarta')::date; tx_date date;
 session_id uuid; tx_id uuid; category uuid; tx_kind text;
 amount_value numeric; funding_total numeric; expense_total numeric;
 description_value text; note_value text; reason_value text;
 payload_json jsonb; journal_payload jsonb; result_json jsonb; before_json jsonb; after_json jsonb;
 group_id_value uuid; change_row jsonb; ids uuid[]:='{}'; next_revision bigint;
begin
 if actor_id is null then raise exception 'FORBIDDEN' using errcode='42501';end if;
 perform 1 from public.cash_modules where id='personal' for update;
 select mm.role into actor_role from public.module_memberships mm join public.members m on m.user_id=mm.user_id
 where mm.module_id='personal' and mm.user_id=actor_id and m.active;
 if not found then raise exception 'FORBIDDEN' using errcode='42501';end if;
 if p_action is null or p_action not in ('activate','open','create','edit','cancel','close','correct') or p_expected_revision is null or p_expected_revision<0 or p_request_id is null or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'VALIDATION_ERROR';end if;
 if p_action in ('activate','open','cancel','close','correct') and actor_role<>'owner' then raise exception 'FORBIDDEN' using errcode='42501';end if;
 payload_json:=jsonb_build_object('action',p_action,'expected_revision',p_expected_revision,'data',p_data);
 select j.payload,j.result into journal_payload,result_json from personal_private.request_journal j where j.actor=actor_id and j.request_id=p_request_id;
 if found then
  if journal_payload is distinct from payload_json then raise exception 'REQUEST_CONFLICT';end if;
  return result_json;
 end if;
 select * into strict c from public.personal_cash_control where singleton;
 if c.revision<>p_expected_revision then raise exception 'STALE_VERSION';end if;
 if p_action<>'activate' and c.activated_at is null then raise exception 'SESSION_NOT_ACTIVATED';end if;
 if p_action in ('activate','open','create','edit','close') then
  if coalesce(p_data->>'amount','') !~ '^[0-9]{1,24}$' then raise exception 'INVALID_AMOUNT';end if;
  amount_value:=(p_data->>'amount')::numeric;
  if p_action in ('open','create','edit') and amount_value not between 1 and 1000000000000 then raise exception 'INVALID_AMOUNT';end if;
 end if;
 if p_action in ('activate','close','correct') and p_data->'confirm' is distinct from 'true'::jsonb then raise exception 'CONFIRM_REQUIRED';end if;
 if p_action='activate' then
  if c.activated_at is not null then raise exception 'ALREADY_ACTIVATED';end if;
  select coalesce(sum(amount) filter(where kind='funding'),0),coalesce(sum(amount) filter(where kind='expense'),0)
  into funding_total,expense_total from public.transactions where personal_session_id is null and not cancelled;
  if exists(select 1 from public.transactions where personal_session_id is null and not cancelled and transaction_date>today_date) then raise exception 'FUTURE_LEGACY_TRANSACTION';end if;
  if funding_total-expense_total<>amount_value then raise exception 'CASH_MISMATCH';end if;
  before_json:=jsonb_build_object('legacy_funding',funding_total::text,'legacy_expenses',expense_total::text);
  update public.personal_cash_control set activated_at=clock_timestamp(),activated_by=actor_id,legacy_closed_on=today_date,legacy_return_amount=amount_value,revision=revision+1 where singleton;
  after_json:=jsonb_build_object('legacy_return',amount_value::text,'closed_on',today_date);
 elsif p_action='open' then
  if exists(select 1 from public.personal_cash_sessions where status='OPEN') then raise exception 'OPEN_SESSION_EXISTS';end if;
  note_value:=coalesce(p_data->>'note','');
  if length(note_value)>2000 then raise exception 'VALIDATION_ERROR';end if;
  insert into public.personal_cash_sessions(session_no,opened_on,opened_by)
   select coalesce(max(session_no),0)+1,today_date,actor_id from public.personal_cash_sessions returning * into p;
  session_id:=p.id;
  insert into public.transactions(kind,transaction_date,amount,description,note,created_by,personal_session_id)
   values('funding',today_date,amount_value::bigint,'Dana Owner',note_value,actor_id,p.id) returning id into tx_id;
  after_json:=jsonb_build_object('session_no',p.session_no,'funding',amount_value::text,'funding_transaction_id',tx_id);
 else
  if coalesce(p_data->>'session_id','') !~ '^[0-9a-fA-F-]{36}$' then raise exception 'SESSION_REQUIRED';end if;
  session_id:=(p_data->>'session_id')::uuid;
  select * into p from public.personal_cash_sessions where id=session_id;
  if not found then raise exception 'SESSION_NOT_FOUND';end if;
  if p_action='correct' then
   if p.status<>'CLOSED' then raise exception 'SESSION_NOT_CLOSED';end if;
  elsif p.status<>'OPEN' then raise exception 'SESSION_CLOSED';end if;
  if p_action='close' then
   select funding::numeric,expenses::numeric into funding_total,expense_total from public.personal_session_summary where id=p.id;
   if funding_total-expense_total<>amount_value then raise exception 'CASH_MISMATCH';end if;
   update public.personal_cash_sessions set status='CLOSED',closed_on=today_date,closed_at=clock_timestamp(),closed_by=actor_id,returned=amount_value,original_funding=funding_total,original_expenses=expense_total where id=p.id;
   update public.personal_cash_control set revision=revision+1 where singleton;
   before_json:=jsonb_build_object('funding',funding_total::text,'expenses',expense_total::text);
   after_json:=jsonb_build_object('returned',amount_value::text,'closed_on',today_date);
  elsif p_action='correct' then
   reason_value:=trim(coalesce(p_data->>'reason',''));
   if length(reason_value) not between 1 and 2000 or jsonb_typeof(p_data->'changes') is distinct from 'array' then raise exception 'VALIDATION_ERROR';end if;
   if jsonb_array_length(p_data->'changes') not between 1 and 50 then raise exception 'VALIDATION_ERROR';end if;
   select jsonb_build_object('funding',funding,'expenses',expenses,'returned',returned) into before_json from public.personal_session_summary where id=p.id;
   insert into public.personal_correction_groups(session_id,revision,actor,request_id,reason,before_totals,after_totals)
    values(p.id,c.revision+1,actor_id,p_request_id,reason_value,before_json,before_json) returning id into group_id_value;
   for change_row in select value from jsonb_array_elements(p_data->'changes') loop
    if jsonb_typeof(change_row) is distinct from 'object' or (change_row-array['transaction_id','amount','description'])<>'{}'::jsonb or coalesce(change_row->>'transaction_id','') !~ '^[0-9a-fA-F-]{36}$' or coalesce(change_row->>'amount','') !~ '^[0-9]{1,13}$' then raise exception 'VALIDATION_ERROR';end if;
    tx_id:=(change_row->>'transaction_id')::uuid;amount_value:=(change_row->>'amount')::numeric;description_value:=trim(coalesce(change_row->>'description',''));
    if tx_id=any(ids) or amount_value not between 1 and 1000000000000 or length(description_value) not between 1 and 500 then raise exception 'VALIDATION_ERROR';end if;
    ids:=array_append(ids,tx_id);
    select * into t from public.personal_effective_transactions where id=tx_id and personal_session_id=p.id and not cancelled;
    if not found then raise exception 'TRANSACTION_NOT_FOUND';end if;
    if t.amount=amount_value and t.description=description_value then raise exception 'NO_CHANGE';end if;
    insert into public.personal_correction_items(group_id,transaction_id,before_amount,after_amount,before_description,after_description)
     values(group_id_value,t.id,t.amount,amount_value::bigint,t.description,description_value);
   end loop;
   select funding::numeric,expenses::numeric into funding_total,expense_total from public.personal_session_summary where id=p.id;
   if funding_total-expense_total<>p.returned then raise exception 'UNRECONCILED_HANDOVER';end if;
   if exists(select 1 from (select sum(case when kind='funding' then amount else -amount end) over(order by transaction_date,case when kind='funding' then 0 else 1 end,created_at,id rows unbounded preceding) running from public.personal_effective_transactions where personal_session_id=p.id and not cancelled) q where q.running<0) then raise exception 'NEGATIVE_BALANCE';end if;
   after_json:=jsonb_build_object('funding',funding_total::text,'expenses',expense_total::text,'returned',p.returned::text,'group_id',group_id_value,'reason',reason_value);
   update public.personal_correction_groups set after_totals=after_json where id=group_id_value;
   update public.personal_cash_control set revision=revision+1 where singleton;
  else
   if p_action in ('edit','cancel') then
    if coalesce(p_data->>'transaction_id','') !~ '^[0-9a-fA-F-]{36}$' then raise exception 'TRANSACTION_REQUIRED';end if;
    tx_id:=(p_data->>'transaction_id')::uuid;
    select * into t from public.personal_effective_transactions where id=tx_id and personal_session_id=p.id and not cancelled;
    if not found then raise exception 'TRANSACTION_NOT_FOUND';end if;
    if t.kind='funding' and actor_role<>'owner' then raise exception 'FORBIDDEN' using errcode='42501';end if;
    tx_kind:=t.kind;
   else tx_kind:='expense';end if;
   if p_action='cancel' then
    if tx_kind='funding' then raise exception 'FUNDING_REQUIRED';end if;
    update public.transactions set cancelled=true where id=tx_id;
   else
    if coalesce(p_data->>'date','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2} then raise exception 'INVALID_DATE';end if;
    tx_date:=(p_data->>'date')::date;
    if tx_date<p.opened_on or tx_date>today_date then raise exception 'DATE_OUTSIDE_SESSION';end if;
    description_value:=trim(coalesce(p_data->>'description',''));note_value:=coalesce(p_data->>'note','');
    if length(description_value) not between 1 and 500 or length(note_value)>2000 then raise exception 'VALIDATION_ERROR';end if;
    category:=null;
    if tx_kind='expense' then
     if coalesce(p_data->>'category_id','') !~ '^[0-9a-fA-F-]{36}$' then raise exception 'CATEGORY_REQUIRED';end if;
     category:=(p_data->>'category_id')::uuid;
     if not exists(select 1 from public.categories x where x.id=category and (x.active or (p_action='edit' and x.id=t.category_id))) then raise exception 'CATEGORY_INVALID';end if;
    end if;
    if tx_kind='funding' and tx_date<>p.opened_on then raise exception 'FUNDING_DATE_IMMUTABLE';end if;
    if p_action='create' then
     insert into public.transactions(kind,transaction_date,category_id,amount,description,note,created_by,personal_session_id)
      values('expense',tx_date,category,amount_value::bigint,description_value,note_value,actor_id,p.id) returning id into tx_id;
    else
     update public.transactions set transaction_date=tx_date,category_id=category,amount=amount_value::bigint,description=description_value,note=note_value where id=tx_id;
    end if;
   end if;
   if exists(select 1 from (select sum(case when kind='funding' then amount else -amount end) over(order by transaction_date,case when kind='funding' then 0 else 1 end,created_at,id rows unbounded preceding) running from public.personal_effective_transactions where personal_session_id=p.id and not cancelled) q where q.running<0) then raise exception 'NEGATIVE_BALANCE';end if;
  end if;
 end if;
 select revision into strict next_revision from public.personal_cash_control where singleton;
 result_json:=jsonb_build_object('operation',p_action,'session_id',session_id,'transaction_id',tx_id,'revision',next_revision::text);
 if p_action in ('activate','open','close','correct') then
  insert into public.personal_cash_audit(session_id,actor,operation,request_id,before_data,after_data)
   values(session_id,actor_id,p_action,p_request_id,before_json,after_json);
 end if;
 insert into personal_private.request_journal(actor,request_id,payload,result) values(actor_id,p_request_id,payload_json,result_json);
 return result_json;
end $$;
create function public.personal_cash_mutate(p_action text,p_expected_revision bigint,p_request_id uuid,p_data jsonb)
returns jsonb language sql security invoker set search_path='' as $$
 select personal_private.mutate(p_action,p_expected_revision,p_request_id,p_data)
$$;
revoke all on function personal_private.mutate(text,bigint,uuid,jsonb),public.personal_cash_mutate(text,bigint,uuid,jsonb) from public,anon,authenticated;
grant execute on function personal_private.mutate(text,bigint,uuid,jsonb),public.personal_cash_mutate(text,bigint,uuid,jsonb) to authenticated;
 then raise exception 'INVALID_DATE';end if;
    tx_date:=(p_data->>'date')::date;
    if tx_date<p.opened_on or tx_date>today_date then raise exception 'DATE_OUTSIDE_SESSION';end if;
    description_value:=trim(coalesce(p_data->>'description',''));note_value:=coalesce(p_data->>'note','');
    if length(description_value) not between 1 and 500 or length(note_value)>2000 then raise exception 'VALIDATION_ERROR';end if;
    category:=null;
    if tx_kind='expense' then
     if coalesce(p_data->>'category_id','') !~ '^[0-9a-fA-F-]{36}$' then raise exception 'CATEGORY_REQUIRED';end if;
     category:=(p_data->>'category_id')::uuid;
     if not exists(select 1 from public.categories x where x.id=category and (x.active or (p_action='edit' and x.id=t.category_id))) then raise exception 'CATEGORY_INVALID';end if;
    end if;
    if tx_kind='funding' and tx_date<>p.opened_on then raise exception 'FUNDING_DATE_IMMUTABLE';end if;
    if p_action='create' then
     insert into public.transactions(kind,transaction_date,category_id,amount,description,note,created_by,personal_session_id)
      values('expense',tx_date,category,amount_value::bigint,description_value,note_value,actor_id,p.id) returning id into tx_id;
    else
     update public.transactions set transaction_date=tx_date,category_id=category,amount=amount_value::bigint,description=description_value,note=note_value where id=tx_id;
    end if;
   end if;
   if exists(select 1 from (select sum(case when kind='funding' then amount else -amount end) over(order by transaction_date,case when kind='funding' then 0 else 1 end,created_at,id rows unbounded preceding) running from public.personal_effective_transactions where personal_session_id=p.id and not cancelled) q where q.running<0) then raise exception 'NEGATIVE_BALANCE';end if;
  end if;
 end if;
 select revision into strict next_revision from public.personal_cash_control where singleton;
 result_json:=jsonb_build_object('operation',p_action,'session_id',session_id,'transaction_id',tx_id,'revision',next_revision::text);
 if p_action in ('activate','open','close','correct') then
  insert into public.personal_cash_audit(session_id,actor,operation,request_id,before_data,after_data)
   values(session_id,actor_id,p_action,p_request_id,before_json,after_json);
 end if;
 insert into personal_private.request_journal(actor,request_id,payload,result) values(actor_id,p_request_id,payload_json,result_json);
 return result_json;
end $$;
create function public.personal_cash_mutate(p_action text,p_expected_revision bigint,p_request_id uuid,p_data jsonb)
returns jsonb language sql security invoker set search_path='' as $$
 select personal_private.mutate(p_action,p_expected_revision,p_request_id,p_data)
$$;
revoke all on function personal_private.mutate(text,bigint,uuid,jsonb),public.personal_cash_mutate(text,bigint,uuid,jsonb) from public,anon,authenticated;
grant execute on function personal_private.mutate(text,bigint,uuid,jsonb),public.personal_cash_mutate(text,bigint,uuid,jsonb) to authenticated;
