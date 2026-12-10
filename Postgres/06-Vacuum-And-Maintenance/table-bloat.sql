/*
  Table bloat (measured)

  Use this when: vacuum-health.sql points at a table, or a table is much bigger
  than its row count suggests, and you want a real number before deciding to
  repack it.

  Uses pgstattuple_approx, which skips pages the visibility map says are all
  visible, so it's much faster than a full pgstattuple scan. Still, run it on
  specific tables, not the whole database.

  How to read it: approx_free_percent + dead_tuple_percent is the bloat. Under
  20-30% is normal for a table with updates. Well above that on a big table is
  worth fixing:
    - pg_repack (extension): rebuilds the table online with a brief lock at the end.
    - VACUUM FULL: rebuilds it with an ACCESS EXCLUSIVE lock for the whole run.
  Then fix the cause, which is nearly always vacuum not keeping up.

  Needs: CREATE EXTENSION pgstattuple; (PG 9.5+ for pgstattuple_approx).
*/

-- CREATE EXTENSION IF NOT EXISTS pgstattuple;

SELECT
    'public.your_table'                         AS table_name,
    pg_size_pretty(table_len)                   AS table_size,
    round(approx_tuple_percent::numeric, 1)     AS live_pct,
    round(dead_tuple_percent::numeric, 1)       AS dead_pct,
    round(approx_free_percent::numeric, 1)      AS free_pct,
    pg_size_pretty((dead_tuple_len + approx_free_space)::bigint) AS reclaimable
FROM pgstattuple_approx('public.your_table'::regclass);
