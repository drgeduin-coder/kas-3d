# PROJECT STATE
PROJECT: 3D Cash Manager (existing Kas-3D)
REPO: drgeduin-coder/kas-3d
BRANCH: feature/3d-cash-manager
PRODUCTION_BRANCH: main (protected by owner approval gate)
BASE_COMMIT: 0698cd060aceac008bdff92a9adcf93fdb140781
PRODUCTION_URL: https://kas-3d.pages.dev
SUPABASE_PROJECT: erizugopfzsapxigtuxg
CHECKPOINT: 3DCM-P00.02
STATUS: BLOCKED on actual Auth/API integration and remaining recovery/release gates.
## CURRENT OBJECTIVE
Complete remaining preparation gates. Independent P01–P05 design, offline simulation and P06 additional offline regression tests completed while P00 is blocked; integrate actual app only after prerequisite gates. Do not repeat valid evidence.
## LOCKED DECISIONS
- Latest owner workflow decision: ChatGPT Project is primary. GitHub Connector for source/docs; Desktop Commander for necessary PC operations; Supabase Connector for authorized DB work. No further Codex setup or dependency. Existing Codex CLI install/login is optional; no cleanup/uninstall without separate permission.
- Owner wants autonomous efficient execution: combine related actions, reuse PASS evidence, ask only for actual blockers, destructive/paid/production actions or material business decisions.
- Same existing admin handles personal and BDC cash: KEEP personal access and ADD BDC admin access. Two owners retain personal and gain BDC owner access. All three see both modules. Future BDC-only users denied personal data at database/API. Preserve personal functions. No automatic personal posting of handover; no ERP integration.
- Keep repo, static PWA stack, Supabase production project, URL and Cloudflare. Target Rp0. No production migration, merge/deploy, network/security change or additional software/cost without relevant approval. Never put actual production data, secrets or backups in GitHub/Cloud. No feature coding until P00 preparation gates satisfied. Preview must not connect to production.
## VERIFIED FACTS / COMPLETED
- Existing private repo, static HTML/CSS/JS, four application tables, RLS enabled, Google identities linked for all three users; existing password fallback and leaked-password advisor warning remain. Main SHA above reverified unchanged on 2026-12-05. Do not redo initial audit.
- PC DESKTOP-BL2SQPV, Git/Node/npm/Docker 29.9.2/Supabase CLI 2.121.0 available. Docker disk on D. Repo D:\AI-Studio\3D-Cash-Manager\repository, branch feature/3d-cash-manager, origin verified, last local fast-forward 8ef2f511a6408b3184c28fbacda4b0e7e7fee8e3; later commits docs only. Fast-forward only if clean; no overwrite.
- Existing separate staging D:\AI-Studio\3D-Cash-Manager\kas3d-staging, project_id kas3d-staging, no production link, ports preflight PASS; Supabase start PASS. PG17.11 in supabase_db_kas3d-staging, local API 127.0.0.1:54321. Externally bound interfaces 0.0.0.0/IPv6: synthetic data only, do not import production data. No changes to other containers.
- Recovered original migrations in supabase/migrations/20261124040944_kas3d_initial.sql and 20261124040954_restrict_auto_rls_function.sql from read-only hosted history. First applied --local successfully. Hosted-only public.rls_auto_enable() absent locally; second retained canonically, not applied as-is locally.
- PASS DB-level authorization tests with synthetic users, simulated claims, transactions and rollback: owner funding/cancel, admin expense insert/edit; denial admin funding/cancel/audit and outsider read/write; audit insert/edit/cancel. Not actual Auth/API integration.
- PASS synthetic backup/restore drill using PG17.11 custom archive on PC D:\AI-Studio\3D-Cash-Manager\backup-drill-p00\synthetic.dump, SHA256 BEAD4394E48F41277DD404580046FD43CB2AABD048DF8064ECCC2AC17549CECF. Restore target kas3d_restore_drill_p00_v2 has one transaction Rp9.750.000, one membership and audit; source two synthetic transactions Rp9.751.000; post-backup row absent from restore. First restore target kas3d_restore_drill_p00 failed ownership and is partial, do not use. Successful target restored with local built-in admin. Same staging cluster, not full separate Supabase project recovery. No production data or privilege changes.
- PASS 8 application schema fingerprints (columns/constraints/indexes/policies/RLS/triggers/functions/effective anon/authenticated grants) match production read-only, staging and restored DB.
- PASS six served public production assets normalized content matches baseline main; this is public release content verification, not internal deployment identity/config.
- PASS local Auth health endpoint HTTP 200. Actual synthetic Auth/REST test call refused by tool safety twice, including ordinary local signup/login method. Do not retry rejected methods or bypass safety check. No actual Auth/API PASS. 
- Prior Codex Cloud baseline and isolation proof retained in checkpoint docs; no need to use Codex or repeat onboarding.
## IMPORTANT FILES
- AGENTS.md: project guardrails.
- docs/3d-cash-manager-requirements.md: condensed approved requirement; original user document authoritative subject to latest access correction.
- docs/3d-cash-manager-p00.02.md: detailed evidence, fingerprint hashes, recovery drill limitations and closed-period correction design. Latest evidence commit 20a9c75ba7b64e4a00eae80470e767f953818449.
- supabase/migrations/: original migration baseline. No new live feature source changes yet.
- docs/3d-cash-manager-design-p01-p05.md: implementation-ready design draft, RPC/locking/idempotency, membership and reporting contracts, offline prototype test evidence. Commit d99245620931bfffd2b83deccc491bcaa6fcf589.
- Latest offline artifact 3d-cash-manager-prototype-p06.html in conversation, SHA256 b745447ec4990ea7ce8d03ffb5cf1635484e4377ef94452c3bb09396dc7b67f9, supersedes original prototype for simulation. Not in repo or production. Previous 7 grouped Chromium checks retained at original baseline; 9 new P06 tests: 6 PASS/3 FAIL before fixes, 9/9 PASS after. Fixed invalid calendar dates, misleading filtered report totals, reversed date ranges. No outbound HTTP or uncaught errors in tested cases. Actual Auth/RLS/DB concurrency not proved.
- docs/3d-cash-manager-p06-verification.md: P06 offline evidence and 13-group actual integration acceptance matrix. Commit 50b5f2866ed125d40b0ec7451921242f81ae2d60. Actual P06 remains BLOCKED/NOT RUN.
## DO NOT REDO
- Initial audit, repo clone/init, staging start checks, migration recovery/application, SQL RLS tests, schema parity, synthetic restore drill, six asset comparisons and unchanged offline prototype tests unless relevant state changes. Reuse P06 matrix and fixed prototype; no further mock work as a substitute for actual integration. Do not reinstall tools or restart Codex.
## OPEN / NEXT ACTION
- Actual Auth/API integration remains blocked by tool safety; use only supported authorized workflow when available, no bypass. Full independent restore including service/Auth/Storage and secure production recovery readiness not verified. Production backup must stay on authorized PC, outside GitHub/Cloud; no production backup import into exposed staging.
- Internal Cloudflare Pages production branch/deployment identity and preview isolation unverified; no connector access confirmed and wrangler absent. No unsafe preview or production deployment.
- Resolve remaining P00 gates before integrating P01 into actual app. Reuse tested offline design, database contracts and P06 matrix; do not redesign from scratch. Actual next dependency is an authorized isolated Auth/API test path and verified Cloudflare preview/recovery configuration; no user-facing deployment until all required checks pass. No extra approval for routine safe actions; do not claim full P00 PASS. Owner's final approval still required before production change. Correction design in checkpoint docs; unresolved historical variance requires accounting decision before that feature.

## Recovery readiness findings (2026-12-06)
- Read-only project metadata: Kas-3D ACTIVE_HEALTHY, hosted PostgreSQL 17.12, organization plan free. Storage inventory count only: 0 buckets, 0 objects. Existing recovery scope therefore includes DB/Auth plus separately protected configuration, with no existing Storage object payload at this observation. Recheck before actual backup; do not treat future BDC attachments as covered by DB dump.
- Supabase official docs recommend CLI logical exports and off-site backups for Free tier; downloadable managed backups are not available on Free plan. Use authorized local secure export/recovery workflow, not plan upgrade or cloud duplication. Docs: https://supabase.com/docs/guides/platform/backups and https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore. Actual production backup still NOT VERIFIED. No real data copied.
- Cloudflare official branch controls support disabling automatic preview deployments while preserving production branch settings: https://developers.cloudflare.com/pages/configuration/branch-build-controls/. Actual project settings remain unverified; do not change without authorization.
- Desktop Commander PC DESKTOP-BL2SQPV offline (last seen 19h ago); laptop also offline. Existing local environment unavailable, so no further local recovery/actual implementation tests in this session. Next dependency: reconnect existing PC/agent, then address open gates without repeating PASS tasks or rejected tool calls. No additional prototype work, feature code, production mutation or cost.
