/*
  Getting hold of query plans

  Use this when: you need the execution plan for a query, either one you can run
  yourself or one that's already running or cached.

  Needs: VIEW SERVER STATE for the cached and running plans.
  Click the query_plan XML in SSMS to open it graphically.
*/

-- 1. A query you can run yourself
--    In SSMS: Ctrl+L for the estimated plan, Ctrl+M then run for the actual plan.
--    Without SSMS:
--
--    SET SHOWPLAN_XML ON;     -- estimated plan, query is NOT executed
--    GO
--    <your query>
--    GO
--    SET SHOWPLAN_XML OFF;
--
--    SET STATISTICS XML ON;   -- actual plan, query IS executed
--    <your query>
--    SET STATISTICS XML OFF;
--
--    SET STATISTICS IO, TIME ON is also worth having on while tuning: it shows
--    logical reads per table, which is the number to bring down.
--    The text showplan options (SHOWPLAN_TEXT, SHOWPLAN_ALL) are deprecated.

-- 2. A query that's running now: get the plan by session id
DECLARE @session_id int = NULL;   -- from ../01-Activity/whats-running-now.sql

SELECT r.session_id, t.text, p.query_plan
FROM sys.dm_exec_requests AS r
OUTER APPLY sys.dm_exec_sql_text(r.sql_handle) AS t
OUTER APPLY sys.dm_exec_query_plan(r.plan_handle) AS p
WHERE r.session_id = @session_id;

-- On 2019+ you can get the in-progress plan with actual row counts so far:
-- SELECT query_plan FROM sys.dm_exec_query_statistics_xml(@session_id);

-- 3. A cached plan for a stored procedure or a bit of text
DECLARE @search nvarchar(200) = N'%YourProcOrTable%';

SELECT TOP (50)
    DB_NAME(t.dbid) AS database_name,
    cp.objtype,
    cp.usecounts,
    cp.size_in_bytes,
    t.text,
    p.query_plan,
    cp.plan_handle
FROM sys.dm_exec_cached_plans AS cp
CROSS APPLY sys.dm_exec_sql_text(cp.plan_handle) AS t
OUTER APPLY sys.dm_exec_query_plan(cp.plan_handle) AS p
WHERE t.text LIKE @search
  AND t.text NOT LIKE N'%dm_exec_cached_plans%'   -- skip this query
ORDER BY cp.usecounts DESC;

-- 4. The last actual plan (SQL Server 2019+, needs LAST_QUERY_PLAN_STATS)
-- ALTER DATABASE SCOPED CONFIGURATION SET LAST_QUERY_PLAN_STATS = ON;
-- SELECT * FROM sys.dm_exec_query_plan_stats(<plan_handle>);

/*
  Tip: open the plan XML and search for "MissingIndex" and "Warnings". The
  optimiser notes missing indexes, implicit conversions, spills to tempdb and
  missing statistics there, and the graphical view doesn't always make them
  obvious.

  If a plan is enormous and dm_exec_query_plan returns NULL, use
  sys.dm_exec_text_query_plan instead, which returns it as text.
*/
