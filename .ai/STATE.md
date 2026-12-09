# PROJECT STATE

PROJECT: 3D Cash Manager (existing Kas-3D)
REPO: drgeduin-coder/kas-3d (private)
DOCUMENTATION_BRANCH: feature/3d-cash-manager
IMPLEMENTATION_BRANCH: feature/cash-session-books
IMPLEMENTATION_BASE: 13deba00f631a689a7c885435ddb2c7d6d4c1523
HEAD: 986df22fd82f55d45b406a8b7eef517afd817581
PRODUCTION_BRANCH: main
PRODUCTION_HEAD: 13deba00f631a689a7c885435ddb2c7d6d4c1523
PRODUCTION_URL: https://kas-3d.pages.dev
PRODUCTION_SUPABASE: erizugopfzsapxigtuxg
CHECKPOINT: 3DCM-S01-SESSION-BOOKS-DRAFT-20261209
PREVIOUS_CHECKPOINT: 3DCM-P07-GO-LIVE-COMPLETE-20261209
STATUS: DEV DRAFT; production LIVE unchanged. Local Node tests PASS, corrected SQL schema/function compilation PASS; behavioral suite halted on missing synthetic admin membership. Read-only staging check: 3 personal owners, 0 personal admins/shared admins, 1 active admin account, 4 active categories, prior rollback confirmed. Test-only fixture correction committed and reread; behavioral retest pending.
PRIOR_GO_LIVE_EVIDENCE: 282c1ae5f8e1ac0654795121bc39bbff9a88c9ec; release runbook final acceptance 5ef3db85cf3862f117a4a65d2a398d30ec013d5a; AGENTS 8e24dae5a6c076828698f40170cf1dd7ee098f63. Historical full evidence retained in these commits.

## CURRENT OBJECTIVE
Owner explicitly approved development of sessions in Kas Pribadi and in-app debit/credit/running-balance books for both modules on 2026-12-09. Continue from verified production base, isolated development only. Preserve live service and all existing data.

## LOCKED SCOPE / DESIGN
- BDC: reuse existing periods, effective transaction/correction data, handovers, photo proof and owner-only close; add selected session cash book, session list and inline book before handover. No BDC schema change.
- Personal: one active numbered session, owner funds/opens and confirms physical return/close; admin records/edits expenses and can view/present close report; exact return incl Rp0; separate next session; mismatch blocks close. Legacy transactions remain unassigned and intact. One-time owner reconciliation of old cash via explicit recorded return; no automatic reset or reassignment. Proposed one funding per session (owner may edit funding while open); no additional funding before close. Keep existing personal cancellation permission owner-only; do not cancel the sole session funding. These implementation choices are subject to owner review before production activation.
- Closed session transactions immutable; owner-only append correction with reason and preserved original rows/physical return, net reconciliation and audit. Returns affect cash but never expense totals. Exact integer rupiah; Jakarta dates. Existing reports/chart/CSV retained and returns accounted for separately.
- New code requires new schema. Additive migration first, old client writes remain available BEFORE activation; after activation old direct writes blocked. Legacy activation is deliberate cutover with actual physical reconciliation, not performed automatically. Previous frontend cannot correctly calculate new handovers after activation; no rollback to incompatible old client after activation. Test compatibility and separate production approval before migration/publication/activation.

## CHANGED / VERIFIED
- Remote feature/cash-session-books created at exact base; compare ahead 17 behind 0; main independently confirmed identical to prior release. Eight changed files only.
- app.js/index.html: personal sessions workflow, legacy reconciliation, book/list, owner close/open/corrections, stale revision/idempotency handling and exact totals; existing reporting and role boundaries retained.
- bdc-domain.mjs, bdc-ui.mjs, style.css: shared BigInt cash book, chronological running balance, cancelled rows excluded from totals, corrections/proof, session navigation and handover review.
- docs/personal-cash-sessions-draft.sql: DRAFT ONLY, not in migration directory; control/revision, sessions, nullable session FK, private mutation/guard/journal, RLS, effective views, audit, legacy reconciliation, closed correction. Initial local rollback-only attempt reached CREATE TRIGGER, then stopped compiling mutate. Root cause: JavaScript replacement interpreted dollar-quote sequence as suffix substitution, corrupting date regex and duplicating 37 lines. Restored exact original draft and changed only date pattern via literal callback; 297 lines, one private and one public mutation definition, verified commit 07b8f278. Second attempt confirmed prior rollback and compiled all schema/functions; fixture missing (not a mutation failure). Owner read-only staging inventory confirmed 3 personal owners, 0 personal/shared admins, 1 active admin, 4 active categories, schema absent. Test-only patch 986df22 grants only missing personal/BDC admin memberships to existing active synthetic admin with no owner membership inside the same BEGIN/ROLLBACK. Verify exact memberships fingerprint and counts unchanged after rollback; no permanent grant or production changes.
- tests/cash-book.test.mjs (4 unit cases); tests/personal-sessions-rollback.sql (planned actual PostgreSQL assertions). V8 fetched exact source 4 unit cases + 1 personal snapshot reconciliation case + 2 JS syntax parses PASS; not Node/browser/DB integration. Verify actual Node suite locally and rollback-only SQL test.
- No production requests/financial mutation, no production migration, no new cost or software. No new approved publication. P07 operational acceptance PASS 7/7 retained; previous authorized receipt upload check with first real expense and intermittent PWA startup monitor retained. Legacy financial backup waiver applies only to old P07 scope, not new BDC data/accounts/config or this migration.

## LOCAL IDENTITY / DO NOT REPEAT
- Existing PC implementation D:\AI-Studio\3D-Cash-Manager\implementation, local/3d-cash-manager-implementation at released 13deba0; old untracked artifacts/cleanup draft/.temp remain; never stage all or delete. Do not change original worktree; new local worktree D:\AI-Studio\3D-Cash-Manager\session-books proposed from exact new remote branch; not created yet. Original feature documentation branch source is stale.
- Existing synthetic staging D:\AI-Studio\3D-Cash-Manager\kas3d-staging; expected unlinked, Docker container supabase_db_kas3d-staging, label com.supabase.cli.project=kas3d-staging, PostgreSQL 17.11 previously. Verify live identity and no hosted link; use only this synthetic DB. Do not reset, delete, reimport or expose network. Prior independent recovery container and archives preserved. Local app loopback 127.0.0.1:8088, API 127.0.0.1:54321. Old tests/start-local.ps1 hardcoded old branch; adjust only authorized local launcher guard when ready, never use wrong runtime. Existing manual PowerShell workflow; no Desktop Commander reconnection needed.
- P07 production main stays live. No repeat P07 migration/deployment or old full financial backup work. No fixture dist publication. No unrelated cleanup/installation/new project.

## NEXT ACTION
1. Existing session-books local worktree created by owner, Node source/unit tests PASS. Fetch exact test-fixture correction 986df22fd82f55d45b406a8b7eef517afd817581 and fast-forward existing local/cash-session-books only; no repeat worktree creation or unchanged JS tests.
2. Verify existing local synthetic Docker staging identity, schema and unlinked config. Run draft SQL + tests/personal-sessions-rollback.sql inside a single BEGIN/ROLLBACK using psql -X -v ON_ERROR_STOP=1 on that exact local container. Compare pre/post counts/schema; no COMMIT. Stop on any failure, diagnose exact error, no blind retry. No production CLI/link.
3. After SQL behavioral proof PASS, generate actual migration filename via Supabase CLI migration new in authorized dev worktree, preserve draft content and test locally; verify local UI sessions/legacy/BDC books, permissions, corrections, build and regression. Save focused checkpoint. Request separate production rollout approval only after verified candidate and legacy cutover/rollback plan.
