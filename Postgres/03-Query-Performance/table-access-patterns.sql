/*
  Table access patterns and cache hit ratio

  Use this when: you want to spot tables that are read by sequential scan a lot
  (often a missing index), and check that the working set fits in memory.

  What it tells you:
    1. Cache hit ratio per database. On an OLTP workload you'd hope for 99%+.
       Lower means the working set doesn't fit in shared_buffers plus the OS
       cache, or queries are scanning far more than they need to.
    2. Tables by sequential scans, with the average rows read per scan. A big
       table with lots of seq scans reading many rows each is the pattern to look
       for. Small tables being seq scanned is normal and fine.
    3. Tables with the most writes, and the HOT update ratio. HOT (heap-only
       tuple) updates are cheaper because they don't touch indexes. A low ratio
       on a heavily updated table can be improved with a lower fillfactor, or by
       not indexing columns that change a lot.

  Counters are cumulative since the last stats reset.
*/

-- 1. Cache hit ratio per database
SELECT
    datname,
    round(100.0 * blks_hit / NULLIF(blks_hit + blks_read, 0), 2) AS cache_hit_pct,
    xact_commit,
    xact_rollback,
    deadlocks,
    temp_files,
    pg_size_pretty(temp_bytes) AS temp_bytes,
    stats_reset
FROM pg_stat_database
WHERE datname IS NOT NULL
ORDER BY blks_hit + blks_read DESC;

-- 2. Sequential scans, current database
SELECT
    schemaname || '.' || relname                     AS table_name,
    seq_scan,
    seq_tup_read,
    seq_tup_read / NULLIF(seq_scan, 0)               AS avg_rows_per_seq_scan,
    idx_scan,
    n_live_tup,
    pg_size_pretty(pg_relation_size(relid))          AS table_size
FROM pg_stat_user_tables
ORDER BY seq_tup_read DESC
LIMIT 25;

-- 3. Write activity and HOT updates
SELECT
    schemaname || '.' || relname                     AS table_name,
    n_tup_ins,
    n_tup_upd,
    n_tup_hot_upd,
    round(100.0 * n_tup_hot_upd / NULLIF(n_tup_upd, 0), 1) AS hot_update_pct,
    n_tup_del
FROM pg_stat_user_tables
ORDER BY n_tup_upd + n_tup_ins + n_tup_del DESC
LIMIT 25;
