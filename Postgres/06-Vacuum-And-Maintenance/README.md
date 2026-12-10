# Vacuum and maintenance (Postgres)

| I need to... | Script |
|---|---|
| Check autovacuum is keeping up, and find what's blocking it | `vacuum-health.sql` |
| Check how close each database is to transaction ID wraparound | `transaction-id-wraparound.sql` |
| Measure how bloated a specific table is | `table-bloat.sql` |

This is the area that's most different from SQL Server. Every UPDATE writes a new row version and leaves the old one behind, and DELETE only marks rows dead. Vacuum cleans up afterwards. When it can't keep up you get bloat, slower queries, and in the worst case a database that stops accepting writes to avoid transaction ID wraparound.

The things that most often stop vacuum working:

- A session left `idle in transaction` for hours.
- A replication slot nobody is consuming (a decommissioned replica or CDC tool).
- Autovacuum settings left at defaults on very large tables. 20% of a billion-row table is a lot of dead rows before anything happens.

`vacuum-health.sql` section 3 finds the first two.

## Backups

The scripts here don't cover backups because they're done outside SQL. `pg_dump` is fine for small databases and for moving data around, but it isn't a backup strategy for anything you care about. Use physical backups with WAL archiving so you can restore to a point in time: pgBackRest, Barman or WAL-G on self-managed servers, or the platform's own on RDS / Azure / Cloud SQL. Test a restore regularly.
