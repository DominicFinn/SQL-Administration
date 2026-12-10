/*
  Plan cache health

  Use this when: you suspect the plan cache is bloated with single-use ad hoc
  plans, or queries are recompiling too often. Both burn CPU on compilation and
  push useful plans out of memory.

  What it tells you, one query per section:
    1. How much memory the plan cache is using, by plan type.
    2. How much of it is single-use plans. If single-use ad hoc plans are a big
       share of the cache, the app is probably building SQL strings with
       literals instead of using parameters. Short-term fix: turn on
       'optimize for ad hoc workloads'. Proper fix: parameterise the queries.
    3. Statements that have been recompiled the most (plan_generation_num).
    4. Compilations vs batch requests. As a rule of thumb compilations should
       be under about 10% of batch requests. These counters are cumulative, so
       snapshot twice and diff for a rate.

  Needs: VIEW SERVER STATE.
*/

-- 1. Plan cache size by type
SELECT
    cp.objtype,
    cp.cacheobjtype,
    COUNT(*)                                          AS plans,
    SUM(CAST(cp.size_in_bytes AS bigint)) / 1048576   AS size_mb,
    AVG(cp.usecounts)                                 AS avg_use_count
FROM sys.dm_exec_cached_plans AS cp
GROUP BY cp.objtype, cp.cacheobjtype
ORDER BY size_mb DESC;

-- 2. Single-use plans
SELECT
    COUNT(*)                                                         AS total_plans,
    SUM(CASE WHEN usecounts = 1 THEN 1 ELSE 0 END)                   AS single_use_plans,
    CAST(100.0 * SUM(CASE WHEN usecounts = 1 THEN 1 ELSE 0 END) / COUNT(*) AS decimal(5,2)) AS single_use_pct,
    SUM(CASE WHEN usecounts = 1 THEN CAST(size_in_bytes AS bigint) ELSE 0 END) / 1048576 AS single_use_mb,
    SUM(CAST(size_in_bytes AS bigint)) / 1048576                     AS total_mb
FROM sys.dm_exec_cached_plans
WHERE cacheobjtype = 'Compiled Plan';

SELECT name, value_in_use
FROM sys.configurations
WHERE name = 'optimize for ad hoc workloads';
-- EXEC sp_configure 'show advanced options', 1; RECONFIGURE;
-- EXEC sp_configure 'optimize for ad hoc workloads', 1; RECONFIGURE;

-- 3. Most recompiled statements
SELECT TOP (50)
    qs.plan_generation_num,
    qs.execution_count,
    DB_NAME(t.dbid) AS database_name,
    SUBSTRING(t.text, qs.statement_start_offset / 2 + 1,
              (CASE qs.statement_end_offset WHEN -1 THEN DATALENGTH(t.text)
               ELSE qs.statement_end_offset END - qs.statement_start_offset) / 2 + 1) AS statement_text
FROM sys.dm_exec_query_stats AS qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS t
WHERE qs.plan_generation_num > 1
ORDER BY qs.plan_generation_num DESC;

-- 4. Compilation counters (cumulative since startup)
SELECT counter_name, cntr_value
FROM sys.dm_os_performance_counters
WHERE object_name LIKE N'%SQL Statistics%'
  AND counter_name IN (N'Batch Requests/sec', N'SQL Compilations/sec', N'SQL Re-Compilations/sec');

-- How far queries get through optimisation (see README for what the phases mean)
SELECT counter, occurrence, value
FROM sys.dm_exec_query_optimizer_info
WHERE counter IN (N'optimizations', N'trivial plan', N'search 0', N'search 1', N'search 2', N'timeout');
