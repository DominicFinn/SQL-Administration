/*
  Top queries from the plan cache

  Use this when: you want to know which queries cost the most overall, so you
  know where tuning effort will pay off.

  What it tells you: the top 25 statements by total CPU, grouped by query_hash so
  the same query with different literal values counts as one. Change the ORDER BY
  to rank by something else: total_logical_reads for IO-heavy queries,
  execution_count for chatty ones, avg_elapsed_ms for the ones users notice.

  Caveats:
    - Only covers plans that are still in cache. A restart, memory pressure,
      RECOMPILE hints or a DBCC FREEPROCCACHE all clear it.
    - Query Store keeps history across restarts and is better if it's on. See
      query-store-top-queries.sql.

  Needs: VIEW SERVER STATE. Pulls in plans, so it can take a few seconds on a
  big cache.
*/

WITH agg AS (
    SELECT
        qs.query_hash,
        SUM(qs.execution_count)      AS execution_count,
        SUM(qs.total_worker_time)    AS total_worker_time,
        SUM(qs.total_elapsed_time)   AS total_elapsed_time,
        SUM(qs.total_logical_reads)  AS total_logical_reads,
        SUM(qs.total_physical_reads) AS total_physical_reads,
        SUM(qs.total_logical_writes) AS total_logical_writes,
        MIN(qs.creation_time)        AS first_cached,
        MAX(qs.last_execution_time)  AS last_execution_time,
        MAX(qs.plan_handle)          AS sample_plan_handle,
        MAX(qs.sql_handle)           AS sample_sql_handle,
        MAX(qs.statement_start_offset) AS stmt_start,
        MAX(qs.statement_end_offset)   AS stmt_end
    FROM sys.dm_exec_query_stats AS qs
    GROUP BY qs.query_hash
)
SELECT TOP (25)
    a.execution_count,
    a.total_worker_time / 1000                          AS total_cpu_ms,
    a.total_worker_time / a.execution_count / 1000.0    AS avg_cpu_ms,
    a.total_elapsed_time / a.execution_count / 1000.0   AS avg_elapsed_ms,
    a.total_logical_reads,
    a.total_logical_reads / a.execution_count           AS avg_logical_reads,
    a.total_physical_reads,
    a.total_logical_writes,
    a.execution_count * 1.0
        / NULLIF(DATEDIFF(SECOND, a.first_cached, a.last_execution_time), 0) AS calls_per_s,
    a.last_execution_time,
    DB_NAME(t.dbid)                                     AS database_name,
    OBJECT_NAME(t.objectid, t.dbid)                     AS object_name,
    SUBSTRING(t.text, a.stmt_start / 2 + 1,
              (CASE a.stmt_end WHEN -1 THEN DATALENGTH(t.text) ELSE a.stmt_end END
               - a.stmt_start) / 2 + 1)                 AS statement_text,
    p.query_plan
FROM agg AS a
OUTER APPLY sys.dm_exec_sql_text(a.sample_sql_handle) AS t
OUTER APPLY sys.dm_exec_query_plan(a.sample_plan_handle) AS p
-- WHERE t.dbid = DB_ID(N'YourDatabase')
ORDER BY a.total_worker_time DESC;
