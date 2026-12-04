# PROJECT STATE
PROJECT: 3D Cash Manager (existing Kas-3D)
REPO: drgeduin-coder/kas-3d
BRANCH: feature/3d-cash-manager
BASE_COMMIT: 0698cd060aceac008bdff92a9adcf93fdb140781
PRODUCTION_BRANCH: main (do not merge without explicit approval)
EXPECTED_APP_IDENTITY: Kas-3D
PRODUCTION_URL: https://kas-3d.pages.dev
SUPABASE_PROJECT: erizugopfzsapxigtuxg
CHECKPOINT: 3DCM-P00.02
CURRENT OBJECTIVE: prepare isolated staging, recoverable backup and rollback before implementation.
## VERIFIED FACTS
- Read-only audit 2026-12-04: private repo, main baseline above; static HTML/CSS/JS; Supabase Auth/PostgreSQL; existing tables members/categories/transactions/transaction_audit; RLS enabled; Google identities linked for all three existing users.
- Existing migrations: 20261124040944 kas3d_initial and 20261124040954 restrict_auto_rls_function.
- Security advisor: leaked-password protection warning; password fallback still exists.
- New feature branch created from verified main baseline. No production database changes.
## LOCKED DECISIONS
- Latest owner correction 2026-12-04: SAME existing admin handles personal and BDC cash; KEEP existing personal access, ADD BDC access. This supersedes prior generic Admin BDC-only launcher for this account. Users granted only BDC must never access personal data.
- Both existing owners retain personal and gain BDC owner access. Per-module permissions; preserve existing personal behavior. No automatic personal posting from BDC handover.
- Keep existing repo, production URL, frontend stack and Supabase production project; no cost without explicit approval.
- No production migration, merge or deploy until explicit approval after tests. Preview must not connect to production financial data.
## VERIFICATION
- Repository/branch base: verified. Production deployed SHA: NOT VERIFIED.
- Backup/restore, isolated staging, end-to-end authorization: NOT VERIFIED.
## DO NOT REDO
- Do not re-create existing project or users. Do not re-run unchanged baseline discovery except drift check.
## OPEN ITEMS
- Establish isolated local staging without production credentials/data. Check local tools and disk.
- Verify Cloudflare production release and preview isolation; protect preview from unauthorized access.
- Capture recoverable backup securely outside GitHub; test restore and rollback.
- Define correction ledger semantics before implementation; preserve historical handover and reconcile without silently changing closed periods.
## NEXT ACTION
Read-only local preflight then prepare staging/backup plan. Continue safe in-scope steps; stop for installation/cost/production change approval or blocker.
