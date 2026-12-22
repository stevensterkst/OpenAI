# Bank-cases — Claude / OpenAI handoff instructions

**Source of truth:** this folder in `stevensterkst/OpenAI`, branch `main`. Always pull/read the latest committed files before editing. Do not rely on chat-local copies or earlier handoff summaries.

## Mandatory workflow
1. Read every source document in the case folder, including every page of PDFs. If text extraction is missing, render each page and OCR it; record unreadable pages explicitly and retry with image inspection. Never silently omit a file.
2. Keep Switzerland (Strateo / Arkéa / Saxo) and Luxembourg (Keytrade Luxembourg / Swissquote Bank Europe) legally and financially separate.
3. Preserve originals. Amend working documents with a dated, clearly attributed amendment layer or native tracked changes; do not silently overwrite/delete source text.
4. Maintain an evidence register with source filename, page/message date, sender/recipient, exact claim supported, status (documented / client-reported / inference / unresolved), and exhibit ID.
5. For email evidence, preserve native .eml with full headers and attachments. A case number, automated receipt or tracking/open notification is not proof of successful login, portfolio access, execution, payment or delivery.
6. Reconcile every asset and cash movement against bank ledgers and receiving-bank statements before quantifying principal, loss or counterfactual growth.
7. Do not commit account numbers, IBANs, identity documents, tax IDs, full email headers or unredacted financial records to public repositories. This repository is public: commit only redacted analyses and drafts. Keep originals in controlled private storage.
8. Clearly label legal conclusions as verified primary law, secondary commentary, inference or counsel-review item. Cite official legislation and primary judgments. Do not state a filing is court-ready while essential facts, exhibits, venue, valuation or service details remain unresolved.
9. For every draft filing, identify the competent authority, exact registered address, language, signature/QES requirements, filing channel, fee/advance and service requirements, all checked against current official sources.
10. Claude: on each task, read this file and the latest dossier/addenda, update the same source-of-truth files in this folder, and commit changes with a dated message. Do not create divergent unlinked copies. Report exact paths, commit SHA, changed files, unresolved blockers and which source pages/emails were inspected.

## Corrected case facts (do not regress)
- Switzerland: Strateo positions were approximately EUR 500,000 in 2019; client estimates current counterfactual value at least EUR 1.5m, not yet independently verified.
- Luxembourg: the approximately EUR 700,000 account belongs to one of four Keytrade Luxembourg accounts and is part of the separate claim against Swissquote Bank Europe. It is not a Strateo/Saxo amount.
- New Swiss issue: Saxo acknowledged withdrawal/transfer requests on 31 Aug and 18 Nov 2026; on 15 Dec 2026 Saxo said transfers were still being processed due to high incoming volume. Client reports approximately EUR 1m cash remains unpaid; verify against Saxo ledger and receiving-bank statement. Include this as a distinct 2026 contractual non-payment / failure-to-execute issue, without treating acknowledgements as proof of completed payment.
- Do not infer platform access from case numbers or emails. Demand successful-authentication/session/audit records.
- Do not assert the 15 Dec 2026 limitation date was protected unless a timely filing receipt proves it. Analyse each claim and defendant separately.

## Current amendment
Read `Bank-cases-Swiss-Saxo-transfer-out-addendum-2026-12-22.md` first. It records the newly retrieved Gmail evidence and the corrected account classification. Continue by integrating it into the main working dossier and preparing separate, properly addressed Swiss pleadings only after verifying the indispensable items listed in section 8 of that addendum.
