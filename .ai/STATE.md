# PROJECT STATE
PROJECT: 3D Cash Manager (existing Kas-3D)
REPO: drgeduin-coder/kas-3d
BRANCH: feature/3d-cash-manager
BASE_COMMIT: 0698cd060aceac008bdff92a9adcf93fdb140781
PRODUCTION_BRANCH: main (no merge or deploy without explicit approval)
PRODUCTION_URL: https://kas-3d.pages.dev
SUPABASE_PROJECT: erizugopfzsapxigtuxg
CHECKPOINT: 3DCM-P00.02
STATUS: IN PROGRESS — staging runtime and original schema recovered; integration and recovery gates still open
## CURRENT OBJECTIVE
Prepare isolated local staging and tested recoverable backup/rollback before feature implementation.
## VERIFIED FACTS
- Audit: private repo, static HTML/CSS/JS; Supabase Auth/PostgreSQL; members/categories/transactions/transaction_audit with RLS; all three existing users have Google identities.
- Existing migrations: 20261124040944 kas3d_initial, 20261124040954 restrict_auto_rls_function. Security advisor warns leaked-password protection disabled; password fallback exists.
- Feature branch created from base commit. Requirements in docs/3d-cash-manager-requirements.md; original user document remains authoritative subject to latest correction.
- PC DESKTOP-BL2SQPV is main local environment; laptop used for connector work, no additional installation. Git, Node/npm, Docker Engine 29.9.2, Supabase CLI 2.121.0 available. Free C 19825418240, D 178530070528, E 263926784000 bytes at preflight. Docker disk confirmed on D:\DockerDesktopData\wsl\DockerDesktopWSL\disk\docker_data.vhdx.
- Transient DNS failure resolved without network changes. git ls-remote verified main and feature. Clone PASS at D:\AI-Studio\3D-Cash-Manager\repository; correct origin, feature branch, clean worktree. Fast-forward verified local HEAD f59818fb3eb52ab451c22cf98d13b0cb3446b219 before this documentation update.
- Supabase init PASS in separate D:\AI-Studio\3D-Cash-Manager\kas3d-staging. Local project_id kas3d-staging, postgres major 17, API 54321, DB 54322, Studio 54323. No prod link or staging runtime in the prior record. Desktop Commander returned `not_found` and `retry_original: false` when asked for existing preflight result `a63f6dc3-4b84-434a-9714-63e820619aea`. Port/identity evidence remains BLOCKED. PC setup was not repeated.
## LOCKED DECISIONS
- Same existing admin handles personal and BDC cash; KEEP existing personal access, ADD BDC access; both existing owners retain personal and gain BDC owner access. All three see both launcher cards; BDC-only future users cannot access personal data. Preserve personal functions.
- Keep existing repository, stack, production URL and Supabase production project; no automatic personal posting from BDC handover.
- No cost or software installation without approval. No production migration, merge, deployment or network change without relevant approval. No production data/secrets in GitHub. Preview must not use production data.
- Running container dqbiz-fin01-t2b-postgres belongs to another project; do not touch it or perform Docker cleanup.
## VERIFICATION
- PASS Cloud baseline. GitHub `refs/heads/feature/3d-cash-manager` resolved to `6d2ed972b6dd11c62bc913067e2448b87dc10689`. The snapshot's `git write-tree` matched GitHub tree `34975d6f7369fd1395aeb35285db21dd66384e1a` exactly. Cloud initially mounted the `0698cd0` onboarding checkout. Git transport returned 403 under the Cloud proxy, so the matching snapshot was recovered through GitHub's API.
- PASS Cloud HTTP isolation and credential checks. Current, enforced allowlist and executor policy contain only `esm.sh` and `www.esm.sh`. No bound secrets, runtime variables, or outbound identities. Offline checks matched production endpoints in the tracked source against the allowlist and found no checked database variables or config files. The frontend was not started and no production endpoint was contacted.
- Earlier PC clone/init and reported onboarding smoke results retained. The delta from `0698cd0` to handoff is documentation only, so those checks were not repeated.
- BLOCKED staging PC identity/ports, PG17 staging and synthetic Auth/API/RLS tests, schema-only baseline, backup/restore and rollback, and Cloudflare production release identity and preview isolation. Docker Cloud daemon 29.9.2 is available. Supabase and PostgreSQL tools and cached database images are absent. No installs, pulls, or network changes.
- NOT RUN BDC correction tests, pending implementation. Design and verification criteria are in the [P00.02 checkpoint](../docs/3d-cash-manager-p00.02.md).
## OPEN ITEMS / NEXT ACTION
- Resume from the existing PC `kas3d-staging` project when current port/identity evidence is available. Use the [P00.02 checkpoint](../docs/3d-cash-manager-p00.02.md) for the exact staging, schema, recovery and preview checks. Keep production access, backup material and financial records outside Cloud and GitHub.
- Use the correction design as a basis for future implementation. The proposed nominal rule keeps the confirmed handover reconciled. An unresolved historical variance needs an accounting decision before implementation.
- Keep P00.02 open until the required gates are verified. The feature branch history supplies the commit that records these results and the design.

## CODEX CLOUD HANDOFF (2026-12-05)
- User chose Codex Cloud via Chrome for faster development without laptop software installation. PC remains fallback for isolated database tests and secure backup/restore; do not duplicate existing PC setup.
- User screenshot confirms environment publication for kas-3d. Onboarding reported main 0698cd0, local port 3000, login/assets and simulated JS/service worker/error-handling checks PASS; actual authenticated integration NOT VERIFIED. Onboarding evidence is user-reported, not independently executed here. Do not repeat unchanged smoke tests unnecessarily.
- User replaced startup skill and completed network review with esm.sh-only intent; effective network policy and correct development branch still require confirmation in the next Cloud task. No production endpoint permission, credentials or actual production login needed. Do not run original frontend against production.
- AGENTS.md created and verified on development branch at commit 0b11f471fe895b92f120de43b8e9e45ea57dc47e; main remains protected. Use latest feature branch baseline, not the onboarding main checkout. A temporary Codex task branch based on latest feature is acceptable. Never target main for merge/deployment.
- Efficiency: reuse verified evidence; test only new/affected behavior and required safety gates; group related work; do not repeat unchanged passing work. Roadmap target 7 workdays, 21–28 hours estimated, not guaranteed; safety gates remain mandatory.
- Next Cloud task: verify base SHA and read AGENTS.md, state and requirements. Establish isolation and check whether Cloud can support required staging DB verification without production access or new paid services. If blocked, document and defer affected gate to existing PC; do not claim PASS or rerun PC setup. No feature coding until P00 preparation gates are satisfied. No merge/deploy/production mutation authorized.

## LATEST WORKFLOW DECISION (2026-12-05, supersedes Codex handoff)
- Owner explicitly chose to return to ChatGPT Project as primary development workflow after Codex Cloud limitations and lengthy Windows desktop/CLI setup. Do not require Codex or further installation, sandbox setup, login, or troubleshooting. Codex CLI installation/login succeeded per user, but it is not a dependency; do not uninstall or clean files without separate approval.
- Use GitHub Connector for code/docs and Desktop Commander only for necessary local actions; group checks and operations, avoid repeated screenshots and already verified work. Use existing PC staging and project folder, no duplication. Preserve evidence from Codex Cloud rather than rerun it.
- Resume P00.02 with outstanding staging, schema baseline, backup/restore and release/preview safety checks. If local PC unavailable, work on independent safe preparation through connectors; report genuine blockers. Keep feature implementation and production approval gates as previously agreed. No production mutation, merge or deployment.

## CURRENT PC PROGRESS (2026-12-05)
- ChatGPT Project primary workflow confirmed. PC online; local repo clean and fast-forwarded through 8ef2f511a6408b3184c28fbacda4b0e7e7fee8e3. Staging identity and free ports verified before start. No production link. PostgreSQL 17.11 running, project labels and local API URL verified; supabase start exit 0. All app DB containers active, vector was restarting at initial observation. No other running containers at observation. Published ports bind 0.0.0.0 and IPv6: synthetic data only; do not import production backup into this runtime. No firewall/network changes authorized.
- Original migration SQL recovered directly from production migration metadata (read-only), verified files in GitHub: supabase/migrations/20261124040944_kas3d_initial.sql and 20261124040954_restrict_auto_rls_function.sql. Last migration-file commit 8ef2f511a6408b3184c28fbacda4b0e7e7fee8e3. Current production catalog checked constraints, indexes, triggers, role/column grants and RLS. Full schema parity not yet proved. Second migration revokes execution of hosted public.rls_auto_enable(), absent on local; preserve canonical file but do not apply locally as-is. First migration copied to existing staging and applied with explicit --local, exit 0; verified four tables with RLS true, four original category defaults, zero transactions and zero members. No real accounts/transactions read or copied.
- Initial shell startup failed due to PowerShell native stderr handling; corrected invocation succeeded. One migration guard failed due to command quoting, corrected using inspected JSON labels. Do not repeat these now-passing checks absent drift.
- Auth/API permission and audit integration tests NOT VERIFIED; attempted combined test execution was not accepted by tool safety check, no successful execution reported. Do not treat as a runtime failure or bypass tool safety. Backup/restore and production release/preview verification still open. No production migration/deploy or feature code change. Next: safe supported local integration testing, recovery and preview gates; then feature development. Keep protected production unchanged.
