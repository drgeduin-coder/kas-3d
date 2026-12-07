begin;
-- Metadata-only fixture in isolated restore DB; never run against an active Storage service.
select set_config('p06.test_actor','223b2a9c-2853-40e0-8d0f-758faba21706',true);
select set_config('p06.test_attachment','a0000000-0000-4000-8000-000000000001',true);
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('p06.test_actor'),true);
do $$ declare p record;r jsonb;txid uuid;begin
 select id,version into p from public.bdc_cash_periods where status='OPEN';
 r:=public.bdc_mutate('create',gen_random_uuid(),p.id,p.version,p_kind=>'expense',p_date=>(now() at time zone 'Asia/Jakarta')::date,p_amount=>1000,p_description=>'Synthetic attestation fixture');
 txid:=(r->>'transaction_id')::uuid;
 perform set_config('p06.test_tx',txid::text,true);
 perform public.bdc_receipt_action('reserve',gen_random_uuid(),txid,current_setting('p06.test_attachment')::uuid,'image/png',100);
 begin perform public.bdc_record_receipt_validation(current_setting('p06.test_attachment')::uuid,auth.uid(),'image/png',100,repeat('a',64));raise exception 'Client attestation accepted';exception when insufficient_privilege then null;end;
 raise notice 'PASS authenticated user cannot create trusted validation';
end $$;
reset role;
-- This DB is a separate offline logical restore, not the staging API's database.
insert into storage.objects(bucket_id,name,owner_id,version,metadata)
 select 'bdc-receipts',object_path,created_by::text,'a0000000-0000-4000-8000-000000000002',jsonb_build_object('size',file_size,'mimetype',mime_type) from public.bdc_cash_attachments where id=current_setting('p06.test_attachment')::uuid;
set local role authenticated;
do $$ begin
 begin perform public.bdc_receipt_action('finalize',gen_random_uuid(),current_setting('p06.test_tx')::uuid,current_setting('p06.test_attachment')::uuid);raise exception 'Finalized without server validation';exception when others then if sqlerrm<>'SERVER_VALIDATION_REQUIRED' then raise;end if;end;
 if not exists(select 1 from public.bdc_cash_attachments where id=current_setting('p06.test_attachment')::uuid and status='PENDING') then raise exception 'Pending state lost';end if;
 raise notice 'PASS no finalization without trusted validation';
end $$;
reset role;
set local role service_role;
do $$ begin
 begin perform public.bdc_record_receipt_validation(current_setting('p06.test_attachment')::uuid,'20000000-0000-4000-8000-000000000001','image/png',100,repeat('a',64));raise exception 'Wrong actor accepted';exception when others then if sqlerrm<>'RECEIPT_NOT_PENDING' then raise;end if;end;
 begin perform public.bdc_record_receipt_validation(current_setting('p06.test_attachment')::uuid,current_setting('p06.test_actor')::uuid,'image/png',101,repeat('a',64));raise exception 'Wrong metadata accepted';exception when others then if sqlerrm<>'UPLOAD_METADATA_MISMATCH' then raise;end if;end;
 if not public.bdc_record_receipt_validation(current_setting('p06.test_attachment')::uuid,current_setting('p06.test_actor')::uuid,'image/png',100,repeat('a',64)) then raise exception 'Trusted validation failed';end if;
 raise notice 'PASS trusted service validation checks actor and metadata';
end $$;
reset role;
update storage.objects set version='a0000000-0000-4000-8000-000000000003' where name=(select object_path from public.bdc_cash_attachments where id=current_setting('p06.test_attachment')::uuid) and bucket_id='bdc-receipts';
set local role authenticated;
do $$ begin
 begin perform public.bdc_receipt_action('finalize',gen_random_uuid(),current_setting('p06.test_tx')::uuid,current_setting('p06.test_attachment')::uuid);raise exception 'Stale object validation accepted';exception when others then if sqlerrm<>'SERVER_VALIDATION_REQUIRED' then raise;end if;end;
 raise notice 'PASS changed object version invalidates validation';
end $$;
reset role;
set local role service_role;
select public.bdc_record_receipt_validation(current_setting('p06.test_attachment')::uuid,current_setting('p06.test_actor')::uuid,'image/png',100,repeat('b',64));
reset role;
set local role authenticated;
select public.bdc_receipt_action('finalize',gen_random_uuid(),current_setting('p06.test_tx')::uuid,current_setting('p06.test_attachment')::uuid);
do $$ begin if not exists(select 1 from public.bdc_cash_attachments where id=current_setting('p06.test_attachment')::uuid and status='READY') then raise exception 'Validated receipt not finalized';end if;raise notice 'PASS verified current object version permits finalize';end $$;
reset role;
rollback;
select count(*) from public.bdc_cash_attachments;
select count(*) from bdc_private.receipt_validations;
