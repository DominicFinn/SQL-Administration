# PostgreSQL

Scripts are grouped by the job you're trying to do. Each folder has a README saying which script to use for what, and each script has a header covering when to use it and how to read the output.

They target PostgreSQL 13 or later and work on managed services (RDS, Aurora, Azure Database for PostgreSQL, Cloud SQL). Older versions mostly work, apart from where a script says otherwise. Everything is read-only unless a commented-out line says otherwise.

Most scripts need to see other sessions' activity. Run them as a superuser or a role that's a member of `pg_monitor`:

```sql
GRANT pg_monitor TO your_admin_role;
```

## Something is slow right now

1. `01-Activity/whats-running-now.sql`: what's running and what it's waiting on.
2. `02-Blocking-And-Locks/blocking.sql`: if anything is waiting on a `Lock`.
3. `01-Activity/connections.sql`: running out of connections, or sessions idle in a transaction.

## It's been slow for a while

1. `03-Query-Performance/top-queries.sql`: which queries take the most time (needs `pg_stat_statements`).
2. `03-Query-Performance/table-access-patterns.sql`: cache hit ratio, and big tables being sequentially scanned.
3. `06-Vacuum-And-Maintenance/vacuum-health.sql`: bloat and autovacuum falling behind.
4. `04-Indexing/index-health.sql`: foreign keys with no index and invalid indexes.

## I've just inherited this database

1. `06-Vacuum-And-Maintenance/transaction-id-wraparound.sql`: make sure it isn't about to stop.
2. `08-Replication/replication-health.sql`: abandoned replication slots.
3. `07-Security/roles-and-privileges.sql`: who is superuser.
4. `05-Storage/database-and-table-sizes.sql`: what's big.
5. Check backups are physical backups with WAL archiving, not just `pg_dump` (see `06-Vacuum-And-Maintenance/README.md`).

## Folders

| Folder | For |
|---|---|
| `01-Activity` | What's running, connections, idle transactions |
| `02-Blocking-And-Locks` | Who's blocking whom, lock modes |
| `03-Query-Performance` | `pg_stat_statements`, cache hit ratio, seq scans, reading plans |
| `04-Indexing` | Unused, duplicate and invalid indexes, missing foreign key indexes |
| `05-Storage` | Database, table, index and column sizes |
| `06-Vacuum-And-Maintenance` | Dead rows, autovacuum, wraparound, bloat, backups |
| `07-Security` | Roles, membership and privileges |
| `08-Replication` | Replica lag and replication slots |
