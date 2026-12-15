/*
  What's running right now

  Use this when: the server is slow or someone says "it's hung" and you need to
  see what is actually executing at this moment.

  What it tells you: every active request, the statement it is on (not just the
  whole batch), how long it's been going, what it's waiting on, who is blocking
  it, and its plan.

  Needs: SQL Server 2016+ (sys.dm_exec_input_buffer). VIEW SERVER STATE.

  How to read it:
    - elapsed_s high and status 'suspended' means it's waiting, look at wait_type.
    - blocking_session_id > 0 means it's stuck behind another session. Go to
      02-Blocking-And-Locks/blocking-chain.sql to find the head of the chain.
    - status 'runnable' means it's waiting for CPU. Lots of those = CPU pressure.
    - percent_complete is only filled in for things like BACKUP, RESTORE, DBCC,
      ALTER INDEX REORGANIZE and rollbacks.

  This replaces sp_who2 and the old sys.sysprocesses queries.
*/

SELECT
    r.session_id,
    r.status,
    r.blocking_session_id,
    DB_NAME(r.database_id)                      AS database_name,
    s.login_name,
    s.host_name,
    s.program_name,
    r.command,
    DATEDIFF(SECOND, r.start_time, SYSDATETIME()) AS elapsed_s,
    r.wait_type,
    r.wait_time                                 AS wait_time_ms,
    r.wait_resource,
    r.cpu_time                                  AS cpu_ms,
    r.logical_reads,
    r.reads                                     AS physical_reads,
    r.writes,
    r.granted_query_memory * 8 / 1024           AS granted_memory_mb,
    r.dop,
    r.open_transaction_count,
    r.percent_complete,
    -- The statement currently executing within the batch
    SUBSTRING(t.text,
              r.statement_start_offset / 2 + 1,
              (CASE r.statement_end_offset
                   WHEN -1 THEN DATALENGTH(t.text)
                   ELSE r.statement_end_offset
               END - r.statement_start_offset) / 2 + 1) AS current_statement,
    ib.event_info                               AS input_buffer,
    p.query_plan
FROM sys.dm_exec_requests AS r
JOIN sys.dm_exec_sessions AS s
    ON s.session_id = r.session_id
OUTER APPLY sys.dm_exec_sql_text(r.sql_handle) AS t
OUTER APPLY sys.dm_exec_input_buffer(r.session_id, r.request_id) AS ib
OUTER APPLY sys.dm_exec_query_plan(r.plan_handle) AS p
WHERE s.is_user_process = 1
  AND r.session_id <> @@SPID
ORDER BY elapsed_s DESC;

/*
  Want the live, in-flight plan with actual row counts so far?
  On SQL Server 2019+ lightweight profiling is on by default, so you can do:

  SELECT * FROM sys.dm_exec_query_statistics_xml(<session_id>);

  For a fuller picture, Adam Machanic's sp_WhoIsActive is still the best free
  tool for this job: https://github.com/amachanic/sp_whoisactive
*/
