$ErrorActionPreference='Stop'
$w=Split-Path $PSScriptRoot -Parent
$stage='D:\AI-Studio\3D-Cash-Manager\kas3d-staging'
if((git -C $w branch --show-current) -ne 'local/cash-session-books'){throw 'Wrong session-books worktree'}
$db='supabase_db_kas3d-staging'
$i=(docker inspect $db|ConvertFrom-Json)[0]
if($i.Config.Labels.'com.supabase.cli.project' -ne 'kas3d-staging' -or !$i.State.Running -or (Test-Path (Join-Path $stage 'supabase\.temp\project-ref'))){throw 'Staging mismatch'}
if(Get-NetTCPConnection -LocalPort 8088 -State Listen -ErrorAction SilentlyContinue){throw 'Local test port in use'}
$ErrorActionPreference='Continue'
$raw=supabase status --workdir $stage -o json 2>$null
if($LASTEXITCODE -ne 0){throw 'Local status unavailable'}
$ErrorActionPreference='Stop'
$s=($raw -join "`n")|ConvertFrom-Json
if($s.API_URL -ne 'http://127.0.0.1:54321' -or $s.PUBLISHABLE_KEY -notmatch '^sb_publishable_[A-Za-z0-9_-]+$'){throw 'Local config invalid'}
$env:KAS3D_LOCAL_PUBLISHABLE_KEY=$s.PUBLISHABLE_KEY
$raw=$null;$s=$null
try{node (Join-Path $PSScriptRoot 'serve-local.mjs');if($LASTEXITCODE -ne 0){throw 'Local server failed'}}finally{Remove-Item Env:KAS3D_LOCAL_PUBLISHABLE_KEY -ErrorAction SilentlyContinue}
