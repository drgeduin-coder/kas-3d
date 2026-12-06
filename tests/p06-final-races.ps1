$ErrorActionPreference='Stop'
$db='supabase_db_kas3d-staging';$target='kas3d_p06_final_races'
$i=(docker inspect $db|ConvertFrom-Json)[0];if($i.Config.Labels.'com.supabase.cli.project' -ne 'kas3d-staging' -or !$i.State.Running){throw 'Staging mismatch'}
function SQL($q){$out=docker exec $db psql -U postgres -d $target -X -v ON_ERROR_STOP=1 -Atc $q;if($LASTEXITCODE -ne 0){throw 'Fixture SQL failed'};return $out}
function Assert($ok,$label){if(!$ok){throw ('FAIL '+$label)};'PASS '+$label}
$owner='20000000-0000-4000-8000-000000000001';$admin='90000000-0000-4000-8000-000000000001'
$day=SQL "select (now() at time zone 'Asia/Jakarta')::date;"
function Prefix($u){return "begin; set local role authenticated; select set_config('request.jwt.claim.sub','$u',true); "}
function Race($q1,$q2){
 $jobs=@();foreach($q in @($q1,$q2)){$jobs+=Start-Job -ScriptBlock {param($db,$target,$q) $ErrorActionPreference='Continue';$o=@(docker exec $db psql -U postgres -d $target -X -v ON_ERROR_STOP=1 -Atc $q 2>&1|ForEach-Object {$_.ToString()});[pscustomobject]@{Code=$LASTEXITCODE;Output=($o -join "`n")}} -ArgumentList $db,$target,$q}
 $null=Wait-Job -Job $jobs -Timeout 40
 if(@($jobs|Where-Object State -ne 'Completed').Count -ne 0){throw 'Race jobs not finished'}
 $r=@($jobs|Receive-Job);$jobs|Remove-Job
 if($r.Count -ne 2){throw 'Wrong race result count'};return $r
}
function Open(){(SQL "select id||'|'||version from public.bdc_cash_periods where status='OPEN';").Split('|')}
function CheckRace($r,$success,$expected){if(@($r|Where-Object Code -eq 0).Count -ne $success){throw ('Wrong success count: '+($r.Output -join '; '))};foreach($bad in $r|Where-Object Code -ne 0){if($bad.Output -notmatch $expected){throw ('Unexpected race error: '+$bad.Output)}}}
if((SQL "select count(*) from public.bdc_cash_transactions;") -ne '0'){throw 'Race fixture not empty'}
$null=SQL "insert into auth.users(id,email) values ('$admin','race-admin@example.invalid'); insert into public.members(user_id,role,display_name) values ('$admin','admin','Synthetic race admin');insert into public.module_memberships(module_id,user_id,role) values('bdc','$admin','admin');"
$p=Open;$pid1=$p[0];$ver=$p[1]
$null=SQL ((Prefix $owner)+"select public.bdc_mutate('create',gen_random_uuid(),'$pid1',$ver,p_kind=>'receipt',p_date=>'$day',p_amount=>10000);commit;")
$p=Open;$ver=$p[1];$null=SQL ((Prefix $owner)+"select public.bdc_mutate('create',gen_random_uuid(),'$pid1',$ver,p_kind=>'expense',p_date=>'$day',p_amount=>1000,p_description=>'Synthetic expense');commit;")
$ex=SQL "select id from public.bdc_cash_transactions where period_id='$pid1' and kind='expense';";$p=Open;$ver=$p[1];$aid=[guid]::NewGuid().ToString()
$r=Race ((Prefix $admin)+"select public.bdc_receipt_action('reserve',gen_random_uuid(),'$ex','$aid','image/png',100);select pg_sleep(1.5);commit;") ((Prefix $owner)+"select public.bdc_mutate('handover',gen_random_uuid(),'$pid1',$ver,p_date=>'$day',p_amount=>9000,p_confirm=>true);select pg_sleep(1.5);commit;")
CheckRace $r 1 'PERIOD_CLOSED|STALE_VERSION|PENDING_RECEIPT'
$proof=SQL "select status||'|'||(select count(*) from public.bdc_cash_attachments where status='PENDING')||'|'||(select count(*) from public.bdc_cash_handovers) from public.bdc_cash_periods where id='$pid1';"
Assert ($proof -in @('OPEN|1|0','CLOSED|0|1')) 'receipt reservation vs handover, no pending closed period'
if($proof -eq 'OPEN|1|0'){$null=SQL ((Prefix $owner)+"select public.bdc_receipt_action('abandon',gen_random_uuid(),'$ex','$aid');commit;");$p=Open;$ver=$p[1];$null=SQL ((Prefix $owner)+"select public.bdc_mutate('handover',gen_random_uuid(),'$pid1',$ver,p_date=>'$day',p_amount=>9000,p_confirm=>true);commit;")}
$ver=SQL "select version from public.bdc_cash_periods where id='$pid1';";$a=[guid]::NewGuid().ToString();$b=[guid]::NewGuid().ToString()
$r=Race ((Prefix $owner)+"select public.bdc_correct_closed('$pid1',$ver,jsonb_build_array(jsonb_build_object('transaction_id','$ex','amount','1000','description','Correction A')),'Synthetic A',true,'$a');select pg_sleep(1.5);commit;") ((Prefix $owner)+"select public.bdc_correct_closed('$pid1',$ver,jsonb_build_array(jsonb_build_object('transaction_id','$ex','amount','1000','description','Correction B')),'Synthetic B',true,'$b');select pg_sleep(1.5);commit;")
CheckRace $r 1 'STALE_VERSION'
$proof=SQL "select (select count(*) from public.bdc_correction_groups),(select count(*) from public.bdc_cash_audit where operation='correction'),(select description from public.bdc_cash_transactions where id='$ex'),(select balance from public.bdc_period_summary where id='$pid1');"
Assert ($proof -eq '1|1|Synthetic expense|0') 'concurrent corrections, one group and audit; original unchanged'
$p=Open;$pid2=$p[0];$ver=$p[1]
$r=Race ((Prefix $owner)+"select public.set_module_admin_access('bdc','$admin',false,true,'Synthetic revoke race',gen_random_uuid());select pg_sleep(1.5);commit;") ((Prefix $admin)+"select public.bdc_mutate('create',gen_random_uuid(),'$pid2',$ver,p_kind=>'receipt',p_date=>'$day',p_amount=>1000);select pg_sleep(1.5);commit;")
Assert ($r[0].Code -eq 0) 'owner revocation committed'
if($r[1].Code -ne 0){Assert ($r[1].Output -match 'FORBIDDEN') 'concurrent mutation denied after revocation'}else{'PASS concurrent mutation serialized before revocation'}
$proof=SQL "select (select count(*) from public.module_memberships where module_id='bdc' and user_id='$admin'),(select count(*) from public.module_access_audit where target_user='$admin');"
Assert ($proof -eq '0|1') 'revocation membership and audit exact'
$null=SQL ((Prefix $admin)+"do `$b`$ begin if exists(select 1 from public.bdc_cash_periods) then raise exception 'Revoked read';end if;begin perform public.bdc_mutate('create',gen_random_uuid(),'$pid2',$ver,p_kind=>'receipt',p_date=>'$day',p_amount=>1);raise exception 'Revoked mutation';exception when insufficient_privilege then null;end;end `$b`$;commit;")
'PASS revoked admin cannot read or mutate after race'
'PASS fixture retained only in separate synthetic DB'
