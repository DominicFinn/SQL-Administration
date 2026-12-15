/*
  What is waiting right now

  Use this when: wait-stats.sql tells you what has been hurting overall, and you
  want to see what tasks are waiting on at this moment.

  The second query narrows it to IO waits. Lots of PAGEIOLATCH or WRITELOG here
  at the time of a slowdown points at storage. Follow up with
  ../07-Storage-And-IO/io-latency-by-file.sql.

  Needs: VIEW SERVER STATE.
*/

SELECT
    wt.session_id,
    wt.wait_type,
    wt.wait_duration_ms,
    wt.blocking_session_id,
    wt.resource_description,
    DB_NAME(r.database_id) AS database_name,
    t.text AS sql_text
FROM sys.dm_os_waiting_tasks AS wt
JOIN sys.dm_exec_sessions AS s
    ON s.session_id = wt.session_id
   AND s.is_user_process = 1
LEFT JOIN sys.dm_exec_requests AS r
    ON r.session_id = wt.session_id
OUTER APPLY sys.dm_exec_sql_text(r.sql_handle) AS t
ORDER BY wt.wait_duration_ms DESC;

-- IO waits only
SELECT session_id, wait_type, wait_duration_ms, resource_description
FROM sys.dm_os_waiting_tasks
WHERE wait_type LIKE N'PAGEIOLATCH%'
   OR wait_type IN (N'IO_COMPLETION', N'WRITELOG', N'ASYNC_IO_COMPLETION')
ORDER BY wait_duration_ms DESC;
