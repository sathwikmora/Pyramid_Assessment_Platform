# Infrastructure

Local development runbook. Everything here runs on this machine — no containers, no
cloud services.

## What is installed today

| Component | Status | Details |
| --- | --- | --- |
| PostgreSQL | **Installed and running** | 18.6, service `postgresql-x64-18`, listening on `localhost:5432`, `psql` on `PATH` |
| Redis | **Not installed** | Needed from P3 (rate limits, queues). `Memurai.MemuraiDeveloper` is the native Windows option |
| Judge0 | **Not installed** | Needed only for P8 (code execution). Its supported self-hosting is Docker-based |
| Docker | Not installed | Not required for P0–P7 or P9–P11 |

PostgreSQL was installed separately and is *not* managed by this repository. Do not
reinstall it, and do not change its cluster files unless a step below says to.

## Database bootstrap

One command creates the application role, both databases and the `citext` extension:

```bash
psql -U postgres -h localhost -v app_password='<your-app-password>' \
  -f infrastructure/db/init-db.sql
```

What it creates:

| Object | Purpose |
| --- | --- |
| role `pyramid_app` | The only role the application connects as. Owns both databases. |
| database `pyramid_db` | Application data. |
| database `pyramid_shadow` | Empty database Prisma Migrate uses to diff schema changes. Migrations fail without it. |
| extension `citext` | Case-insensitive text, used for verified college email domains. |

The script is idempotent: running it again only re-applies the password.

Then copy `.env.example` to `.env` and set the same password in `DATABASE_URL` and
`SHADOW_DATABASE_URL`:

```bash
npm run prepare:env
```

### Verify the connection

```bash
psql "postgresql://pyramid_app:<password>@localhost:5432/pyramid_db" -c "select current_user, current_database();"
```

Expected: `pyramid_app | pyramid_db`.

## Authentication model

The installed cluster uses `scram-sha-256` for `local`, `127.0.0.1/32` and `::1/128` in
`C:\Program Files\PostgreSQL\18\data\pg_hba.conf`. That is correct for this project and
**should not be relaxed to `trust`** — trust rules are how development databases end up
wide open. Pass the password on every connection (it lives in `.env`, which is git-ignored).

Editing `pg_hba.conf` requires restarting the service and administrator rights. We do not
need to.

## Backups during development

Prisma migrations are the source of truth for schema. If you want a throwaway snapshot
before an experimental migration:

```bash
pg_dump "postgresql://pyramid_app:<password>@localhost:5432/pyramid_db" -Fc -f pyramid_db.dump
pg_restore --clean --if-exists -d "postgresql://pyramid_app:<password>@localhost:5432/pyramid_db" pyramid_db.dump
```

`.dump` files are git-ignored.

## Redis (before P3)

Native install:

```bash
winget install Memurai.MemuraiDeveloper
```

Then confirm it answers on the default port:

```bash
redis-cli ping   # expect PONG
```

Do not use `Redis.Redis` from winget: that is the 2016 Microsoft port of Redis 3.0 and is
too old for modern clients and for streams.

## Judge0 (before P8)

Deferred decision. Two options when we get there:

1. **Self-hosted Judge0** — the officially supported deployment is `docker compose up`,
   which means installing Docker Desktop (WSL2 + virtualization).
2. **Hosted Judge0 API** — set `EXECUTION_DRIVER=judge0` with a remote `JUDGE0_BASE_URL`
   and `JUDGE0_AUTH_TOKEN`. No local containers; still fully local for project files.

Neither choice affects P0–P7. `EXECUTION_DRIVER` exists in `.env.example` so the
decision stays a configuration change rather than a code change.

## Ports

| Port | Service |
| --- | --- |
| 5432 | PostgreSQL |
| 6379 | Redis |
| 2358 | Judge0 API |
| 3001 | NestJS API |
| 3000 | Next.js frontend |
