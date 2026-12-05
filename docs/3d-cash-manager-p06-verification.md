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
