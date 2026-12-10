/*
  Top queries from pg_stat_statements

  Use this when: you want to know which queries cost the most overall, so you
  know where tuning effort will pay off. It's the first thing I'd look at on a
  slow Postgres database.

  Setup (once, needs a restart):
    shared_preload_libraries = 'pg_stat_statements'   -- in postgresql.conf
    CREATE EXTENSION pg_stat_statements;               -- in the database you query from
  Most managed services (RDS, Azure, Cloud SQL) have it preloaded already.

  What it tells you: the top 25 queries by total execution time, with call
  counts, mean time, rows, and how often they had to read from disk rather
  than shared buffers. Change the ORDER BY for other views:
    mean_exec_time DESC  -> slowest individually (what users notice)
    calls DESC           -> chattiest (often an N+1 in the app)
    shared_blks_read DESC -> most disk reads

  Needs: PostgreSQL 13+ (column names changed in 13: total_time became
  total_exec_time). pg_read_all_stats to see other users' query text.
*/

SELECT
    round(s.total_exec_time::numeric / 1000, 1)                         AS total_s,
    round(100 * s.total_exec_time / sum(s.total_exec_time) OVER (), 1)  AS pct_of_total,
    s.calls,
    round(s.mean_exec_time::numeric, 2)                                 AS mean_ms,
    round(s.stddev_exec_time::numeric, 2)                               AS stddev_ms,
    s.rows,
    round(s.rows::numeric / NULLIF(s.calls, 0), 1)                      AS rows_per_call,
    round(100.0 * s.shared_blks_hit / NULLIF(s.shared_blks_hit + s.shared_blks_read, 0), 1) AS cache_hit_pct,
    s.temp_blks_written,                                                -- > 0 means sorts/hashes spilling to disk
    pg_get_userbyid(s.userid)                                           AS username,
    d.datname,
    left(s.query, 300)                                                  AS query
FROM pg_stat_statements AS s
LEFT JOIN pg_database AS d ON d.oid = s.dbid
ORDER BY s.total_exec_time DESC
LIMIT 25;

-- When were these last reset? (PG 14+)
SELECT stats_reset FROM pg_stat_statements_info;

-- Reset to measure a specific window:
-- SELECT pg_stat_statements_reset();
