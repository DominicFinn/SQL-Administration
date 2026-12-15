/*
  Top queries from Query Store

  Use this when: Query Store is on for the database (it is by default for new
  databases from SQL Server 2022, otherwise you turn it on). It keeps history
  across restarts, which the plan cache doesn't, and it records plan changes,
  which is how you catch "it was fine yesterday" regressions.

  Run it in the database you're interested in. Set @hours for the window.

  Needs: SQL Server 2016+ (the waits section needs 2017+). VIEW DATABASE STATE.

  Turn it on with:
    ALTER DATABASE CURRENT SET QUERY_STORE = ON
        (OPERATION_MODE = READ_WRITE, QUERY_CAPTURE_MODE = AUTO);

  SSMS also has built-in Query Store reports (Top Resource Consuming Queries,
  Regressed Queries) under the database's Query Store node, which are quicker for
  browsing. These scripts are handy when you want the numbers in a grid.
*/

DECLARE @hours int = 24;

-- Is it on, and is it actually capturing? READ_ONLY usually means it filled up.
SELECT actual_state_desc, desired_state_desc, readonly_reason,
       current_storage_size_mb, max_storage_size_mb, query_capture_mode_desc
FROM sys.database_query_store_options;

-- Top 25 queries by total CPU in the window
SELECT TOP (25)
    q.query_id,
    OBJECT_NAME(q.object_id)                                AS object_name,
    SUM(rs.count_executions)                                AS executions,
    SUM(rs.avg_cpu_time * rs.count_executions) / 1000       AS total_cpu_ms,
    SUM(rs.avg_cpu_time * rs.count_executions)
        / NULLIF(SUM(rs.count_executions), 0) / 1000        AS avg_cpu_ms,
    SUM(rs.avg_duration * rs.count_executions)
        / NULLIF(SUM(rs.count_executions), 0) / 1000        AS avg_duration_ms,
    SUM(rs.avg_logical_io_reads * rs.count_executions)
        / NULLIF(SUM(rs.count_executions), 0)               AS avg_logical_reads,
    COUNT(DISTINCT p.plan_id)                               AS plan_count,
    qt.query_sql_text
FROM sys.query_store_query AS q
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
JOIN sys.query_store_plan AS p        ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats AS rs ON rs.plan_id = p.plan_id
JOIN sys.query_store_runtime_stats_interval AS i
    ON i.runtime_stats_interval_id = rs.runtime_stats_interval_id
WHERE i.start_time >= DATEADD(HOUR, -@hours, SYSUTCDATETIME())
GROUP BY q.query_id, q.object_id, qt.query_sql_text
ORDER BY total_cpu_ms DESC;

-- Queries with more than one plan where the plans perform very differently.
-- These are the candidates for plan regression; you can force the good plan with
-- EXEC sp_query_store_force_plan @query_id = ..., @plan_id = ...;
SELECT TOP (25)
    p.query_id,
    p.plan_id,
    p.is_forced_plan,
    SUM(rs.count_executions)                                     AS executions,
    SUM(rs.avg_duration * rs.count_executions)
        / NULLIF(SUM(rs.count_executions), 0) / 1000             AS avg_duration_ms,
    MAX(p.last_execution_time)                                   AS last_execution_time
FROM sys.query_store_plan AS p
JOIN sys.query_store_runtime_stats AS rs ON rs.plan_id = p.plan_id
JOIN sys.query_store_runtime_stats_interval AS i
    ON i.runtime_stats_interval_id = rs.runtime_stats_interval_id
WHERE i.start_time >= DATEADD(HOUR, -@hours, SYSUTCDATETIME())
  AND p.query_id IN (SELECT query_id FROM sys.query_store_plan GROUP BY query_id HAVING COUNT(*) > 1)
GROUP BY p.query_id, p.plan_id, p.is_forced_plan
ORDER BY p.query_id, avg_duration_ms;

-- Waits per query (SQL Server 2017+)
SELECT TOP (25)
    p.query_id,
    ws.wait_category_desc,
    SUM(ws.total_query_wait_time_ms) AS total_wait_ms
FROM sys.query_store_wait_stats AS ws
JOIN sys.query_store_plan AS p ON p.plan_id = ws.plan_id
JOIN sys.query_store_runtime_stats_interval AS i
    ON i.runtime_stats_interval_id = ws.runtime_stats_interval_id
WHERE i.start_time >= DATEADD(HOUR, -@hours, SYSUTCDATETIME())
GROUP BY p.query_id, ws.wait_category_desc
ORDER BY total_wait_ms DESC;
