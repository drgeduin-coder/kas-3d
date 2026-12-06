# AGENTS.md — 3D Cash Manager

## Startup and scope
- Work on the existing private repository drgeduin-coder/kas-3d, based on feature/3d-cash-manager. Never write to main. Codex may use a temporary task branch only if its base is the current development branch; report branch and base SHA. Do not replace the approved branch with main.
- Read .ai/STATE.md and docs/3d-cash-manager-requirements.md before doing work. Read relevant existing evidence; latest user correction wins. Verify checkout, commit and working tree. If the approved baseline is inaccessible, stop and report.
- Extend the existing static HTML/CSS/JavaScript PWA, Supabase and Cloudflare Pages; no rewrite, scope expansion or new paid service. Preserve existing personal cash functionality, data and users.
- Owner approved 2026-12-06: local-only implementation and synthetic tests P01–P06 may proceed while remaining P00 release gates are open. Use an unpushed isolated worktree; no runtime publication until preview isolation, actual Auth/API and recovery gates pass. Do not mark P00 complete prematurely. Do not repeat completed audits, setup or passing tests unless a relevant change or evidence gap warrants it. Group related tasks and tests. No unnecessary confirmation for approved low-risk work; ask before production changes, destructive actions, new software installation or cost.

## Safety boundaries
- Production main, kas-3d.pages.dev and Supabase erizugopfzsapxigtuxg are protected. Do not merge, deploy, change production settings, apply production migrations, access production financial data or use production OAuth sessions in automated tests.
- Existing app.js uses the production endpoint and OAuth redirect. Before serving the app or running integration tests, establish safe mock or isolated local configuration and block production requests. Do not request production-domain access to make tests pass. Keep secrets, backups and real financial data out of GitHub and Cloud.
- Codex Cloud cannot assume access to the PC local staging or Desktop Commander. Use synthetic data and determine available isolated tooling. If database integration, backup/restore or network isolation cannot be verified in Cloud, record BLOCKED and defer only the relevant gate to the PC. Never claim a mock test is a real integration test.
- Do not touch unrelated projects, containers or services. Do not bypass network restrictions. Preview deployment must be isolated; if isolation is unverified, do not publish app changes or push changes that trigger an unsafe preview.
- No production release until financial integrity, authorization, regression, backup/restore and rollback are verified and user expressly approves.

## Approved access and accounting
- Existing two owners retain Kas Pribadi and receive BDC owner access. The same existing admin retains personal access and gains BDC admin access. All three see both modules. Future BDC-only admins must be denied personal data by database/API, not just UI.
- Blue personal module, emerald BDC module, Home launcher. Preserve personal logic.
- BDC starts at zero; only cash receipts and expenses. Full physical cash handover confirmed by owner only, exact balance required; atomic close and next-period open, one active period. Reject negative balances, duplicate handovers, conflicting writes, backdating and unauthorized mutations. Closed history immutable except explicit audited correction mechanism with reconciled balances.
- No BDC ERP integration or automatic posting into personal cash. Use private receipt storage; audit actor, time, before/after.

## Verification and handoff
- Test targeted changes and affected regression/security boundaries. Record test commands/results and commit baseline; distinguish PASS, FAIL, BLOCKED and NOT RUN. Do not re-run unchanged passing tests without a reason.
- Use existing .ai/STATE.md and documentation rather than parallel state systems. After each milestone update checkpoint, changed files/migrations, test evidence, approved decisions, risks, next safe action and commit reference (use actual commit/PR reference when available; no fabricated or self-referential SHA).
- Keep changes reviewable. Use development branch or reviewable task branch based on it; no force pushes or automatic merges. User approval required for production.
- Respond in simple Indonesian, concisely and with evidence. Target Rp0 additional cost. GitHub is shared source of truth across PC, laptop and Codex Cloud.
