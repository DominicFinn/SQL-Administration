/*
  Locks held on tables in the current database

  Use this when: you want to see what's locked and in what mode, for example
  while a migration or a big batch job runs.

  Lock modes from weakest to strongest, roughly:
    AccessShareLock          SELECT. Only conflicts with AccessExclusive.
    RowShareLock             SELECT ... FOR UPDATE / FOR SHARE.
    RowExclusiveLock         INSERT, UPDATE, DELETE.
    ShareUpdateExclusiveLock VACUUM, ANALYZE, CREATE INDEX CONCURRENTLY.
    ShareLock                CREATE INDEX (without CONCURRENTLY). Blocks writes.
    ExclusiveLock            REFRESH MATERIALIZED VIEW CONCURRENTLY.
    AccessExclusiveLock      most ALTER TABLE, DROP, TRUNCATE, VACUUM FULL,
                             CLUSTER. Blocks everything including SELECT.

  Row-level locks aren't listed in pg_locks unless someone is waiting on them.
*/

SELECT
    l.relation::regclass     AS relation,
    l.mode,
    l.granted,
    l.pid,
    a.usename,
    a.application_name,
    a.state,
    now() - a.xact_start     AS transaction_age,
    left(a.query, 200)       AS query
FROM pg_locks AS l
JOIN pg_stat_activity AS a ON a.pid = l.pid
WHERE l.locktype = 'relation'
  AND l.database = (SELECT oid FROM pg_database WHERE datname = current_database())
  AND l.pid <> pg_backend_pid()
  AND l.relation::regclass::text NOT LIKE 'pg\_%'
ORDER BY l.granted, l.relation::regclass::text, l.mode;
