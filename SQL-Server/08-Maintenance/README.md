# Maintenance (SQL Server)

| I need to... | Script |
|---|---|
| Set up backups, integrity checks and index maintenance | Ola Hallengren's Maintenance Solution, see below |
| Example calls for Ola's procedures | `ola-hallengren-examples.sql` |
| Check when each database was last backed up | `backup-history.sql` |
| Check a database for corruption, or repair a dev copy | `integrity-check.sql` |

## Ola Hallengren's Maintenance Solution

This repo used to carry a copy of Ola's scripts. They were about ten years out of date, so I've removed them. Always get the current version from the source:

- Site and docs: https://ola.hallengren.com
- Download: https://ola.hallengren.com/scripts/MaintenanceSolution.sql
- GitHub: https://github.com/olahallengren/sql-server-maintenance-solution

`MaintenanceSolution.sql` installs everything into a database you choose (`master` by default, or a dedicated DBA database, which is tidier) and can create the SQL Agent jobs for you:

- `DatabaseBackup`: full, differential and log backups with cleanup.
- `DatabaseIntegrityCheck`: `DBCC CHECKDB` on a schedule.
- `IndexOptimize`: rebuilds or reorganises indexes by fragmentation and updates statistics.
- `CommandLog`: a table logging every command run, with duration and errors.

A typical schedule: full backups weekly or nightly, log backups every 5 to 15 minutes for FULL recovery databases, integrity checks weekly, `IndexOptimize` weekly (or nightly with statistics only).

The other free tool worth knowing is Brent Ozar's First Responder Kit (`sp_Blitz`, `sp_BlitzFirst`, `sp_BlitzIndex`, `sp_BlitzCache`): https://github.com/BrentOzarULTD/SQL-Server-First-Responder-Kit. `sp_Blitz` is a good health check on a server you've just inherited.
