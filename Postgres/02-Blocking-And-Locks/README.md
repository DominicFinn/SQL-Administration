# Blocking and locks (Postgres)

| I need to... | Script |
|---|---|
| Find out what is blocking what | `blocking.sql` |
| See which tables are locked and in what mode | `locks-by-table.sql` |

Readers and writers don't block each other in PostgreSQL (MVCC), so blocking is nearly always writers waiting on writers, or DDL. The DDL case catches people out: `ALTER TABLE` waits for an `ACCESS EXCLUSIVE` lock, and every query that arrives after it queues up behind it. Always set `lock_timeout` in migration scripts.

Deadlocks are detected after `deadlock_timeout` (1 second by default) and logged to the server log with both queries. There's no system view of past deadlocks; `pg_stat_database.deadlocks` gives a count per database.
