# Multi-College Online Assessment Platform

A centrally managed platform for running campus-placement assessments across multiple
colleges with strict data isolation between them. Administrators manage colleges, students,
question banks and assessments; students take MCQ, coding, or mixed assessments in the
browser under a server-controlled timer.

Built incrementally from `docs/SRS.md` and `docs/DATABASE.md`. Both documents are the
authoritative source of requirements; where this repository deviates, the deviation is
recorded in `docs/SCHEMA-NOTES.md`.

## Status

**Phase P0 (foundations) complete. No application code exists yet.**
See `docs/ROADMAP.md` for the phase plan and what each phase delivers.

## Scope

In scope: multi-college tenancy, email-OTP authentication, student registration and
approval, departments and batches, CSV/Excel bulk import, question bank with versioning,
MCQ and coding questions, assessment authoring and assignment, server-authoritative
attempts with autosave and resume, isolated code execution with hidden test cases,
automatic scoring, configurable result publication, analytics, exports, notifications
and audit logging.

**Explicitly out of scope:** there is no trainer role and no trainer-related module,
screen, route, or endpoint anywhere in this system.

## Roles

| Role | Summary |
| --- | --- |
| `SUPER_ADMIN` | Platform-level: colleges, verified email domains, admin accounts, global settings, platform-wide audit. |
| `ADMIN` | College/organization scoped: departments, batches, students, import, questions, assessments, monitoring, results, exports. |
| `STUDENT` | Registers with an approved college email domain, verifies by OTP, takes assigned assessments, views published results. |

## Technology

| Layer | Technology |
| --- | --- |
| Frontend | Next.js, React, TypeScript, Tailwind CSS, shadcn/ui, Monaco Editor |
| Backend | NestJS, TypeScript |
| Database | PostgreSQL 18 (locally installed; the SRS assumed 16 — see `docs/SCHEMA-NOTES.md`) |
| ORM / migrations | Prisma |
| Auth | Email OTP with hashed tokens, JWT access + refresh, session revocation |
| Queue / cache | Redis with BullMQ |
| Code execution | Judge0 (separate service; student code never runs in the API process) |
| Storage | Local disk in development, S3-compatible in deployed environments |

## Repository layout

```
pyramid/
├── backend/                    NestJS API (populated from P2)
├── frontend/                   Next.js app (populated from P10)
├── docs/
│   ├── SRS.md                  Requirements (provided)
│   ├── DATABASE.md             Database design (provided)
│   ├── ROADMAP.md              Phase plan and delivery gates
│   └── SCHEMA-NOTES.md         Recorded design decisions and deviations
├── infrastructure/
│   ├── README.md               Local environment runbook
│   └── db/init-db.sql          Creates the app role, databases and citext extension
├── .env.example                Every environment variable, no real secrets
├── .nvmrc                      Node major version (24)
├── eslint.config.mjs           Flat ESLint config (TypeScript)
├── tsconfig.base.json          Shared strict TypeScript baseline
├── package.json                Root tooling manifest
└── README.md
```

## Prerequisites

| Requirement | Version | Notes |
| --- | --- | --- |
| Node.js | 24.x | `.nvmrc` pins it; `npm` 10+ |
| PostgreSQL | 18.x | Installed locally, service `postgresql-x64-18`, port 5432 |
| Redis | 7-compatible | Memurai Developer is the native Windows option; required from P3 |
| Judge0 | latest | Only for P8 code execution |

## Getting started

```bash
# 1. Create the local database role and databases (asks for the postgres password)
psql -U postgres -h localhost -v app_password='<your-app-password>' \
  -f infrastructure/db/init-db.sql

# 2. Create your local environment file and fill in the same password
npm run prepare:env

# 3. Install tooling and app dependencies (from P2 onward)
npm install
```

Detailed local setup, including the revision of `pg_hba.conf`, is in `infrastructure/README.md`.

## Documentation

- `docs/SRS.md` — functional and non-functional requirements, MVP acceptance criteria
- `docs/DATABASE.md` — tables, constraints, tenant isolation and snapshot security rules
- `docs/ROADMAP.md` — the phase-by-phase delivery plan
- `docs/SCHEMA-NOTES.md` — decisions taken where the source documents were silent or ambiguous

## Security invariants

These are non-negotiable and apply to every phase:

1. Tenant access is derived from the authenticated server-side identity, never from a
   client-supplied `college_id`.
2. Student-submitted code never executes in the NestJS process.
3. Hidden test cases, expected outputs and answer keys are never returned by
   student-facing APIs.
4. OTPs, refresh tokens and credentials are stored as hashes.
5. Secrets live in `.env` only and are never committed or logged.
6. Both the database and the API enforce isolation; tests must attempt cross-tenant
   access and expect failure.
