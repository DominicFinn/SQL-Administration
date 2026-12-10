/*
  Blocking chain

  Use this when: queries are piling up and you suspect blocking.

  What it tells you: every blocked request and, more usefully, the head blocker
  (the session at the top of the chain that isn't itself waiting on anyone).
  The head blocker is often idle with an open transaction, so it won't show up
  in "what's running" at all.

  How to act on it: find out what the head blocker is and who owns it before
  killing it. KILL rolls its transaction back, which can take a while.

  Needs: VIEW SERVER STATE.
*/

WITH blocked AS (
    SELECT session_id, blocking_session_id
    FROM sys.dm_exec_requests
    WHERE blocking_session_id <> 0
),
heads AS (
    -- Sessions blocking others that aren't blocked themselves
    SELECT DISTINCT b.blocking_session_id AS session_id
    FROM blocked AS b
    WHERE b.blocking_session_id NOT IN (SELECT session_id FROM blocked)
),
chain AS (
    SELECT h.session_id, CAST(NULL AS smallint) AS blocked_by, 0 AS level,
           CAST(RIGHT('00000' + CAST(h.session_id AS varchar(10)), 5) AS varchar(1000)) AS path
    FROM heads AS h
    UNION ALL
    SELECT b.session_id, b.blocking_session_id, c.level + 1,
           CAST(c.path + ' > ' + RIGHT('00000' + CAST(b.session_id AS varchar(10)), 5) AS varchar(1000))
    FROM blocked AS b
    JOIN chain AS c ON b.blocking_session_id = c.session_id
)
SELECT
    REPLICATE('    ', c.level) + CAST(c.session_id AS varchar(10)) AS blocking_tree,
    CASE WHEN c.level = 0 THEN 'HEAD BLOCKER' ELSE '' END AS role,
    s.login_name,
    s.host_name,
    s.program_name,
    s.status                AS session_status,
    s.open_transaction_count,
    r.wait_type,
    r.wait_time             AS wait_time_ms,
    r.wait_resource,
    DB_NAME(ISNULL(r.database_id, s.database_id)) AS database_name,
    t.text                  AS sql_text
FROM chain AS c
JOIN sys.dm_exec_sessions AS s ON s.session_id = c.session_id
LEFT JOIN sys.dm_exec_requests AS r ON r.session_id = c.session_id
LEFT JOIN sys.dm_exec_connections AS con ON con.session_id = c.session_id
OUTER APPLY sys.dm_exec_sql_text(ISNULL(r.sql_handle, con.most_recent_sql_handle)) AS t
ORDER BY c.path
OPTION (MAXRECURSION 100);

/*
  Turning a wait_resource into a table name:
    KEY: 5:72057594064601088 (...)   -> database 5, hobt_id 72057594064601088
    PAGE: 5:1:12345                  -> database 5, file 1, page 12345
    OBJECT: 5:245575913:0            -> database 5, object_id 245575913

  For KEY and HOBT, run this in that database:
    SELECT OBJECT_SCHEMA_NAME(object_id), OBJECT_NAME(object_id), index_id
    FROM sys.partitions WHERE hobt_id = 72057594064601088;

  For PAGE on SQL Server 2019+:
    SELECT OBJECT_NAME(object_id), index_id, page_type_desc
    FROM sys.dm_db_page_info(5, 1, 12345, 'LIMITED');
*/
