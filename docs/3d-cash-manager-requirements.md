# 3D Cash Manager — approved direction
Date: 2026-12-04
Source: user requirements document and latest user correction. This condensed baseline does not supersede original requirements.
## Scope
Extend Kas-3D, no rewrite. Preserve all existing data/functions and URL. Rebrand login/header/launcher/browser/PWA/logo. Blue personal module, emerald BDC module. Home launcher shows authorized modules only, responsive on desktop/Android.
## Access
Both existing owners access both modules. Existing admin is same person for personal and BDC; retain existing personal permissions and add BDC admin permissions. BDC-only accounts cannot access personal tables/API/routes. Do not equate global admin with module membership. Owners manage admin access and see audit; BDC admins read history/reports and create/edit/soft-cancel open receipts/expenses, no handover/closed mutations. Personal behavior unchanged.
## BDC flows
Start zero, no opening balance; aggregated cash receipts only, optional cashier/note; expense requires purpose, optional private photo receipt/note. Automatic numbers, dates, actor/time. No patient details, noncash or ERP integration. Dashboard shows active period, balance, receipts, expenses, handovers, last handover, shortcuts and recent activity. Balance = receipts - expenses - handovers. Reject negative balance on create/edit/cancel.
Owner confirms entire physical balance with date, amount, difference, note and checkbox. Reject mismatch. Atomically lock old period, record unique handover and open next period at zero. One OPEN period. No backdating into closed periods, no duplicate requests or concurrent inconsistency. Do not treat handover as expense or personal income. Closed history immutable; owner corrections only via explicit reason, confirmation, audit, reconciliation-safe append-only mechanism.
History filter date/period/type/text, actor, receipt, status/lock. Reports daily/weekly/monthly/date range/period, detail and totals/closing owner/date/status, actual Excel and PDF. Private storage access checks.
## Security
Per-module RLS/API authorization, database-side transactional validation and locking, integer rupiah, idempotency, audit before/after actor/time; no secrets or production financial records in GitHub. Preserve production throughout development; isolated staging, additive migrations, tested backups/rollback, approval before merge/deploy. No software installation or cost without permission.
## Acceptance
Period 1: receipts 5m+7.5m, expense 2.75m, handover 9.75m, zero balance; closed period immutable; period 2 OPEN zero. Reject mismatched physical amount, concurrent edits/duplicate closes, negative balances, unauthorized cross-module requests, backdating, unauthorized attachments. Existing personal data unchanged; regression and Android/PWA tests; backup restore and rollback verified.
## Roadmap
P00 preparation; P01 launcher/rebrand; P02 DB/access; P03 transactions/storage; P04 handover; P05 reports/history; P06 testing; P07 approved production deployment. Estimated total 32–44 work-hours (planning estimate only). Target additional cost Rp0 subject to quota.
