# Implementation Roadmap

Delivery plan for the Multi-College Online Assessment Platform, built against
`docs/SRS.md` and `docs/DATABASE.md`. Each phase ends in something runnable and
verifiable; a phase is not "done" because files exist, but because its gate passes.

Database credentials, dependency installs and any Git operation are excluded from every
phase until explicitly approved.

## Ground rules

1. Local only. No repository creation, cloning, or pushing at any point in this plan.
2. The SRS and DATABASE documents are authoritative. Deviations are recorded in
   `docs/SCHEMA-NOTES.md` before the code that depends on them is written.
3. No trainer role, table, route, screen, or endpoint — ever.
4. Secrets live in `.env` and never in source control or logs.
5. Tenant isolation and answer-key protection are enforced in the database *and* the API,
   and proven by tests that attempt to violate them.

## Phases

| Phase | Scope | Gate |
| --- | --- | --- |
| **P0** | Root workspace: `package.json`, `tsconfig.base.json`, ESLint flat config, Prettier, `.nvmrc`, `.gitignore`, `.env.example`, `README.md`, `infrastructure/` runbook and DB bootstrap, `docs/ROADMAP.md`, `docs/SCHEMA-NOTES.md` | Config files parse; inventory reviewed. No dependencies installed. |
| **P1** | Prisma schema in DATABASE.md §18 order, split into 8 reviewable migrations, plus raw-SQL migrations for `citext`, composite tenant foreign keys, the assignment `CHECK` and single-level trigger, append-only `audit_logs` triggers and grants. Seeds: 3 roles, question categories, one SUPER_ADMIN, demo colleges/departments/batches. | `migrate deploy` clean on a fresh database; seed idempotent; negative tenant-isolation tests fail as expected. |
| **P2** | NestJS skeleton: validated config module, Prisma module, global exception filter with one error envelope, request IDs, health endpoint, Swagger. | `GET /api/health` reports build and database status. |
| **P3** | Auth: `email_otp_tokens`, OTP request/verify with hashing and rate limits, JWT access + refresh, `auth_sessions` with hashed refresh tokens and revocation, RBAC guards for the three roles. | Login → refresh → logout cycle passes; expired, reused and revoked tokens are rejected. |
| **P4** | Tenancy and organization: colleges, verified domains, departments, batches, student profiles, `user_college_access`, admin user management, approval workflow. | An ADMIN of college A receives 404/403 for every college B resource — tested. |
| **P5** | Question bank: categories, topics, questions, immutable versions, options, coding test cases (visible + hidden), CSV/Excel bulk import with per-row error report. | Editing a used question creates a version instead of mutating live data; hidden data never leaves the API. |
| **P6** | Assessments: sections, question mapping with snapshots, assignments (single target level), publication modes and logs, configuration validation. | Unassigned students cannot see or start an assessment; misconfigured assessments cannot be published. |
| **P7** | Attempt engine: start/resume, overall server timer only, autosave, idempotent submit, configurable max attempts enforced transactionally. | A page refresh mid-attempt resumes with remaining time computed server-side; clock tampering gains nothing. |
| **P8** | Code execution: Judge0 adapter, `execution_jobs` / `execution_results`, drafts, submissions, ephemeral unscored custom-input runs, hidden test evaluation. | Student code runs out-of-process; no API response contains hidden inputs or expected outputs. |
| **P9** | Scoring and results: MCQ and coding scoring with configurable partial credit, `assessment_results`, per-question breakdowns, admin analytics, exports via `report_exports`. | A known answer set produces the exact expected score, partial credit included; re-running evaluation is idempotent. |
| **P10** | Frontend: Next.js App Router — auth screens, admin console (colleges, users, questions, assessments, results), student test UI with Monaco and timer, results views. | An ADMIN builds an assessment and a STUDENT completes it end-to-end. |
| **P11** | Hardening and acceptance: notifications, audit review screens, NFR pass (security, performance, accessibility), retention and backup procedures, MVP acceptance walkthrough. | Every SRS §10 acceptance criterion is ticked or has a logged caveat. |

## Phase dependencies

- P1 needs a working database role and database (`infrastructure/db/init-db.sql`).
- P3 needs Redis for rate limiting and queues.
- P8 needs a Judge0 endpoint (self-hosted or hosted) — see `infrastructure/README.md`.
- P10 needs the API surface from P3–P9 to exist.

## Traceability to SRS §9

The SRS lists ten delivery phases. This plan keeps the same order and adds two
engineering phases: P1 (schema before any endpoint) and P11 (explicit hardening and
acceptance) instead of leaving those implicit.

| SRS phase | This plan |
| --- | --- |
| 1 Repository, architecture, environments, skeletons | P0, P1, P2 |
| 2 Auth, OTP, roles, tenancy, authorization | P3, P4 |
| 3 Colleges, departments, batches, registration, import | P4, P5 |
| 4 Question bank, categories, versions | P5 |
| 5 Assessment creation, scheduling, assignment | P6 |
| 6 Student assessment UI, timer, autosave, submission | P7, P10 |
| 7 Coding editor, execution, sandbox, hidden tests | P8, P10 |
| 8 Scoring, results, publication | P9 |
| 9 Analytics, reports, notifications, audit | P9, P11 |
| 10 Security review, load testing, backup/restore, deployment | P11 (deployment deliberately out of scope — local only) |
