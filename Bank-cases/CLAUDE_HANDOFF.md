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


## 22 December 2026 — verified electronic filing channels
- Kloten: official City page distinguishes contested proceedings from municipal administrative submissions. Contested proceedings are directed to **justitia.swiss**, public delivery address **FCVJA95V**. PrivaSphere is mentioned for a separate administrative channel, not the contested-proceedings channel. Do not direct the user to PrivaSphere for Kloten conciliation.
- Geneva: official judiciary lists **tpi.securise@justice.ge.ch** for secure communications to Tribunal de première instance. This can be selected in PrivaSphere only if the platform recognises the exact secure recipient and the authority confirms the specific conciliation filing is accepted there.
- Kloten office contact remains Friedensrichteramt Kloten + Flughafen, Schaffhauserstrasse 135, Postfach, 8302 Kloten, tel. +41 44 814 35 50, friedensrichter@kloten.ch. Ordinary email is not a valid formal filing channel.
Official references: https://www.kloten.ch/elektronische-eingaben ; https://www.kloten.ch/aemter/3750 ; https://justice.ge.ch/fr/contenu/communication-electronique.


## 22 December 2026 — e-filing corrections

- Kloten conciliation: recipient is Friedensrichteramt Kloten + Flughafen, not the municipality's Stadtrat/Stadtammannamt or Bezirksgericht Bülach. The public PrivaSphere directory does not list the Kloten Friedensrichteramt; its exact eGov recipient must be confirmed by that office. Never use the ordinary enquiry email as formal filing destination.
- Kloten subsequent civil action: public PrivaSphere directory lists Bezirksgericht Bülach at **bezirksgericht_buelach_zh_j40@privasphere.com**. Use only in eGov registered mode with QES-signed filing.
- Canton Zürich confirms PrivaSphere and IncaMail are interoperable and both selectable. The Obergericht's IncaMail regulation applies to Obergericht, Handelsgericht and Bezirksgerichte; do not automatically extend it to Friedensrichterämter.
- Geneva conciliation: PrivaSphere directory lists **jp@justice.ge.ch** for Justice de paix. Supersedes any earlier suggestion to use TPI for conciliation.
- justitia.swiss is pilot-limited for private parties absent a participating-authority invitation; BEKJ expected 1 July 2027.
Official sources: https://www.zh.ch/de/politik-staat/kanton/kantonale-verwaltung/digitale-verwaltung/online-dienstleistungen/mailsysteme-fuer-elektronische-eingaben.html ; https://www.gerichte-zh.ch/sites/default/files/2026-01/Handbuch%20f%C3%BCr%20die%20Friedensrichterinnen%20und%20Friedensrichter%20des%20Kantons%20Z%C3%BCrich%20%284.%20Aufl.%20Version%202.0%29.pdf ; https://www.privasphere.com/authorities_en.jsp ; https://www.justitia40.ch/de/projekte/plattform.


## 23 December 2026 — coordinated K1/K2 pleading revision and evidence audit

Latest working pleadings:
- K1 Saxo/Kloten: `2026-12-22-K1-Saxo-Kloten-Schlichtungsgesuch-DE-EN.md` — latest substantive commit 7bcd01274ca9c413110586aa8e1622d8bcc15553.
- K2 Arkéa/Strateo/Geneva: `2026-12-22-K2-Arkea-Geneva-Requete-FR-EN.md` — latest substantive commit 5f6f168aa4a0b3beda3e82b66f7af889c24e277d, followed by settlement-relief correction.
- Keep the K1 and K2 evidence schedules separate. Do not mix the Luxembourg/Swissquote matter into either.

### New evidence recovered from Gmail in this session
- Strateo email of 4 Jan 2021 (thread/message 176cd42ef174497b), subject “New arrangements for your account/s”, with attachment `Welcome Letter_Saxo_EN.pdf`.
- Strateo email of 18 Feb 2021 (177b578486375f24), subject “IMPORTANT - New arrangements for your account/s”: states that absent a response by 22 March 2021 Strateo would assume agreement to transfer; gives 26 Feb 2021 eligibility deadline for untransferable securities/missing KYC; says client could notify non-transfer decision by 22 March and transfer assets to another bank. This is critical evidence; do not omit it or plead “no notice”.
- Strateo email of 19 Feb 2021 (177b9c41a9fc8906): says clients not contacted by email/phone about untransferable securities were not affected by that issue.
- Strateo email of 26 Feb 2021 (177ddd71d87d7915), with `2021_Pricing Letter_EN.pdf`.
- Strateo email of 4 Mar 2021 (177fcca8fd3cfc31), with `SAXO GTC EN.pdf`.
- Attachments were extracted in this session to /mnt/data: `Welcome Letter_Saxo_EN.pdf`, `2021_Pricing Letter_EN.pdf`, `SAXO GTC EN.pdf`. These are confidential case evidence; do not upload them to public GitHub. Include as K2 annexes in a private filing bundle.
- Saxo 15 Dec 2023 email Email:0006346876 is an automatic response stating that the mailbox will not handle the query and directing the user to the portal; it does not prove a substantive response.
- Gmail search for case reference SAX-3145821-L6B1K0 found a later 2026 thread containing forwards; the underlying 5 Nov 2021 original has not yet been isolated. Do not state its content until inspected.
- Ombudsman letter of 18 Apr 2024 (A-003258S) states that Saxo alleged notices, reduce-only restriction, termination and 14 Dec 2023 liquidation; it reports Saxo's claims about CHF 322.85 fees, CHF 73,000 gain and CHF 20,000 gain on 20 Dec 2023, and a CHF 500 settlement offer. The Ombudsman expressly said it did not investigate whether notices were actually provided. User rejected offer on 22 Apr 2024; file closed 6 May 2024. The accessible uploaded PDF is a combined 18 Apr letter; other opening/closing originals must be located in the user's archive.
- Do not plead that no notices were sent. The dispute is receipt, contractual/legal sufficiency, complete content, effective opportunity to opt out/transfer, delivery and actual access.
- Do not assert the user objected before 22 March 2021 unless a pre-deadline objection email/letter is found. The 2021 Strateo email expressly gave a 22 March opt-out deadline.

### Important corrections still required in the drafts
- K2 must plead the 18 Feb 2021 opt-out notice accurately: it is direct evidence against a categorical “no individual notice/no opportunity to object” case. Assess whether it gave a real, adequately informed and usable opportunity; establish whether the user sent any timely objection; if not, do not assert one.
- K2 must state that Strateo itself told clients it would assume agreement if no response by 22 March 2021. This is a material defence; address it directly rather than suppressing it.
- K1 and K2 must distinguish the 2016 Strateo account references 262668 / 261356 from 2019 trading account 137398; do not assert they are separate or identical without bank mapping.
- K1 should address the Ombudsman contradiction: Ombudsman letter repeats Saxo's position that first contact was 15 Dec 2023, while the user's records identify a 5 Nov 2021 support case. Retrieve/inspect the original 2021 case before explaining it.
- K1 minimum CHF 500,000 is a conservative provisional floor, not the exact unpaid balance; it excludes EUR/CHF subaccounts and historical securities. Do not describe it as a proved balance.
- K2 CHF 500,000 minimum is a conservative provisional floor below the documented 2019 securities value; counsel/court may still question Art. 85 CPC conditions and the actual value at transfer. It is not a damages calculation.

### Evidence bundle status
Files physically present in the working container this session:
- Saxo 2026 Portfolio Report PDF.
- Strateo 1 Oct 2019 statement PDF.
- Strateo 2018/2019 transaction history PDF.
- Combined SWQ-L correspondence PDF (contains 22/30 Dec 2016 Strateo email chain; verify/extract exact pages).
- Ombudsman 18 Apr 2024 PDF.
- Gmail-extracted Saxo/Strateo attachments listed above.
The signed 18 Nov 2016 address-change form as a standalone original, Ombudsman 13 Mar and 6 May 2024 originals, Dukascopy statements, and complete native Gmail .eml exports remain to be obtained/verified. Never claim these are attached if absent.

### Filing route and procedural guardrails
- K1 recipient: Friedensrichteramt Kloten + Flughafen. User's PrivaSphere screenshot confirms registered authority `friedensrichter@kloten.ch`; use registered eGov mode and QES, not ordinary email.
- K2 recipient: Justice de paix Genève, `jp@justice.ge.ch`, confirmed by user's PrivaSphere directory; use registered eGov mode and QES.
- K2 Geneva venue remains a legal risk because Strateo Geneva branch reportedly radiated in 2023. Art. 12 CPC / Lugano Convention Art. 5(5) need historical extract and claim-to-branch nexus. Art. 199(2)(a) CPC allows waiver of conciliation against foreign-domiciled Arkéa; deliberate choice required.
- Conciliation requests should state proposed settlement terms, not ask the conciliation authority to issue coercive merits orders.
- Do not say filing interrupted limitation unless competent authority received a procedurally valid request; no receipt is currently evidenced.
- Before signing, clear all remaining blanks and make a real PDF bundle with each exhibit physically attached and numbered. Public GitHub is for redacted working drafts only; do not upload IDs, full IBANs, bank statements, passport, or native email headers.
