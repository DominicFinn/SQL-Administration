/*
  Database, table and index sizes

  Use this when: disk is filling up, or you want to know what's big.

  What it tells you:
    1. Size of every database.
    2. The biggest tables in the current database, split into table data, TOAST
       (large values stored out of line: big text, jsonb, bytea) and indexes.

  If a table is much bigger than its row count suggests, it's probably bloated
  with dead rows. See ../06-Vacuum-And-Maintenance.
*/

-- 1. Databases
SELECT datname, pg_size_pretty(pg_database_size(datname)) AS size
FROM pg_database
WHERE NOT datistemplate
ORDER BY pg_database_size(datname) DESC;

-- 2. Biggest tables in this database
SELECT
    n.nspname || '.' || c.relname                                   AS table_name,
    c.reltuples::bigint                                             AS estimated_rows,
    pg_size_pretty(pg_total_relation_size(c.oid))                   AS total_size,
    pg_size_pretty(pg_relation_size(c.oid))                         AS table_size,
    pg_size_pretty(COALESCE(pg_total_relation_size(NULLIF(c.reltoastrelid, 0)), 0)) AS toast_size,
    pg_size_pretty(pg_indexes_size(c.oid))                          AS indexes_size
FROM pg_class AS c
JOIN pg_namespace AS n ON n.oid = c.relnamespace
WHERE c.relkind IN ('r', 'm', 'p')
  AND n.nspname NOT IN ('pg_catalog', 'information_schema')
  AND n.nspname NOT LIKE 'pg_toast%'
ORDER BY pg_total_relation_size(c.oid) DESC
LIMIT 50;

-- WAL on disk (PG 10+, needs pg_monitor or superuser). Lots of WAL usually means
-- a replication slot that's stopped being consumed, see ../08-Replication.
SELECT count(*) AS wal_files, pg_size_pretty(sum(size)) AS wal_size FROM pg_ls_waldir();
