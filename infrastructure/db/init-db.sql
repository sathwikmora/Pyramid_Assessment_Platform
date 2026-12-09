-- ===========================================================================
-- Local development bootstrap for the Multi-College Online Assessment Platform.
--
-- Run as a superuser, passing the application password as a psql variable:
--
--   psql -U postgres -h localhost -v app_password='<your-app-password>' \
--     -f infrastructure/db/init-db.sql
--
-- Safe to run repeatedly: every statement is guarded by an existence check.
-- It creates:
--   * role      pyramid_app            (LOGIN, owns both databases)
--   * database  pyramid_db             (application data)
--   * database  pyramid_shadow         (required by `prisma migrate dev` for diffing)
--   * extension citext                 (case-insensitive email domains, per G16)
-- ===========================================================================

\set ON_ERROR_STOP on

-- Fail early and loudly if the password variable was not supplied.
\if :{?app_password}
\else
  \echo 'Refusing to run: supply -v app_password=<password>.'
  \quit 1
\endif

-- An empty or placeholder password is treated as a mistake, not a default.
SELECT (:'app_password' <> '' AND :'app_password' <> 'CHANGE_ME') AS app_password_usable
\gset
\if :app_password_usable
\else
  \echo 'Refusing to run: app_password is empty or still CHANGE_ME.'
  \quit 1
\endif

-- ---------------------------------------------------------------------------
-- 1. Application role
-- ---------------------------------------------------------------------------
SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', 'pyramid_app', :'app_password')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'pyramid_app')
\gexec

-- Keep the password in sync when the role already exists.
SELECT format('ALTER ROLE %I WITH LOGIN PASSWORD %L', 'pyramid_app', :'app_password')
WHERE EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'pyramid_app')
\gexec

-- ---------------------------------------------------------------------------
-- 2. Databases
--    CREATE DATABASE cannot run inside a transaction block, so each is emitted
--    through \gexec and executed on its own.
-- ---------------------------------------------------------------------------
SELECT format('CREATE DATABASE %I OWNER %I', db_name, 'pyramid_app')
FROM (VALUES ('pyramid_db'), ('pyramid_shadow')) AS t(db_name)
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = db_name)
\gexec

-- ---------------------------------------------------------------------------
-- 3. Extensions
--    citext is a trusted extension, so the database owner can create it. We do
--    it here as well so a fresh clone works before the first migration runs;
--    the migration also uses IF NOT EXISTS.
-- ---------------------------------------------------------------------------
\connect pyramid_db
CREATE EXTENSION IF NOT EXISTS citext;
ALTER SCHEMA public OWNER TO pyramid_app;

\connect pyramid_shadow
CREATE EXTENSION IF NOT EXISTS citext;
ALTER SCHEMA public OWNER TO pyramid_app;

-- ---------------------------------------------------------------------------
-- 4. Report what exists now
-- ---------------------------------------------------------------------------
\connect pyramid_db
SELECT current_database() AS database,
       (SELECT rolsuper FROM pg_roles WHERE rolname = current_user) AS is_superuser,
       (SELECT extversion FROM pg_extension WHERE extname = 'citext') AS citext_version;
