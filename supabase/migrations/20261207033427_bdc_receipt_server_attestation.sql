-- Staging/release gate: activate only after the corresponding Edge validator and UI are tested.
-- Only the trusted validator (service_role) can record server-observed content evidence.
create table bdc_private.receipt_validations (
 attachment_id uuid primary key references public.bdc_cash_attachments(id),
 object_id uuid not null,
 object_version text not null,
 actor uuid not null references auth.users(id),
 mime_type text not null check(mime_type in ('image/jpeg','image/png','image/webp')),
 file_size bigint not null check(file_size between 1 and 5242880),
 sha256 text not null check(sha256 ~ '^[a-f0-9]{64}$'),
 validated_at timestamptz not null default clock_timestamp()
);
alter table bdc_private.receipt_validations enable row level security;
revoke all on bdc_private.receipt_validations from public,anon,authenticated,service_role;
grant usage on schema bdc_private to service_role;
create function bdc_private.record_receipt_validation(p_attachment_id uuid,p_actor uuid,p_mime text,p_size bigint,p_sha256 text)
 returns boolean language plpgsql security definer set search_path='' as $$
declare a public.bdc_cash_attachments%rowtype; o storage.objects%rowtype;
begin
 if p_actor is null or p_attachment_id is null or p_mime is null or p_size is null or p_sha256 is null or p_sha256 !~ '^[a-f0-9]{64}$' then raise exception 'VALIDATION_ERROR';end if;
 perform 1 from public.cash_modules where id='bdc' for update;
 if not exists(select 1 from public.module_memberships mm join public.members m on m.user_id=mm.user_id and m.active where mm.module_id='bdc' and mm.user_id=p_actor) then raise exception 'FORBIDDEN' using errcode='42501';end if;
 select aa.* into a from public.bdc_cash_attachments aa join public.bdc_cash_transactions t on t.id=aa.transaction_id join public.bdc_cash_periods p on p.id=t.period_id where aa.id=p_attachment_id and aa.created_by=p_actor and aa.status='PENDING' and not t.cancelled and p.status='OPEN';
 if not found then raise exception 'RECEIPT_NOT_PENDING';end if;
 if a.mime_type<>p_mime or a.file_size<>p_size then raise exception 'UPLOAD_METADATA_MISMATCH';end if;
 select * into o from storage.objects where bucket_id='bdc-receipts' and name=a.object_path;
 if not found then raise exception 'UPLOAD_NOT_FOUND';end if;
 if o.version is null or coalesce(o.owner_id,o.owner::text) is distinct from p_actor::text or o.metadata->>'mimetype' is distinct from a.mime_type or (o.metadata->>'size') is distinct from a.file_size::text then raise exception 'UPLOAD_METADATA_MISMATCH';end if;
 insert into bdc_private.receipt_validations(attachment_id,object_id,object_version,actor,mime_type,file_size,sha256)
 values(a.id,o.id,o.version,p_actor,p_mime,p_size,p_sha256)
 on conflict(attachment_id) do update set object_id=excluded.object_id,object_version=excluded.object_version,actor=excluded.actor,mime_type=excluded.mime_type,file_size=excluded.file_size,sha256=excluded.sha256,validated_at=clock_timestamp();
 return true;
end $$;
create function public.bdc_record_receipt_validation(p_attachment_id uuid,p_actor uuid,p_mime text,p_size bigint,p_sha256 text)
 returns boolean language sql security invoker set search_path='' as $$select bdc_private.record_receipt_validation(p_attachment_id,p_actor,p_mime,p_size,p_sha256)$$;
revoke all on function bdc_private.record_receipt_validation(uuid,uuid,text,bigint,text),public.bdc_record_receipt_validation(uuid,uuid,text,bigint,text) from public,anon,authenticated,service_role;
grant execute on function bdc_private.record_receipt_validation(uuid,uuid,text,bigint,text),public.bdc_record_receipt_validation(uuid,uuid,text,bigint,text) to service_role;
create function bdc_private.require_receipt_validation() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.status='READY' and old.status='PENDING' then
  if not exists(select 1 from bdc_private.receipt_validations v join storage.objects o on o.id=v.object_id and o.version=v.object_version where v.attachment_id=new.id and v.actor=new.created_by and v.mime_type=new.mime_type and v.file_size=new.file_size and o.bucket_id='bdc-receipts' and o.name=new.object_path and coalesce(o.owner_id,o.owner::text)=new.created_by::text and o.metadata->>'mimetype'=new.mime_type and o.metadata->>'size'=new.file_size::text) then raise exception 'SERVER_VALIDATION_REQUIRED';end if;
 end if;
 return new;
end $$;
revoke all on function bdc_private.require_receipt_validation() from public,anon,authenticated,service_role;
create trigger bdc_require_receipt_validation before update of status on public.bdc_cash_attachments for each row execute function bdc_private.require_receipt_validation();
