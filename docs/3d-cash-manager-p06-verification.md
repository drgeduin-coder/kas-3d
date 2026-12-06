# 3D Cash Manager — P06 verification plan and offline evidence
Date: 2026-12-05
Status: P06 independent prototype verification executed; full integration NOT RUN/BLOCKED. P00.02 remains the active integration checkpoint. No gate waived.
Baseline: main 0698cd060aceac008bdff92a9adcf93fdb140781; design d99245620931bfffd2b83deccc491bcaa6fcf589; state baseline 261457c394ee4e6a1bf0f5ab4cb219018c108fd3.

## Executed offline tests
Original artifact SHA256 4ec7c5017fa90e1b48870875b6cea4dc73672bc604ecbf675c4836eed8edaab4. Revised conversation artifact 3d-cash-manager-prototype-p06.html SHA256 b745447ec4990ea7ce8d03ffb5cf1635484e4377ef94452c3bb09396dc7b67f9.
Python Playwright with installed Chromium, fresh in-memory HTML page per case, viewport 390x844. All requests intercepted and aborted; each case asserts no requests and no page errors. No account credentials, Supabase calls, or deployment. Test command: python test_offline.py <prototype.html> (local test artifact, not a repo runtime dependency).
| ID | Scenario | Before | After |
|---|---|---|---|
| P06-O01 | Reject zero, negative, fractional and >1e12 rupiah; whitespace expense, past/future date; balance unchanged | PASS | PASS |
| P06-O02 | Reject 2026-02-30 with fixture period starting 2026-01-01 | FAIL | PASS |
| P06-O03 | Receipt cashier and note searchable, one matching row | PASS | PASS |
| P06-O04 | Date filter with no matching rows must report zero filtered totals | FAIL | PASS |
| P06-O05 | Reversed date range must display error | FAIL | PASS |
| P06-O06 | HTML-like receipt description rendered as text, no image element/script execution/request | PASS | PASS |
| P06-O07 | Reject repeat handover and update/cancel of old period reference, exactly two periods and zero new balance | PASS | PASS |
| P06-O08 | Dual admin receipt in next period, closed balance unchanged, admin close denied | PASS | PASS |
| P06-O09 | Owner handover note persisted in in-memory model and searchable | PASS | PASS |

Changes to offline artifact only: actual calendar validity (ISO round-trip); distinguish filtered receipt/expense/handover totals from full-period balance/summary; reject reversed date range. 6/9 before, 9/9 after. These tests do not verify authorization against malicious actual API callers or persistence/concurrency. No new claim for previous unrelated tests. Date-range opening/closing as-of balance, export and actual correction/storage remain unimplemented. Prior P01–P05 prototype evidence retained in existing design document. Do not substitute prototype for personal module.

## Actual P06 integration acceptance matrix
Execute after actual P01–P05 implementation and remaining P00 gates. Use synthetic data, isolated target and captured commit SHA; never connect preview to prod. Record each exact scenario, expected/observed, test environment, status and evidence. No final PASS while required tests blocked or not run.
| Group | Required actual test and expected result | Current status |
|---|---|---|
| P06-I01 Identity/release isolation | Verify exact branch/commit, staging endpoint and OAuth redirect; block all production traffic; Cloudflare preview settings nonproduction | BLOCKED |
| P06-I02 Auth | Login/logout, session refresh/expiry, existing Google login flow in approved isolated environment, rejected unauthorized access, no data after logout | BLOCKED |
| P06-I03 Module authorization | Both existing owners + same dual admin both modules, BDC-only admin only BDC, outsider/inactive/anonymous denied. Attempt direct URL/API/table operations cross-module and arbitrary IDs. Role change/revocation applies server-side | NOT RUN |
| P06-I04 Personal regression | Existing personal funding, expense, edit, cancel, categories, dashboard, history, reports, audit and opening/current balances unchanged; compare synthetic before/after and affected grants | NOT RUN |
| P06-I05 Financial happy path | Receipts 5m+7.5m, expense 2.75m, balance 9.75m, full owner handover, period 1 CLOSED at zero, period 2 sole OPEN at zero. Admin can report old and add new | NOT RUN |
| P06-I06 Validation and ledger | Reject noninteger/zero/negative/overflow, malformed/future/closed-period dates, negative after create/edit/cancel, invalid category/period/IDs and unauthorized direct mutations; no partial audit or state change | NOT RUN |
| P06-I07 Handover concurrency | Concurrent same/different IDs, owner-owner close, close vs insert/edit/cancel, stale period/version, permission revocation vs mutation. Exactly one close/new period, no duplicate cash/audit, exact reconciliation; identical replay same result, mismatched payload denied | NOT RUN |
| P06-I08 Audit & correction | Actor/time/server before-after; no direct audit mutation; closed originals immutable. Reconciled owner-only append-only correction, stale/replay denial, audit failure rolls back transaction. Unresolved historical variance requires accounting decision | NOT RUN |
| P06-I09 Attachments | Private receipt upload/replace/read checks, MIME/size validation, arbitrary paths and nonmember denial, no public URL, closed proof immutable, failure/orphan handling | NOT RUN |
| P06-I10 Reports | Daily/weekly/monthly/range/period filters, cancellation and correction handling, opening/closing as-of balances, report totals match authoritative ledger, actual XLSX and PDF open correctly and contain no cross-module data or formula injection | NOT RUN |
| P06-I11 Responsive/PWA | Actual UI at narrow/mobile and desktop, touch, loading/empty/forbidden/error, unsaved changes, back/home, Android installed app identity/update, no financial data cached | NOT RUN |
| P06-I12 Recovery | Independent isolated Supabase restore with DB/Auth/Storage, integrity and actual service access, migration compatibility and rollback, secure production backup plan/evidence | BLOCKED |
| P06-I13 Final review | All required previous cases PASS, no unresolved high-impact flaws, no unauthorized scope/production mutations; owner approval required only for P07 deployment | BLOCKED |

## Remaining gates and resume
P00 SQL-level baseline RLS, app catalog parity and synthetic same-cluster DB restore already verified. Do not redo. Actual Auth/API tests were refused by tool safety; do not retry refused calls or bypass. Internal Cloudflare Pages preview isolation and production recovery readiness still unverified. Do not publish runtime files or migrations until safety prerequisites met. User asked autonomous work through P06, not removal of earlier production safeguards. No change to main, production, feature runtime files, or actual migration in this session. Cost Rp0.


## Actual local implementation evidence — 2026-12-06
Owner approved split of gates: unpushed local P01–P06 implementation/synthetic tests allowed; P00 actual Auth/API, secure production recovery and preview isolation remain mandatory before publication/deploy. Baseline 3b9ee7838ad69c241f2bc5ce380f7427056390c5; PC DESKTOP-BL2SQPV, worktree D:\AI-Studio\3D-Cash-Manager\implementation, branch local/3d-cash-manager-implementation (not pushed).
Local commit sequence:
- 071024157aa0f2dd178efe2b8c04f3e70a52adc7 — rebrand/launcher, module access helpers, local-only fail-closed config.
- 0777ad154634f0f4117776c3dc63a3c3690b6cb8 — P02A module membership and personal RLS.
- 3577d3974b21c7ef3596ee96a64fc53061da147e — BDC period/ledger/handover/audit/request journal and SQL tests.
- f6ad86975f70ff7258f0d8c3aba541288939ab85 — actual BDC UI adapter, forms, report totals and unit tests.
- fced3beac82690fa8f91c93594b628b0e181d1a6 — isolated Chrome test harness.
- 5eba361609129ea6d473f2c9cdf04bbddb16c862 — admin roster/access grant/revoke and scoped actor names; role-state bug fixed via follow-up migration.
- 453282360208d451ddca5bdfdf4789e204dc83ad — branding details, actor labels, owner audit view and Admin management UI. Local worktree clean. Verified Git bundle D:\AI-Studio\3D-Cash-Manager\implementation-453282360208.bundle; SHA256 5C85BB6ADEEA3DDBD6C0B4E5503ED8E093A805FA5C19FA29C244278D3FABE57C. Bundle full history; local disk copy only, not offsite.
Migrations generated by CLI and applied to existing synthetic staging with explicit --local: 20261206105106_module_memberships.sql, 20261206105428_bdc_cash_ledger.sql, 20261206110700_module_admin_and_actor_labels.sql, 20261206110903_fix_admin_membership_role.sql. Hosted-only original 20261124040954 remains unapplied locally (function absent). First generator calls stalled after creating empty files; only identified owned generator processes stopped, then existing generated file filled. First baseline hash query had a missing alias, corrected before migration. No production migrations or runtime files pushed. 
| Test | Evidence |
|---|---|
| P01/P05 JavaScript | node --test tests/module-access.test.mjs tests/bdc-domain.test.mjs: 13/13 PASS; syntax/diff checks PASS. Role-specific launcher, fail-closed local URL/publishable-only key, calendar/amount, BigInt totals, cancellation, report as-of range, search, snapshot/version and request cache. |
| P02A SQL | tests/p02-module-access.sql on local PG17.11 via docker exec psql ON_ERROR_STOP=1: owner backfill/funding; dual admin read/insert/edit and old restrictions; BDC-only personal read/write/escalation denied; inactive/outsider denied; rollback. |
| P02B/P03/P04 SQL | tests/p03-p04-bdc-ledger.sql: initial OPEN zero; personal-only/outsider denied; no direct BDC writes; negative, fractional and future-date reject; replay/conflict/stale version; receipts 5m+7.5m less expense 2.75m; valid edit/cancel and invalid negative rollback; admin handover denied; mismatch/unchecked confirm rejected; exact 9.75m handover closes old/opens next zero; duplicate close replay and closed edit rejection; exact audit actor/count; admin history and next period. 10 grouped PASS. Fixture transaction rolled back. Identity sequences can have gaps after rollback; no resetting sequences. |
| P06 concurrency | Dedicated synthetic DB kas3d_bdc_concurrency_p06 created via local dump/restore of synthetic staging within same PG cluster; two independent psql sessions with simultaneous SQL-level calls and pg_sleep(1.5) while locks held. Three PASS: differing request IDs close same period -> exactly one close and next open, other PERIOD_CLOSED; same receipt request ID concurrently -> two successful replies but one ledger row/audit; close vs edit -> exactly one success, other PERIOD_CLOSED/STALE_VERSION; closed balance zero. Fixture DB retained separately, do not reset/reuse as empty. |
| P02C SQL | tests/p02-admin-access.sql initially FAIL: variable current_role collided with PostgreSQL special expression (diagnostic confirmed false vs renamed variable true). Follow-up migration renamed v_membership_role; rerun PASS owner grant/roster/scoped names/replay, stale-state and owner protection, BDC-only isolation/admin denial, revocation immediately denies DB access, audit. Rollback leaves zero access audit fixtures. Owner UI grants existing registered account via UUID only, no Auth account creation. |
| Actual source browser | node tests/bdc-ui-browser.mjs: isolated Chrome profile, loopback static test server, CSP connect-src none, actual app fail-closed with no config PASS; BDC actual UI using synthetic API adapter PASS at requested window sizes 390/1280, receipt/expense payload, mismatch blocked before RPC, handover, closed controls, report, admin UI, clear, escaped text and actor label. Not authenticated end-to-end, not actual Android PWA, not browser visual layout measurement. Owner management/audit UI syntax PASS, dedicated UI interaction not yet tested. |
| Personal data integrity | Before/after staging transaction-content MD5 b48224bcd0703ba25944146bd84c9c1d (2 prior synthetic entries) unchanged after new migrations and rollback tests. Not full personal browser regression. |

### Actual P06 status update
I03/I04/I05/I06/I07 partially verified at SQL and/or UI-adapter level, as detailed above. I08 base audit verified, closed correction and forced audit failure pending. I09 attachments not implemented. I10 history/report basic totals implemented, actual XLSX/PDF and correction/attachment reporting pending. I11 actual Android, session and complete regression pending. I01/I02/I12/I13 still blocked on actual isolated Auth/API (prior calls denied by tool safety, no retries/bypass), secure production backup/recovery and preview configuration. Next safe local implementation: private receipt upload lifecycle, reconciled append-only closed corrections, actual XLSX/PDF exports and targeted tests, then remaining integration. Do not claim full PASS or readiness. Local runtime config remains null, restricts URL to loopback and key to publishable prefix; never configure production in this worktree. No publication of runtime changes, no prod mutation, no installs/added cost.
