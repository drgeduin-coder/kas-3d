# PROJECT STATE
PROJECT: 3D Cash Manager (existing Kas-3D)
REPO: drgeduin-coder/kas-3d
BRANCH: feature/3d-cash-manager (documentation + original baseline migrations only)
PRODUCTION_BRANCH: main (protected by owner approval gate)
BASE_COMMIT: 0698cd060aceac008bdff92a9adcf93fdb140781
PRODUCTION_URL: https://kas-3d.pages.dev
SUPABASE_PROJECT: erizugopfzsapxigtuxg
CHECKPOINT: 3DCM-P03/P04/P05 local core implemented; P06 partial actual verification; P00 publication gates remain open.
STATUS: IN PROGRESS — local-only actual implementation.
## CURRENT OBJECTIVE
Continue actual implementation on existing isolated PC worktree. Finish private receipts, reconciled closed correction, XLSX/PDF and missing tests. Do not redesign, rebuild, or use additional prototype work as a substitute for actual integration.
## LOCKED DECISIONS
- Owner approved 2026-12-06 local coding/synthetic integration P01–P06 independently of remaining P00 gates. Outstanding actual Auth/API, secure production backup/recovery, Cloudflare preview isolation mandatory before runtime publication/deployment; no waiver. Owner explicitly approves production merge/deploy separately.
- ChatGPT Project primary; GitHub Connector source/doc verification and docs sync, Desktop Commander local actions, Supabase Connector authorized metadata. No further Codex setup, software installation, cost, network/security change, unrelated project changes, or bypass of tool safety.
- Two existing owners and same existing admin retain personal rights and gain BDC rights; BDC-only admins denied personal DB/API/UI. Owner manages Admin module access only (does not create Auth users via current implementation). Preserve personal data/functions. No BDC ERP integration, no auto personal posting, no opening balance. Full exact handover, one active period, closed immutable except append-only reconciled owner correction. No unresolved variance adjustment without accounting decision. Target Rp0.
## LOCAL SOURCE OF TRUTH (UNPUSHED)
- PC DESKTOP-BL2SQPV; repository D:\AI-Studio\3D-Cash-Manager\repository on feature/3d-cash-manager, clean at last observed base 3b9ee7838ad69c241f2bc5ce380f7427056390c5.
- Implementation worktree D:\AI-Studio\3D-Cash-Manager\implementation; branch local/3d-cash-manager-implementation; HEAD 453282360208d451ddca5bdfdf4789e204dc83ad, clean, 7 local commits based on 3b9ee78. Do NOT clone anew, reset, or push. GitHub remote has docs only; do not mistake remote for latest source. Verify local branch/HEAD/worktree before next edits.
- Local verified complete-history bundle D:\AI-Studio\3D-Cash-Manager\implementation-453282360208.bundle, SHA256 5C85BB6ADEEA3DDBD6C0B4E5503ED8E093A805FA5C19FA29C244278D3FABE57C; not offsite. Do not put runtime code/bundle in GitHub until publication gates satisfied. Only docs synced now. Do not serve app against production.
- Local source commits: 0710241 launcher/rebrand; 0777ad1 module memberships; 3577d39 BDC ledger & handover; f6ad869 BDC UI/forms/report totals; fced3be browser harness; 5eba361 Admin management/scoped actor labels and corrected role-state function; 4532823 branding/actor names/Admin UI/audit view.
- Runtime config intentionally null. localConfig only allows localhost browser + http://127.0.0.1:54321 and sb_publishable_ key format. Never browser service-role secret or production endpoint. Actual login/REST not verified; previous tool calls denied, do not retry rejected calls or bypass. 
## VERIFIED LOCAL STAGING
- Existing D:\AI-Studio\3D-Cash-Manager\kas3d-staging, project_id kas3d-staging, no hosted link, PG17.11 container supabase_db_kas3d-staging. Docker 29.9.2; PC online last session, Docker Desktop existing install resumed. Ports bind all interfaces: synthetic only; never import actual production data. Auth health HTTP 200; edge runtime exited and vector restarting at last observation; full services not verified.
- Original migrations 20261124040944 and 20261124040954 recovered from hosted migration history read-only. First applied locally; second hosted-specific function absent locally, retained canonical file, not applied as-is.
- New local applied migrations 20261206105106_module_memberships.sql, 20261206105428_bdc_cash_ledger.sql, 20261206110700_module_admin_and_actor_labels.sql, 20261206110903_fix_admin_membership_role.sql. All applied explicit --local. Do not reapply/recreate; if generator stalls after empty file creation, inspect exact process and file, never terminate unrelated processes. Current staging personal hash b48224bcd0703ba25944146bd84c9c1d, two synthetic entries unchanged; BDC one OPEN period #1 balance 0, rollback tests leave no BDC rows. Synthetic identity sequence gaps may occur after rollback; no reset.
- Separate synthetic DB kas3d_bdc_concurrency_p06 retains race-test fixtures, not empty; don't reset or reuse as empty. Original recovery drill kas3d_restore_drill_p00 partial failed, kas3d_restore_drill_p00_v2 successful; preserve both, do not mutate as test targets. Original synthetic archive backup-drill-p00\synthetic.dump SHA256 BEAD4394E48F41277DD404580046FD43CB2AABD048DF8064ECCC2AC17549CECF, confirmed unchanged.
## ACTUAL IMPLEMENTATION AND TEST EVIDENCE
- P01 actual rebrand/launcher/home and module-scoped UI; personal code retained, membership-based gate; JS syntax/unit/browser fail-closed PASS. Actual authenticated launcher and personal browser regression not verified.
- P02 actual module memberships and personal RLS, BDC-only isolation, period/transaction/handover/audit tables, private idempotency journal, owner Admin roster/access grant/revoke/scoped actor labels. SQL-level fixture tests PASS. Initial Admin management test FAIL because current_role special expression, corrected by follow-up migration renaming variable, rerun PASS. No owner role mutation or account creation. Admin management UI dedicated behavior test pending.
- P03 actual receipt/expense create/edit/cancel, dashboard and UI RPC, integer/calendar/chronological nonnegative balance. Storage bon not implemented.
- P04 actual owner-only exact full handover and atomic close/new period, one OPEN, closed edits rejected, replay and concurrency tests PASS. Closed corrections not implemented.
- P05 actual history/date/type/search/status/actor filter, as-of report totals, scoped actor names, owner audit view. Actual XLSX/PDF, attachment details and correction-adjusted reports pending.
- P06 actual local SQL tests with simulated auth claims, not real JWT/Auth. 13/13 Node unit tests PASS; 10 grouped BDC SQL ledger scenarios PASS; personal access regression PASS; owner Admin access tests PASS after correction; three two-session race scenarios PASS; actual source Chrome fixture at requested widths 390/1280 PASS, connect-src none and synthetic adapter. Real authenticated API, Android installed PWA, full personal browser regression, remaining feature tests, backup/rollback, preview isolation not verified. Evidence in docs/3d-cash-manager-p06-verification.md commit 216eb3b57af407a1455e4bee84f6637ac9af5ce9.
## P00 EVIDENCE RETAINED
- Audit private static HTML/CSS/JS PWA and Supabase, existing three linked Google identities, password fallback, leaked-password advisor warning. Earlier baseline 8 application schema fingerprints matched hosted read-only, local and restored DB (before new feature migrations); six served public static files match main baseline. No production financial data copied.
- Prior SQL RLS and synthetic backup/restore PASS (same staging cluster only); no full independent service/Auth recovery proof. Free tier, hosted PG17.12 ACTIVE_HEALTHY and 0 Storage buckets/objects at 2026-12-06 inventory. Secure actual production logical backup including Auth and separate configuration required; future attachments require object backup. No production backup created; local drive encryption not verified.
- Internal Cloudflare project settings unverified; no usable Cloudflare connector, wrangler absent. Preview must be isolated, no runtime publication until gates. No actual Auth/API integration proof; previous synthetic signup/login tool safety refusals not bypassed. No need to redo initial audit or earlier passing unchanged tests.
## IMPORTANT FILES
- AGENTS.md updated to owner-approved gate split.
- docs/3d-cash-manager-requirements.md + original user requirements latest correction authoritative.
- docs/3d-cash-manager-p00.02.md historical evidence and reconciliation-safe closed correction design.
- docs/3d-cash-manager-design-p01-p05.md design/prototype history.
- docs/3d-cash-manager-p06-verification.md current local actual tests and detailed commit references/remaining acceptance matrix. Prior prototype artifacts are historical only, do not restart mock design.
## NEXT ACTION
1. Resume local worktree at recorded HEAD. Implement private receipt lifecycle with open-period auth/storage safeguards, owner reconciled append-only corrections preserving original handover, actual XLSX/PDF and report adjustments. Targeted tests and focused commits, no new costs or software. Do not rerun unrelated PASS tests.
2. Complete affected P06 tests including authorization/concurrency of new features, audit rollback, Admin management UI, personal regressions, actual Auth/API via supported authorized path only, Android/PWA, recovery/rollback and preview. P00 publication gates remain mandatory. Do not publish runtime code or deploy until satisfied.
3. Keep evidence and checkpoint on GitHub; code retained locally until gate. No merge/deploy or actual production change authorized.
