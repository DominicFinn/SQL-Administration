# SQL Administration

My scripts for looking after SQL Server and PostgreSQL databases: finding out what's slow, what's blocking, what's big, what's missing and who has access.

They're grouped by the job you're trying to do, not by the system view they query. Every folder has a README with a "I need to... / use this" table, and every script starts with a header saying when to use it, how to read the output, and what version and permissions it needs.

- [SQL Server](SQL-Server/README.md)
- [PostgreSQL](Postgres/README.md)

## Quick reference

| I need to... | SQL Server | Postgres |
|---|---|---|
| See what's running right now | `SQL-Server/01-Activity/whats-running-now.sql` | `Postgres/01-Activity/whats-running-now.sql` |
| Find who is blocking whom | `SQL-Server/02-Blocking-And-Locks/blocking-chain.sql` | `Postgres/02-Blocking-And-Locks/blocking.sql` |
| See connections and idle open transactions | `SQL-Server/01-Activity/sessions-and-connections.sql` | `Postgres/01-Activity/connections.sql` |
| Find the most expensive queries | `SQL-Server/05-Query-Performance/query-store-top-queries.sql` | `Postgres/03-Query-Performance/top-queries.sql` |
| Work out where the server spends its time | `SQL-Server/04-Waits/wait-stats.sql` | `Postgres/01-Activity/whats-running-now.sql` (wait events) |
| Find missing indexes | `SQL-Server/06-Indexing/missing-indexes.sql` | `Postgres/03-Query-Performance/table-access-patterns.sql` |
| Find unused indexes | `SQL-Server/06-Indexing/unused-indexes.sql` | `Postgres/04-Indexing/unused-indexes.sql` |
| Find duplicate indexes | `SQL-Server/06-Indexing/duplicate-indexes.sql` | `Postgres/04-Indexing/duplicate-indexes.sql` |
| Check statistics and bloat | `SQL-Server/06-Indexing/statistics.sql` | `Postgres/06-Vacuum-And-Maintenance/vacuum-health.sql` |
| Find what's taking up space | `SQL-Server/07-Storage-And-IO/database-and-table-sizes.sql` | `Postgres/05-Storage/database-and-table-sizes.sql` |
| Check backups are happening | `SQL-Server/08-Maintenance/backup-history.sql` | See `Postgres/06-Vacuum-And-Maintenance/README.md` |
| Audit permissions | `SQL-Server/09-Security/who-has-what-permissions.sql` | `Postgres/07-Security/roles-and-privileges.sql` |
| See recent deadlocks | `SQL-Server/03-Deadlocks/deadlocks-from-system-health.sql` | Server log (see `Postgres/02-Blocking-And-Locks/README.md`) |

## Before you run anything

- Nearly everything is read-only. The handful of scripts that create something (an Extended Events session, a trigger, a table) say so at the top, and anything destructive is commented out.
- Several scripts read the plan cache, buffer pool or every index in a database. They're fine on most servers but can take a while on very big ones. The headers point out which.
- Cumulative statistics (waits, index usage, query stats) reset when the server restarts. Check how long they cover before drawing conclusions.

## Other tools worth having

SQL Server:

- Ola Hallengren's Maintenance Solution for backups, integrity checks and index maintenance: https://ola.hallengren.com
- `sp_WhoIsActive` for live activity: https://github.com/amachanic/sp_whoisactive
- Brent Ozar's First Responder Kit (`sp_Blitz` and friends): https://github.com/BrentOzarULTD/SQL-Server-First-Responder-Kit
- dbatools for PowerShell automation: https://dbatools.io

PostgreSQL:

- `pg_stat_statements` (bundled with Postgres): turn it on everywhere.
- pgBackRest for backups: https://pgbackrest.org
- `pg_repack` for removing bloat online: https://github.com/reorg/pg_repack
- explain.dalibo.com for reading query plans.
