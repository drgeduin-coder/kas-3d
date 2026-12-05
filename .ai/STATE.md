# PROJECT STATE
PROJECT: 3D Cash Manager (existing Kas-3D)
REPO: drgeduin-coder/kas-3d
BRANCH: feature/3d-cash-manager
BASE_COMMIT: 0698cd060aceac008bdff92a9adcf93fdb140781
PRODUCTION_BRANCH: main (no merge or deploy without explicit approval)
PRODUCTION_URL: https://kas-3d.pages.dev
SUPABASE_PROJECT: erizugopfzsapxigtuxg
CHECKPOINT: 3DCM-P00.02
STATUS: IN PROGRESS
## CURRENT OBJECTIVE
Prepare isolated local staging and tested recoverable backup/rollback before feature implementation.
## VERIFIED FACTS
- Audit: private repo, static HTML/CSS/JS; Supabase Auth/PostgreSQL; members/categories/transactions/transaction_audit with RLS; all three existing users have Google identities.
- Existing migrations: 20261124040944 kas3d_initial, 20261124040954 restrict_auto_rls_function. Security advisor warns leaked-password protection disabled; password fallback exists.
- Feature branch created from base commit. Requirements in docs/3d-cash-manager-requirements.md; original user document remains authoritative subject to latest correction.
- PC DESKTOP-BL2SQPV is main local environment; laptop used for connector work, no additional installation. Git, Node/npm, Docker Engine 29.9.2, Supabase CLI 2.121.0 available. Free C 19825418240, D 178530070528, E 263926784000 bytes at preflight. Docker disk confirmed on D:\DockerDesktopData\wsl\DockerDesktopWSL\disk\docker_data.vhdx.
- Transient DNS failure resolved without network changes. git ls-remote verified main and feature. Clone PASS at D:\AI-Studio\3D-Cash-Manager\repository; correct origin, feature branch, clean worktree. Fast-forward verified local HEAD f59818fb3eb52ab451c22cf98d13b0cb3446b219 before this documentation update.
- Supabase init PASS in separate D:\AI-Studio\3D-Cash-Manager\kas3d-staging. Local project_id kas3d-staging, postgres major 17, API 54321, DB 54322, Studio 54323. No prod link, no staging runtime started. Port/identity preflight requested via Desktop Commander call a63f6dc3-4b84-434a-9714-63e820619aea; result not yet confirmed; retrieve existing call result, do not retry blindly.
## LOCKED DECISIONS
- Same existing admin handles personal and BDC cash; KEEP existing personal access, ADD BDC access; both existing owners retain personal and gain BDC owner access. All three see both launcher cards; BDC-only future users cannot access personal data. Preserve personal functions.
- Keep existing repository, stack, production URL and Supabase production project; no automatic personal posting from BDC handover.
- No cost or software installation without approval. No production migration, merge, deployment or network change without relevant approval. No production data/secrets in GitHub. Preview must not use production data.
- Running container dqbiz-fin01-t2b-postgres belongs to another project; do not touch it or perform Docker cleanup.
## VERIFICATION
- Repo/branch/base, local clone and init PASS; source code unchanged. Production deployment identity, staging runtime, backup/restore, boundary tests NOT VERIFIED.
- Current frontend has production endpoint; do not serve it unmodified as staging.
## OPEN ITEMS / NEXT ACTION
- Retrieve pending read-only port/identity preflight result. If safe, start isolated Supabase local runtime with synthetic data only; verify exact project containers and ports without exposing keys. No other project changes. Check local clone sync via fast-forward if clean after state update.
- Reconstruct versioned baseline schema from actual production metadata read-only, plan secure production backup outside GitHub and verify restore in isolated environment; verify Cloudflare release and preview isolation.
- Define closed-period correction semantics before implementation. Continue safe steps; stop at actual approval boundary or blocker.

## CODEX CLOUD HANDOFF (2026-12-05)
- User chose Codex Cloud via Chrome for faster development without laptop software installation. PC remains fallback for isolated database tests and secure backup/restore; do not duplicate existing PC setup.
- User screenshot confirms environment publication for kas-3d. Onboarding reported main 0698cd0, local port 3000, login/assets and simulated JS/service worker/error-handling checks PASS; actual authenticated integration NOT VERIFIED. Onboarding evidence is user-reported, not independently executed here. Do not repeat unchanged smoke tests unnecessarily.
- User replaced startup skill and completed network review with esm.sh-only intent; effective network policy and correct development branch still require confirmation in the next Cloud task. No production endpoint permission, credentials or actual production login needed. Do not run original frontend against production.
- AGENTS.md created and verified on development branch at commit 0b11f471fe895b92f120de43b8e9e45ea57dc47e; main remains protected. Use latest feature branch baseline, not the onboarding main checkout. A temporary Codex task branch based on latest feature is acceptable. Never target main for merge/deployment.
- Efficiency: reuse verified evidence; test only new/affected behavior and required safety gates; group related work; do not repeat unchanged passing work. Roadmap target 7 workdays, 21–28 hours estimated, not guaranteed; safety gates remain mandatory.
- Next Cloud task: verify base SHA and read AGENTS.md, state and requirements. Establish isolation and check whether Cloud can support required staging DB verification without production access or new paid services. If blocked, document and defer affected gate to existing PC; do not claim PASS or rerun PC setup. No feature coding until P00 preparation gates are satisfied. No merge/deploy/production mutation authorized.
