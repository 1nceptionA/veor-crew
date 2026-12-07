# Veor Crew: candidates and workers of a staffing agency in one place

A working system for agencies that hire workers from abroad. Candidates apply through a Telegram bot in their own language, a website form or plain e-mail; AI reads their CVs; managers work from one shared base, from the first message to the first day at work and on, through the worker's documents and their expiry dates.

**Product page:** [veorcrew.com](https://veorcrew.com/?from=github): what it does, how the data is kept, questions and answers.

**Live demo:** [app.veorcrew.com](https://app.veorcrew.com/?from=github) → "See the demo". No sign-up, you enter as the owner of a demo agency that is rebuilt every night.

**Video, 2.5 minutes:** [the whole path from a vacancy post to a worker's documents](https://youtu.be/lukx6nluPR8).

> All people, companies and phone numbers in the demo are fictional.

## In 30 seconds

- **For whom:** small staffing agencies that hire workers from abroad and today run on Excel and messengers.
- **What it does:** collects applications from a Telegram bot in 5 languages, a website form and e-mail; AI reads CVs; managers move people from first message to first day at work, then track workers' documents and get reminded before they expire.
- **AI helps, people decide:** the AI never rejects or ranks anyone (GDPR Art. 22, EU AI Act).
- **Data protection by design:** agencies isolated by the database, minimum data, full history, EU hosting, nightly restore-tested backups.
- **Built by one person** in about a month, alongside a full-time job.

![Today: who is waiting, what is late, which documents run out](docs/screenshots/01-today.png)

## What it does

<details>
<summary>Everything it does</summary>

**For candidates**
- Apply from a vacancy post in a Telegram channel with one tap. The questionnaire comes in **English, Russian, Polish, Ukrainian or Romanian**.
- Send a CV as PDF, Word or just a photo of a paper CV.
- No Telegram? Apply through the agency's **website form**: one page in five languages, phone or e-mail, a CV as a file or a photo, the job list follows the open vacancies, a link can open it with one vacancy already chosen, and it can sit right inside the agency's own site. Or simply **e-mail a CV**: the agency forwards its jobs mailbox to its own address in the system, and every letter becomes an application, the CV from the attachment included, replies joining the same conversation.
- Delete their data at any time with `/delete`.

**For managers**
- **Today**: one page for the morning. New applications (the late ones first), CVs a client has not answered, people stuck at a stage longer than the agency allows, documents that run out, open vacancies and how full they are. The owner also sees the team's results there.
- **Inbox**: every new application in one queue, with keyboard shortcuts, undo and a reply deadline.
- **AI CV reading**: work history with dates, languages with levels, driving licence, education, certificates. The code, not the AI, computes years of experience. Real contradictions between the form and the CV are flagged.
- **Vacancy pipeline**: Review → Interview → Offered to client → Approved → Documents signed → Started work.
- **Stages the agency's way**: the owner renames pipeline stages (EN/RU), hides the few optional ones and adds a checklist per stage; names are only labels, so every stage keeps its function, and the database refuses anything that would break the flow (hiding a required stage or one with people in it).
- **Find candidates for a vacancy**: the vacancy's requirements (citizenship, languages, driving licence, field of experience) filter the base, people in reserve come first, then by experience; each requirement can be switched off, and one click offers a person for the vacancy. Plain filters and ordering, no AI score.
- **What next**: the card says in one line what the manager does now ("Ask the client and mark the outcome: the CV at Westerkas has no answer for 5 days") with a button that leads there, and after each action a message offers the way to where the person is now.
- **Workers and their documents**: when a person starts work, the same card becomes a worker: client, place, the person responsible, documents by type with expiry dates and earlier versions. The system reminds 60, 30 and 7 days before a document runs out; restricted document types are visible only to those the owner allows. A person who starts work is taken off every other vacancy by the database itself, and CVs still waiting at other clients are marked as withdrawn.
- **Candidate card**: notes with earlier versions, a full "who changed what and when" history, manual corrections that a repeat application never overwrites.
- **Base**: quick views (needs attention, possible duplicates, no one responsible, storage ended) with counts, sorting both ways, search by name, phone or CV text, a dozen filters (citizenship, language and level, experience, licence, car, vacancy, source, manager, dates), and **search in plain words**: *"Baltic people who speak Russian and have a driving licence"*.
- **Import and export**: bring an existing base from Excel or CSV (columns are recognised; before importing, the file is compared with the base and the owner decides per field where the file is right; people already in the base are not duplicated; personal codes and addresses are never imported) and export any filtered list to CSV for Excel (the owner decides who may export; every import and export is logged).
- **Archive and the agency's own files**: an "Archive" stage takes people out of the working lists without deleting anything (a new application brings them back); a full export gives the owner everyone in the base as a table plus every CV, photo and client PDF in one ZIP, one folder per person, linked by a column in the table.
- **Possible duplicates** (same e-mail or name) and merging two cards without losing notes, files or applications.
- **Vacancy posts**: the AI writes the post in five languages; one click publishes it to the agency's Telegram channel with an "Apply" button.
- **CV for a client**: the AI drafts an English profile, the manager edits it, and the PDF carries the agency's logo and contacts instead of the candidate's. The surname can be shortened to an initial ("Tomas K.").
- **Team and channels**: the owner invites people with a link (a messenger preview cannot use it up), sets roles, switches off someone who left (access ends at once) and can remove them for good (the name stays in the history); a Channels block shows when each channel last brought an application and which CVs could not be read.
- **Clients**: employers with contacts, their vacancies, and which candidates were offered to them with what result.
- **E-mail sorting and replies**: letters that are not job applications go to Spam (a manager can restore them or delete them; spam older than 30 days, or the agency's own choice, goes by itself) and never join a person's card; several people writing from one address (a foreman sending his workers' CVs) become separate people marked as possible duplicates; questions are marked, and a ready first answer with the open jobs, in the candidate's language, is sent by the system in the agency's name (or opened in Gmail); the answer comes back into the same application.
- **Retention that asks first**: automatic deletion is off by default; switched on, the bot asks people before their storage period ends, deletes only after a grace period without consent, never touches people in work, and a manager can record consent given by phone; both periods are configurable with a 7-day minimum enforced by the database, and a safety limit stops any night that would delete more than usual until the owner allows it.
- **E-mail to clients with the PDF attached**: one button in the card sends the profile from the system in the agency's name; the client's answer and a copy of the letter go to the agency's own mailbox. The recipient is always the client's e-mail from the client card, and the offer is recorded only if the letter really went out. An agency that prefers its own mailbox can route it through its own automation (n8n, Make, Zapier).
- **Personal data on request (GDPR)**: a readable PDF of everything stored about a person, in their language (6 languages), plus the same data as JSON for another system; every download is logged.
- **Morning summary by e-mail** at 8:00 in the agency's time zone, to everyone who switched it on for themselves: new applications, who is waiting too long for an answer, reminders, and how full each vacancy is.

</details>

<table>
  <tr>
    <td><img src="docs/screenshots/02-inbox.png" alt="Inbox: a new application with what the AI read from the CV"></td>
    <td><img src="docs/screenshots/03-pipeline.png" alt="Vacancy pipeline"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/04-candidate-card.png" alt="A person's card: what to do next, stage, notes and history"></td>
    <td><img src="docs/screenshots/06-worker-documents.png" alt="A worker: assignment and documents with expiry dates"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/05-workers.png" alt="Workers: whose documents run out"></td>
    <td><img src="docs/screenshots/08-search-in-plain-words.png" alt="Search in plain words"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/09-clients.png" alt="A client: vacancies and offered candidates with outcomes"></td>
    <td><img src="docs/screenshots/10-team-analytics.png" alt="Team and analytics, for the owner"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/11-settings.png" alt="Settings"></td>
    <td><img src="docs/screenshots/12-dark-theme.png" alt="Dark theme"></td>
  </tr>
</table>

On a phone the cabinet is the same system, not a cut-down copy. The last picture is the CV a client receives:

<table>
  <tr>
    <td><img src="docs/screenshots/13-phone-today.png" alt="Phone: Today" width="260"></td>
    <td><img src="docs/screenshots/14-phone-inbox.png" alt="Phone: Inbox" width="260"></td>
    <td><img src="docs/screenshots/15-phone-card.png" alt="Phone: a person's card" width="260"></td>
    <td><img src="docs/screenshots/16-client-cv-pdf.png" alt="The CV a client receives" width="260"></td>
  </tr>
</table>

## How the AI is used, and where it stops

The AI is a helper, never a decision maker. In EU hiring this matters: automated rejection of people is restricted (GDPR Art. 22), and AI used for recruitment counts as high-risk under the EU AI Act.

| Task | What the AI gets | What it never does |
|---|---|---|
| Reading a CV | the file and the form answers, **without name and phone** | reject, rank or score a candidate: it only flags, a manager decides |
| Search in plain words | **only the manager's query**, no candidate data | pick people: it turns words into filters, the database finds the people |
| Sorting e-mails | subject and text, **with addresses and phone numbers hidden** | reject a person: a letter it thinks is not an application goes to Spam, where a manager can restore it |
| Vacancy post | the vacancy facts | invent pay, housing or requirements |
| CV for a client | work history, languages, education | see contacts, address or personal code; send anything without a manager |

The AI output is validated before use: unknown values are dropped, and parts of a search about age, gender, religion, ethnicity or health are left out.

## Data protection by design

- **Agencies are isolated by the database itself** (Postgres Row Level Security). One manager can never see another agency's people, whatever the app does. An isolation test checks 75 rules, and another one compares every row of the other agencies before and after the nightly rebuild of the public demo.
- **Minimum data from applicants.** Date of birth, personal code and address can be stored only after a candidate is approved. The database enforces it.
- **Retention without surprises.** When the agreed storage period ends, the candidate is marked; a manager asks them in Telegram whether to stay ("Yes" renews consent, "No" deletes the data) or deletes the data. Automatic deletion is an option per agency.
- **History that cannot be rewritten.** Every change is logged by the database: who, when, what. Personal values are logged only as "changed", so deletion stays real.
- **Secrets stay on the server.** Bot tokens live in Supabase Vault, the AI key in a function secret. The browser only has the public key.
- **EU hosting** (Supabase, Frankfurt).

## Architecture

```mermaid
flowchart LR
  C[Candidate] -- Telegram --> TG[Telegram]
  TG -- webhook with secret --> BOT[Edge Function: telegram-bot]
  BOT -- token --> V[(Vault)]
  BOT -- CV --> AI[Claude API]
  BOT --> DB[(Postgres + RLS)]
  BOT --> ST[(Storage: CVs)]
  M[Manager] --> WEB[Cabinet: React on Vercel]
  WEB -- public key + login --> DB
  WEB --> FN[Edge Functions: vacancy-post, base-search, client-cv, client-mail, retention]
  FN --> AI
  FN --> DB
  CRON[pg_cron: nightly retention, hourly morning summary] --> FN
  CRON --> IN
  FORM[Website form page] -- public form address --> IN[Edge Function: intake]
  GM[Agency mailbox] -- forwarding --> RS[Resend: in.veorcrew.com]
  RS -- signed webhook --> IN
  N8N[Any automation: n8n, Make, Zapier] -- agency key --> IN
  IN --> DB
  IN -- morning summary --> MAIL[Resend: e-mail]
  FN -- letters to clients --> MAIL
  IN -- CV --> BOT
```

- **One bot function serves every agency.** Telegram sends a secret header with each update; the header tells which agency it is, and the agency's token is read from Vault.
- **Rules live in the database**, not in the app: access (RLS), the audit log, "no employment details before approval", "manual corrections win over a repeat form". They hold for any client, including direct API calls.
- **Other channels come through one door.** The `intake` function takes applications from any automation tool, e.g. n8n, Make or Zapier, with the agency's own key, and applies the same rules as the bot: duplicates by phone or e-mail, "never overwrite what a person or a manager entered", one application per e-mail even if it is sent twice, and the same AI CV reading.
- **The website form is a public page of the cabinet** (`#/apply/<form address>`). The address is not a secret: it can only show the open vacancies and send an application, never read anything. Robots are stopped by a hidden field and a minimum filling time, and each network address may send at most 5 applications an hour (kept only as a daily-changing hash, cleared after a day). The owner can close the form or give it a new address.
- **Agency mail comes in by forwarding, not by a mailbox login.** Each agency has its own receiving address (`<key>@in.veorcrew.com`); its Gmail or any other mail forwards there. Resend receives the letter and calls `intake` with a signed webhook (checked, and refused if older than 5 minutes); the letter and its files are then read from Resend's API. The address decides the agency. Gmail's "confirm forwarding" link (only a Google settings address is kept) becomes a button in the owner's Settings. Robots, mailing lists and auto-replies (seen in the headers) go to Spam without the AI; other letters are sorted by the AI as before. A reply joins the first letter's application through the `References` header (a letter sent from the cabinet names its application there), and the same letter delivered twice is still one application.
- **E-mail goes out from the system** through Resend: the morning summary and letters to clients. No separate server and no mailbox login are needed; `intake` stays open for any automation an agency wants to connect.
- **The cabinet never holds a secret.** Anything that needs a token or the AI key goes through an Edge Function, which checks the manager's login and reads data with the manager's own rights.

## Backups

Every night a GitHub Actions job ([`examples/backup`](examples/backup)) copies the database and the
files, **restores the copy into a fresh Postgres without network** (all migrations, then the night's data) and compares
the row counts with the live database, then encrypts it with [age](https://age-encryption.org) and uploads it to
Backblaze B2 with a write-only key, kept 30 days. It reads as `backup_reader`, a role that can only read (migration 42; logins and the file list through read-only views, migration 43);
the main database password never leaves Supabase, and only the owner's offline key can open a copy. A missing or
failed night alerts by e-mail and Telegram (Healthchecks.io). Restoring is written down step by step.

## Tech stack

Supabase (Postgres, Row Level Security, Auth, Storage, Edge Functions on Deno, Vault, pg_cron) · Telegram Bot API · Resend · Claude API (tool use for structured output) · React 19, TypeScript, Vite, Tailwind CSS · pdf-lib · Vercel

## About this repository

The product's source code is private: Veor Crew is a product I am taking to agencies, not an open project. This repository is its shop window. It holds this description, the screenshots and a few files and excerpts from the product, so the way it is built can be judged:

| File | What it shows |
|---|---|
| [`examples/principles/01_agency_isolation.sql`](examples/principles/01_agency_isolation.sql) | Excerpt: how agencies are kept apart by the database itself (Row Level Security), whatever the app or an API call asks for. |
| [`examples/principles/02_employment_details_after_approval.sql`](examples/principles/02_employment_details_after_approval.sql) | Excerpt: data minimisation enforced by the database, not by the app. |
| [`examples/principles/03_ai_search_boundaries.ts`](examples/principles/03_ai_search_boundaries.ts) | Excerpt: search in plain words, with the AI kept to turning words into filters and never seeing candidate data. |
| [`examples/database/started_closes_other_applications.sql`](examples/database/started_closes_other_applications.sql) | A business rule kept in the database, not in the app: a person who starts work is taken off every other vacancy, and the history records it as done by the system. |
| [`examples/database/demo_isolation_test.sql`](examples/database/demo_isolation_test.sql) | A test that fingerprints every row of the other agencies before and after the nightly rebuild of the public demo and requires them to be identical. |
| [`examples/cabinet/NextStep.tsx`](examples/cabinet/NextStep.tsx) | The "What next" hint in a person's card (React + TypeScript): one sentence per stage, coloured by state, with a button that leads there. |
| [`examples/cabinet/FilePick.tsx`](examples/cabinet/FilePick.tsx) | A small part of the design system: a file field in the cabinet's own look and language. |
| [`examples/backup/backup.sh`](examples/backup/backup.sh), [`nightly-backup.yml`](examples/backup/nightly-backup.yml) | The nightly backup: copy, restore check without network, encryption, upload. |

The whole product today: 55 database migrations, 9 server functions, a React cabinet, 19 SQL test files and about 35 browser scenarios that run before every change reaches the live system. I am glad to walk through the full code on a call.

## What's next

- The first pilot with a real agency, on its own data.
- Import of people who already work for the agency, with their documents and expiry dates (the candidate base can already be imported from Excel or CSV).
- Employment contracts filled in from the agency's own Word template.
- The public demo moved to a project of its own, fully apart from working agencies.

## Status

Everything above works live, on the public demo and on a private test agency. Built in about a month by one person, alongside a full-time job, with an AI coding assistant.

---

Built by Artjom Atrostsik · [LinkedIn](https://www.linkedin.com/in/artjom-atrostsik). All rights reserved, see [LICENSE](LICENSE): the code is shared as a portfolio piece, for reading.
