# Schema Decisions and Deviations

Where `docs/SRS.md` and `docs/DATABASE.md` were silent, ambiguous, or mutually
inconsistent, the decision taken is recorded here. Everything below is approved for
implementation in P1 unless marked otherwise.

## Deviations from the source documents

| ID | Document says | We do | Reason |
| --- | --- | --- | --- |
| **PG18** | PostgreSQL 16 | PostgreSQL **18.6** (already installed locally) | Nothing in the design needs 16-only syntax; all required features exist in 18. Avoids a second cluster on the machine. Recorded as an environment deviation only. |

## Approved gap resolutions

| ID | Gap | Resolution |
| --- | --- | --- |
| **G1** | DATABASE.md has `email_otp_tokens` but no record of issued access/refresh sessions, so FR-01.5 (logout, token revocation) has nowhere to live. | Add `auth_sessions`: id, user_id, refresh_token_hash, issued_at, expires_at, revoked_at, revoked_reason, ip, user_agent. Revocation is a row update, never a delete. |
| **G2** | SRS allows assessments with sections used only for organization; DATABASE.md implies every assessment has at least one. | **User ruling: every assessment has ≥1 section.** No auto-created "Default" section. The create/update API rejects an assessment with zero sections; the admin UI requires one. |
| **G3** | Nothing prevented the same question version being added twice to one assessment. | `UNIQUE (assessment_id, question_version_id)` on `assessment_questions` (via the parent section's assessment). |
| **G4** | An assessment could be assigned to a college, a batch *and* students at once, with conflicting availability windows and no precedence rule — the effective window would depend on row order. | **User ruling: one target level per assessment.** All `assessment_assignments` rows for an assessment share the same `target_type`. A student belongs to exactly one batch and one college, so at most one row can match them — no precedence needed. Enforced by a `BEFORE INSERT/UPDATE` trigger, since a `CHECK` cannot inspect other rows. Multiple rows of the *same* level are allowed (e.g. two batches). |
| **G5** | Multi-select MCQ answers have no storage model, and partial credit is unspecified. | Add `student_answer_options(attempt_id, assessment_question_id, question_option_id)`. Partial credit is a per-question setting, default proportional to the number of correctly selected options; negative marking applies per SRS scoring rules. |
| **G6** | SRS requires downloadable reports; there is no table for export jobs. | Add `report_exports`: requester, report type, filter payload, status, storage key, row count, expires_at, error. |
| **G7** | SRS requires global platform settings but no table holds them. | Add `platform_settings` (key, value jsonb, updated_by, updated_at) with seeded defaults for OTP policy, retention, and limits. |
| **G8** | Same as G6 for the student/result export path. | Single `report_exports` table covers both admin and result exports. |
| **G9** | `questions.current_version_id` and `question_versions.question_id` are mutually dependent, so one cannot be a plain immediate foreign key. | `current_version_id` is `DEFERRABLE INITIALLY DEFERRED`; version rows are inserted in the same transaction. |
| **G10** | FR-15.3 requires audit logs protected from modification. | Append-only enforcement: `BEFORE UPDATE OR DELETE` trigger raising an exception on `audit_logs`, plus `REVOKE UPDATE, DELETE` from the application role. |
| **G11** | A student's email must map to exactly one college, but `college_domains` is only unique per college. | Global `UNIQUE (domain)` on `college_domains` (stored as `citext`). |
| **G12** | Not applicable — withdrawn during review. | — |
| **G13** | Cross-tenant composite foreign keys need a unique key on the parent. | Add `UNIQUE (id, college_id)` on `colleges`, `departments`, `batches`, so children can reference `(parent_id, college_id)` and the database itself rejects cross-college links. |
| **G14** | The same test case could be evaluated twice per job. | `UNIQUE (execution_job_id, test_case_id)` on `execution_results`. |
| **G15** | FR-09.3 lets students run code against custom input, but the schema only models judged test cases; reusing `coding_submissions` would pollute scoring. | Ephemeral trial runs: `execution_jobs` rows with `is_trial = true`, no test case, output returned and discarded; never scored, never counted as an attempt, excluded from results and analytics. |
| **G16** | Email comparisons are case-sensitive as written. | `CREATE EXTENSION IF NOT EXISTS citext`; `users.email` and `college_domains.domain` use `CITEXT`. |

## Provisional decisions to revisit

| Topic | Current stance | Revisit in |
| --- | --- | --- |
| Redis | Not installed. Native Memurai Developer when queues land. | P3 |
| Judge0 | Driver is configuration (`EXECUTION_DRIVER`), so self-hosted Docker vs hosted API is deferrable. | P8 |
| Email | `MAIL_DRIVER=console` in development: messages are written to `storage/mail/` and nothing is sent. | P3 |
| Storage | `STORAGE_DRIVER=local` in development; S3-compatible settings already present in `.env.example`. | P5 |
| RLS | DATABASE.md §13 calls Row-Level Security "defense in depth, may". Not implemented initially; API + composite FK isolation first. | P11 |
| Manual score adjustment | FR-11.7 says "if implemented". Deferred; if added, it requires authorization, reason and audit record. | P9 |

## Invariants that the P1 migrations must enforce

1. Every tenant-owned table has a college ownership path, and children reference parents
   with composite `(id, college_id)` foreign keys where the design allows it.
2. All timestamps are `TIMESTAMPTZ` and written in UTC; no `timestamp` without time zone.
3. All marks and scores are `NUMERIC`, never floating point.
4. Attempt, submission and scoring writes are transactional and idempotent.
5. `checks`: `duration_seconds > 0`, `max_attempts > 0`, `ends_at > starts_at` when both
   are set, exactly one assignment target populated and matching `target_type`.
6. Published or attempted question versions are immutable; edits insert a new version.
7. Hidden test cases and answer keys are not reachable from any student-facing query
   path, including joins through snapshots.
