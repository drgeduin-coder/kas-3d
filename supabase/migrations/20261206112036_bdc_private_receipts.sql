-- Private receipt files: reserve, upload via Storage API, then finalize.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
 values('bdc-receipts','bdc-receipts',false,5242880,array['image/jpeg','image/png','image/webp']);
create table public.bdc_cash_attachments (
 id uuid primary key,
 transaction_id uuid not null references public.bdc_cash_transactions(id),
 object_path text not null unique,
 mime_type text not null check(mime_type in ('image/jpeg','image/png','image/webp')),
 file_size bigint not null check(file_size between 1 and 5242880),
 status text not null default 'PENDING' check(status in ('PENDING','READY','ABANDONED')),
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default clock_timestamp(),
 finished_by uuid references auth.users(id),
 finished_at timestamptz,
 check((status='PENDING' and finished_by is null and finished_at is null) or (status<>'PENDING' and finished_by is not null and finished_at is not null))
);
create unique index bdc_one_pending_receipt on public.bdc_cash_attachments(transaction_id) where status='PENDING';
create index bdc_receipt_tx_idx on public.bdc_cash_attachments(transaction_id);
alter table public.bdc_cash_attachments enable row level security;
revoke all on public.bdc_cash_attachments from public,anon,authenticated;
grant select on public.bdc_cash_attachments to authenticated;
create policy bdc_attachment_read on public.bdc_cash_attachments for select to authenticated
 using(exists(select 1 from public.module_memberships m where m.module_id='bdc' and m.user_id=(select auth.uid())));
-- Storage SELECT permits finalized objects and pending uploads by their reserver only.
create policy bdc_receipt_object_read on storage.objects for select to authenticated using (
 bucket_id='bdc-receipts' and exists(select 1 from public.bdc_cash_attachments a where a.object_path=storage.objects.name and (a.status='READY' or (a.status='PENDING' and a.created_by=(select auth.uid()))))
);
create function bdc_private.receipt_upload_allowed(p_name text) returns boolean
 language plpgsql volatile security definer set search_path='' as $$
begin
 if auth.uid() is null then return false;end if;
 perform 1 from public.cash_modules where id='bdc' for update;
 return exists(select 1 from public.bdc_cash_attachments a
 join public.bdc_cash_transactions t on t.id=a.transaction_id
 join public.bdc_cash_periods p on p.id=t.period_id
 join public.module_memberships mm on mm.user_id=auth.uid() and mm.module_id='bdc'
 join public.members m on m.user_id=mm.user_id and m.active
 where a.object_path=p_name and a.status='PENDING' and a.created_by=auth.uid() and t.kind='expense' and not t.cancelled and p.status='OPEN');
end $$;
revoke all on function bdc_private.receipt_upload_allowed(text) from public,anon,authenticated;
grant execute on function bdc_private.receipt_upload_allowed(text) to authenticated;
create policy bdc_receipt_object_insert on storage.objects for insert to authenticated with check(
 bucket_id='bdc-receipts' and bdc_private.receipt_upload_allowed(name)
);
-- No client update/delete policy: even a replacement uses a distinct immutable object.
alter table public.bdc_cash_audit drop constraint bdc_cash_audit_operation_check;
alter table public.bdc_cash_audit add constraint bdc_cash_audit_operation_check check(operation in ('create','edit','cancel','handover','correction','receipt_reserve','receipt_finalize','receipt_abandon'));
create function bdc_private.receipt_action(p_action text,p_request_id uuid,p_transaction_id uuid,p_attachment_id uuid,p_mime text,p_size bigint)
 returns jsonb language plpgsql security definer set search_path='' as $$
declare actor_id uuid:=auth.uid(); actor_role text; t public.bdc_cash_transactions%rowtype;p public.bdc_cash_periods%rowtype;a public.bdc_cash_attachments%rowtype; ext text; payload_json jsonb; journal_payload jsonb;result_json jsonb;before_json jsonb;meta jsonb;obj_owner text;
begin
 if actor_id is null then raise exception 'FORBIDDEN' using errcode='42501';end if;
 perform 1 from public.cash_modules where id='bdc' for update;
 select mm.role into actor_role from public.module_memberships mm join public.members m on m.user_id=mm.user_id and m.active where mm.module_id='bdc' and mm.user_id=actor_id;
 if actor_role is null then raise exception 'FORBIDDEN' using errcode='42501';end if;
 if p_action is null or p_action not in ('reserve','finalize','abandon') or p_request_id is null or p_transaction_id is null or p_attachment_id is null then raise exception 'VALIDATION_ERROR';end if;
 payload_json:=jsonb_build_object('operation','receipt_'||p_action,'transaction_id',p_transaction_id,'attachment_id',p_attachment_id,'mime',p_mime,'size',p_size);
 select j.payload,j.result into journal_payload,result_json from bdc_private.request_journal j where j.actor=actor_id and j.request_id=p_request_id;
 if found then if journal_payload is distinct from payload_json then raise exception 'REQUEST_CONFLICT';end if;return result_json;end if;
 select * into t from public.bdc_cash_transactions where id=p_transaction_id and kind='expense';
 if not found then raise exception 'EXPENSE_NOT_FOUND';end if;
 select * into p from public.bdc_cash_periods where id=t.period_id and status='OPEN' for update;
 if not found then raise exception 'PERIOD_CLOSED';end if;
 if t.cancelled and p_action<>'abandon' then raise exception 'TRANSACTION_NOT_OPEN';end if;
 if p_action='reserve' then
  ext:=case p_mime when 'image/jpeg' then 'jpg' when 'image/png' then 'png' when 'image/webp' then 'webp' end;
  if ext is null or p_size is null or p_size not between 1 and 5242880 then raise exception 'VALIDATION_ERROR';end if;
  if exists(select 1 from public.bdc_cash_attachments where transaction_id=t.id and status='PENDING') then raise exception 'PENDING_RECEIPT';end if;
  insert into public.bdc_cash_attachments(id,transaction_id,object_path,mime_type,file_size,created_by) values(p_attachment_id,t.id,t.id::text||'/'||p_attachment_id::text||'.'||ext,p_mime,p_size,actor_id) returning * into a;
 else
  select * into a from public.bdc_cash_attachments where id=p_attachment_id and transaction_id=t.id and status='PENDING' for update;
  if not found then raise exception 'RECEIPT_NOT_PENDING';end if;
  if actor_id<>a.created_by and (p_action<>'abandon' or actor_role<>'owner') then raise exception 'FORBIDDEN' using errcode='42501';end if;
  before_json:=to_jsonb(a);
  if p_action='finalize' then
   select o.metadata,coalesce(o.owner_id,o.owner::text) into meta,obj_owner from storage.objects o where o.bucket_id='bdc-receipts' and o.name=a.object_path;
   if not found then raise exception 'UPLOAD_NOT_FOUND';end if;
   if obj_owner is distinct from a.created_by::text or meta->>'mimetype' is distinct from a.mime_type or (meta->>'size') is null or (meta->>'size') !~ '^[0-9]+$' or (meta->>'size')::numeric<>a.file_size then raise exception 'UPLOAD_METADATA_MISMATCH';end if;
  end if;
  update public.bdc_cash_attachments set status=case when p_action='finalize' then 'READY' else 'ABANDONED' end,finished_by=actor_id,finished_at=clock_timestamp() where id=a.id returning * into a;
 end if;
 update public.bdc_cash_periods set version=version+1 where id=p.id returning * into p;
 result_json:=jsonb_build_object('attachment_id',a.id,'object_path',a.object_path,'status',a.status,'period_id',p.id,'version',p.version);
 insert into public.bdc_cash_audit(period_id,transaction_id,actor,operation,request_id,before_data,after_data) values(p.id,t.id,actor_id,'receipt_'||p_action,p_request_id,before_json,to_jsonb(a));
 insert into bdc_private.request_journal(actor,request_id,payload,result) values(actor_id,p_request_id,payload_json,result_json);
 return result_json;
end $$;
create function public.bdc_receipt_action(p_action text,p_request_id uuid,p_transaction_id uuid,p_attachment_id uuid,p_mime text default null,p_size bigint default null)
 returns jsonb language sql security invoker set search_path='' as $$select bdc_private.receipt_action(p_action,p_request_id,p_transaction_id,p_attachment_id,p_mime,p_size)$$;
revoke all on function bdc_private.receipt_action(text,uuid,uuid,uuid,text,bigint),public.bdc_receipt_action(text,uuid,uuid,uuid,text,bigint) from public,anon,authenticated;
grant execute on function bdc_private.receipt_action(text,uuid,uuid,uuid,text,bigint),public.bdc_receipt_action(text,uuid,uuid,uuid,text,bigint) to authenticated;
-- Ledger RPC already holds the shared module lock before updating these rows.
create function bdc_private.block_pending_receipts() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if TG_TABLE_NAME='bdc_cash_periods' then
  if new.status='CLOSED' and old.status='OPEN' and exists(select 1 from public.bdc_cash_attachments a join public.bdc_cash_transactions t on t.id=a.transaction_id where t.period_id=old.id and a.status='PENDING') then raise exception 'PENDING_RECEIPT';end if;
 else
  if new.cancelled and not old.cancelled and exists(select 1 from public.bdc_cash_attachments a where a.transaction_id=old.id and a.status='PENDING') then raise exception 'PENDING_RECEIPT';end if;
 end if;
 return new;
end $$;
revoke all on function bdc_private.block_pending_receipts() from public,anon,authenticated;
create trigger bdc_block_close_pending_receipts before update on public.bdc_cash_periods for each row execute function bdc_private.block_pending_receipts();
create trigger bdc_block_cancel_pending_receipts before update on public.bdc_cash_transactions for each row execute function bdc_private.block_pending_receipts();
