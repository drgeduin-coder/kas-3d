-- Local-only BDC core ledger. Production publication remains gated.
create schema bdc_private;
revoke all on schema bdc_private from public,anon,authenticated;
grant usage on schema bdc_private to authenticated;

create table public.bdc_cash_periods (
 id uuid primary key default gen_random_uuid(),
 period_no bigint generated always as identity unique,
 opened_on date not null default (now() at time zone 'Asia/Jakarta')::date,
 opened_at timestamptz not null default clock_timestamp(),
 status text not null default 'OPEN' check(status in ('OPEN','CLOSED')),
 version bigint not null default 1 check(version>0),
 closed_on date,
 closed_at timestamptz,
 closed_by uuid references auth.users(id),
 closed_receipts numeric,
 closed_expenses numeric,
 closed_handover numeric,
 check((status='OPEN' and closed_on is null and closed_at is null and closed_by is null and closed_receipts is null and closed_expenses is null and closed_handover is null)
 or (status='CLOSED' and closed_on is not null and closed_on>=opened_on and closed_at is not null and closed_by is not null and closed_receipts is not null and closed_expenses is not null and closed_handover is not null and closed_receipts>=0 and closed_expenses>=0 and closed_handover>=0 and closed_receipts-closed_expenses=closed_handover))
);
create unique index bdc_single_open_period on public.bdc_cash_periods(status) where status='OPEN';
create table public.bdc_cash_transactions (
 id uuid primary key default gen_random_uuid(),
 transaction_no bigint generated always as identity unique,
 period_id uuid not null references public.bdc_cash_periods(id),
 kind text not null check(kind in ('receipt','expense')),
 transaction_date date not null,
 amount bigint not null check(amount between 1 and 1000000000000),
 description text not null default '' check(length(description)<=500 and (kind='receipt' or length(trim(description))>0)),
 cashier text not null default '' check(length(cashier)<=100),
 note text not null default '' check(length(note)<=2000),
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default clock_timestamp(),
 updated_by uuid not null references auth.users(id),
 updated_at timestamptz not null default clock_timestamp(),
 version bigint not null default 1 check(version>0),
 cancelled boolean not null default false,
 cancelled_by uuid references auth.users(id),
 cancelled_at timestamptz,
 check((cancelled and cancelled_by is not null and cancelled_at is not null) or (not cancelled and cancelled_by is null and cancelled_at is null))
);
create index bdc_tx_period_date on public.bdc_cash_transactions(period_id,transaction_date,transaction_no);
create table public.bdc_cash_handovers (
 id uuid primary key default gen_random_uuid(),
 period_id uuid not null unique references public.bdc_cash_periods(id),
 handover_date date not null,
 amount numeric not null check(amount>=0 and amount=trunc(amount) and amount<'Infinity'::numeric),
 expected_amount numeric not null check(expected_amount=amount),
 confirmed_by uuid not null references auth.users(id),
 confirmed_at timestamptz not null default clock_timestamp(),
 note text not null default '' check(length(note)<=2000)
);
create table public.bdc_cash_audit (
 id bigint generated always as identity primary key,
 period_id uuid not null references public.bdc_cash_periods(id),
 transaction_id uuid references public.bdc_cash_transactions(id),
 actor uuid not null references auth.users(id),
 operation text not null check(operation in ('create','edit','cancel','handover')),
 request_id uuid not null,
 before_data jsonb,
 after_data jsonb not null,
 occurred_at timestamptz not null default clock_timestamp(),
 unique(actor,request_id)
);
create table bdc_private.request_journal (
 actor uuid not null references auth.users(id),
 request_id uuid not null,
 payload jsonb not null,
 result jsonb not null,
 primary key(actor,request_id)
);
alter table bdc_private.request_journal enable row level security;
revoke all on bdc_private.request_journal from public,anon,authenticated;
alter table public.bdc_cash_periods enable row level security;
alter table public.bdc_cash_transactions enable row level security;
alter table public.bdc_cash_handovers enable row level security;
alter table public.bdc_cash_audit enable row level security;
revoke all on public.bdc_cash_periods,public.bdc_cash_transactions,public.bdc_cash_handovers,public.bdc_cash_audit from public,anon,authenticated;
grant select on public.bdc_cash_periods,public.bdc_cash_transactions,public.bdc_cash_handovers,public.bdc_cash_audit to authenticated;
create policy bdc_period_read on public.bdc_cash_periods for select to authenticated using(exists(select 1 from public.module_memberships m where m.module_id='bdc' and m.user_id=(select auth.uid())));
create policy bdc_tx_read on public.bdc_cash_transactions for select to authenticated using(exists(select 1 from public.module_memberships m where m.module_id='bdc' and m.user_id=(select auth.uid())));
create policy bdc_handover_read on public.bdc_cash_handovers for select to authenticated using(exists(select 1 from public.module_memberships m where m.module_id='bdc' and m.user_id=(select auth.uid())));
create policy bdc_audit_read on public.bdc_cash_audit for select to authenticated using(exists(select 1 from public.module_memberships m where m.module_id='bdc' and m.user_id=(select auth.uid()) and m.role='owner'));
insert into public.bdc_cash_periods default values;

create view public.bdc_period_summary with (security_invoker=true) as
select p.id,p.period_no,p.status,p.version,p.opened_on,p.opened_at,p.closed_on,p.closed_at,p.closed_by,
 coalesce(t.receipts,0)::text as receipts,coalesce(t.expenses,0)::text as expenses,
 coalesce(h.amount,0)::text as handovers,(coalesce(t.receipts,0)-coalesce(t.expenses,0)-coalesce(h.amount,0))::text as balance,
 coalesce(t.entry_count,0) as entry_count
from public.bdc_cash_periods p
left join lateral (select sum(x.amount) filter(where x.kind='receipt') receipts,sum(x.amount) filter(where x.kind='expense') expenses,count(*) entry_count from public.bdc_cash_transactions x where x.period_id=p.id and not x.cancelled) t on true
left join public.bdc_cash_handovers h on h.period_id=p.id;
revoke all on public.bdc_period_summary from public,anon,authenticated;
grant select on public.bdc_period_summary to authenticated;

create function bdc_private.mutate(
 p_operation text,p_request_id uuid,p_period_id uuid,p_expected_version bigint,
 p_transaction_id uuid,p_kind text,p_date date,p_amount numeric,
 p_description text,p_cashier text,p_note text,p_confirm boolean
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 actor_id uuid:=auth.uid(); actor_role text; day_now date:=(clock_timestamp() at time zone 'Asia/Jakarta')::date;
 p public.bdc_cash_periods%rowtype; t public.bdc_cash_transactions%rowtype;
 h public.bdc_cash_handovers%rowtype; next_p public.bdc_cash_periods%rowtype;
 payload_json jsonb; journal_payload jsonb; result_json jsonb; before_json jsonb; after_json jsonb; tx_id uuid;
 r_total numeric; e_total numeric; entry_count bigint; latest_date date;
begin
 if actor_id is null then raise exception 'FORBIDDEN' using errcode='42501'; end if;
 if p_operation is null or p_operation not in ('create','edit','cancel','handover') or p_request_id is null or p_period_id is null or p_expected_version is null or p_expected_version<1 then raise exception 'VALIDATION_ERROR'; end if;
 -- Every ledger mutation uses the same stable row lock; future permission RPC must use it too.
 perform 1 from public.cash_modules where id='bdc' for update;
 select mm.role into actor_role from public.module_memberships mm join public.members m on m.user_id=mm.user_id
 where mm.module_id='bdc' and mm.user_id=actor_id and m.active;
 if actor_role is null or (p_operation='handover' and actor_role<>'owner') then raise exception 'FORBIDDEN' using errcode='42501'; end if;
 payload_json:=jsonb_build_object('operation',p_operation,'period_id',p_period_id,'expected_version',p_expected_version,'transaction_id',p_transaction_id,'kind',p_kind,'date',p_date,'amount',p_amount,'description',p_description,'cashier',p_cashier,'note',p_note,'confirm',p_confirm);
 select j.payload,j.result into journal_payload,result_json from bdc_private.request_journal j where j.actor=actor_id and j.request_id=p_request_id;
 if found then
  if journal_payload is distinct from payload_json then raise exception 'REQUEST_CONFLICT'; end if;
  return result_json;
 end if;
 select * into p from public.bdc_cash_periods where id=p_period_id and status='OPEN' for update;
 if not found then raise exception 'PERIOD_CLOSED'; end if;
 if p.version<>p_expected_version then raise exception 'STALE_VERSION'; end if;
 if p_operation in ('create','edit','handover') and (p_date is null or p_date<p.opened_on or p_date>day_now) then raise exception 'INVALID_DATE'; end if;
 if p_operation in ('create','edit') then
  if p_kind is null or p_kind not in ('receipt','expense') or p_amount is null or not (p_amount between 1 and 1000000000000 and p_amount=trunc(p_amount)) or length(coalesce(p_description,''))>500 or (p_kind='expense' and length(trim(coalesce(p_description,'')))=0) or length(coalesce(p_cashier,''))>100 or length(coalesce(p_note,''))>2000 then raise exception 'VALIDATION_ERROR'; end if;
 end if;
 if p_operation='handover' then
  select coalesce(sum(amount) filter(where kind='receipt'),0),coalesce(sum(amount) filter(where kind='expense'),0),count(*),max(transaction_date) into r_total,e_total,entry_count,latest_date from public.bdc_cash_transactions where period_id=p.id and not cancelled;
  if entry_count=0 then raise exception 'EMPTY_PERIOD'; end if;
  if p_date<latest_date then raise exception 'INVALID_DATE'; end if;
  if p_confirm is distinct from true or p_amount is null or p_amount<0 or p_amount<>trunc(p_amount) or p_amount>= 'Infinity'::numeric or length(coalesce(p_note,''))>2000 then raise exception 'VALIDATION_ERROR'; end if;
  if p_amount<>r_total-e_total then raise exception 'HANDOVER_MISMATCH'; end if;
  before_json:=to_jsonb(p);
  insert into public.bdc_cash_handovers(period_id,handover_date,amount,expected_amount,confirmed_by,note) values(p.id,p_date,p_amount,r_total-e_total,actor_id,coalesce(p_note,'')) returning * into h;
  update public.bdc_cash_periods set status='CLOSED',version=version+1,closed_on=p_date,closed_at=clock_timestamp(),closed_by=actor_id,closed_receipts=r_total,closed_expenses=e_total,closed_handover=p_amount where id=p.id returning * into p;
  insert into public.bdc_cash_periods(opened_on) values(day_now) returning * into next_p;
  after_json:=jsonb_build_object('period',to_jsonb(p),'handover',to_jsonb(h),'next_period',to_jsonb(next_p));
  result_json:=jsonb_build_object('period_id',p.id,'handover_id',h.id,'amount',h.amount::text,'next_period_id',next_p.id,'version',p.version,'next_version',next_p.version);
 else
  if p_operation='create' then
   if p_transaction_id is not null then raise exception 'VALIDATION_ERROR'; end if;
   insert into public.bdc_cash_transactions(period_id,kind,transaction_date,amount,description,cashier,note,created_by,updated_by) values(p.id,p_kind,p_date,p_amount::bigint,trim(coalesce(p_description,'')),trim(coalesce(p_cashier,'')),coalesce(p_note,''),actor_id,actor_id) returning * into t;
  else
   select * into t from public.bdc_cash_transactions where id=p_transaction_id and period_id=p.id and not cancelled for update;
   if not found then raise exception 'TRANSACTION_NOT_OPEN'; end if;
   before_json:=to_jsonb(t);
   if p_operation='edit' then
    if p_kind is distinct from t.kind then raise exception 'VALIDATION_ERROR'; end if;
    update public.bdc_cash_transactions set transaction_date=p_date,amount=p_amount::bigint,description=trim(coalesce(p_description,'')),cashier=trim(coalesce(p_cashier,'')),note=coalesce(p_note,''),updated_by=actor_id,updated_at=clock_timestamp(),version=version+1 where id=t.id returning * into t;
   else
    update public.bdc_cash_transactions set cancelled=true,cancelled_by=actor_id,cancelled_at=clock_timestamp(),updated_by=actor_id,updated_at=clock_timestamp(),version=version+1 where id=t.id returning * into t;
   end if;
  end if;
  if exists(select 1 from (select sum(case when kind='receipt' then amount else -amount end) over(order by transaction_date,transaction_no rows unbounded preceding) as running_balance from public.bdc_cash_transactions where period_id=p.id and not cancelled) q where q.running_balance<0) then raise exception 'NEGATIVE_BALANCE'; end if;
  update public.bdc_cash_periods set version=version+1 where id=p.id returning * into p;
  tx_id:=t.id;after_json:=to_jsonb(t);
  result_json:=jsonb_build_object('period_id',p.id,'transaction_id',t.id,'version',p.version,'transaction_version',t.version);
 end if;
 insert into public.bdc_cash_audit(period_id,transaction_id,actor,operation,request_id,before_data,after_data) values(p.id,tx_id,actor_id,p_operation,p_request_id,before_json,after_json);
 insert into bdc_private.request_journal(actor,request_id,payload,result) values(actor_id,p_request_id,payload_json,result_json);
 return result_json;
end $$;
revoke all on function bdc_private.mutate(text,uuid,uuid,bigint,uuid,text,date,numeric,text,text,text,boolean) from public,anon,authenticated;
grant execute on function bdc_private.mutate(text,uuid,uuid,bigint,uuid,text,date,numeric,text,text,text,boolean) to authenticated;
create function public.bdc_mutate(
 p_operation text,p_request_id uuid,p_period_id uuid,p_expected_version bigint,
 p_transaction_id uuid default null,p_kind text default null,p_date date default null,p_amount numeric default null,
 p_description text default '',p_cashier text default '',p_note text default '',p_confirm boolean default false
) returns jsonb language sql security invoker set search_path='' as $$
 select bdc_private.mutate(p_operation,p_request_id,p_period_id,p_expected_version,p_transaction_id,p_kind,p_date,p_amount,p_description,p_cashier,p_note,p_confirm)
$$;
revoke all on function public.bdc_mutate(text,uuid,uuid,bigint,uuid,text,date,numeric,text,text,text,boolean) from public,anon,authenticated;
grant execute on function public.bdc_mutate(text,uuid,uuid,bigint,uuid,text,date,numeric,text,text,text,boolean) to authenticated;
