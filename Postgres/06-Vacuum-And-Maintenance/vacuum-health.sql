/*
  Vacuum and autovacuum health

  Use this when: tables are growing faster than the data, queries are slowing
  down over time, or you want to check autovacuum is keeping up.

  Why it matters: an UPDATE or DELETE in PostgreSQL leaves the old row version
  behind as a dead tuple. Vacuum cleans them up so the space can be reused. If
  vacuum falls behind, tables and indexes bloat, scans read more pages, and
  index-only scans stop working.

  What it tells you:
    1. Tables with the most dead tuples, and when they were last vacuumed and
       analysed (manually or by autovacuum).
    2. Autovacuum workers running right now and how far through they are.
    3. The things that stop vacuum removing dead rows: old transactions,
       old replication slots and old prepared transactions. Vacuum can only
       remove rows that no running transaction might still need to see, so one
       forgotten transaction holds back cleanup across the whole database.
*/

-- 1. Dead tuples and last vacuum/analyze
SELECT
    schemaname || '.' || relname                     AS table_name,
    n_live_tup,
    n_dead_tup,
    round(100.0 * n_dead_tup / NULLIF(n_live_tup + n_dead_tup, 0), 1) AS dead_pct,
    n_mod_since_analyze,
    greatest(last_vacuum, last_autovacuum)          AS last_vacuum,
    greatest(last_analyze, last_autoanalyze)        AS last_analyze,
    vacuum_count + autovacuum_count                 AS vacuum_runs,
    pg_size_pretty(pg_total_relation_size(relid))   AS total_size
FROM pg_stat_user_tables
ORDER BY n_dead_tup DESC
LIMIT 25;

-- 2. Vacuums running now
SELECT
    p.pid,
    p.relid::regclass                    AS table_name,
    p.phase,
    round(100.0 * p.heap_blks_scanned / NULLIF(p.heap_blks_total, 0), 1) AS pct_scanned,
    p.index_vacuum_count,
    now() - a.xact_start                 AS running_for,
    left(a.query, 100)                   AS query
FROM pg_stat_progress_vacuum AS p
JOIN pg_stat_activity AS a ON a.pid = p.pid;

-- 3. What's holding back cleanup (the oldest xmin horizon)
SELECT 'transaction' AS source, pid::text AS id, usename AS owner,
       now() - xact_start AS age, age(backend_xmin) AS xmin_age, left(query, 100) AS detail
FROM pg_stat_activity
WHERE backend_xmin IS NOT NULL
UNION ALL
SELECT 'replication slot', slot_name, slot_type, NULL,
       age(COALESCE(xmin, catalog_xmin)), CASE WHEN active THEN 'active' ELSE 'INACTIVE' END
FROM pg_replication_slots
WHERE xmin IS NOT NULL OR catalog_xmin IS NOT NULL
UNION ALL
SELECT 'prepared transaction', gid, owner, now() - prepared, age(transaction), database
FROM pg_prepared_xacts
ORDER BY xmin_age DESC NULLS LAST;

/*
  Tuning for a big, busy table that autovacuum can't keep up with. The default
  scale factor (20% of the table must change) is far too high for a table with
  hundreds of millions of rows:

  ALTER TABLE big_table SET (autovacuum_vacuum_scale_factor = 0.01,
                             autovacuum_analyze_scale_factor = 0.02);

  Server-wide, autovacuum_vacuum_cost_limit (raise it, e.g. 1000-2000) and
  autovacuum_max_workers are the usual levers on modern hardware.
*/
