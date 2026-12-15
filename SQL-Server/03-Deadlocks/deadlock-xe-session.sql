/*
  Dedicated deadlock capture session (Extended Events)

  Use this when: deadlocks are a recurring problem and system_health doesn't
  keep enough history. This keeps up to 5 x 50 MB of deadlock graphs and
  nothing else, so the overhead is negligible.

  This replaces the old Profiler / sp_trace script that used to live here.
  SQL Trace has been deprecated since 2012.

  Needs: ALTER ANY EVENT SESSION. Change the filename if you want the files
  somewhere other than the default log folder.
*/

IF NOT EXISTS (SELECT 1 FROM sys.server_event_sessions WHERE name = 'Deadlocks')
BEGIN
    CREATE EVENT SESSION Deadlocks ON SERVER
    ADD EVENT sqlserver.xml_deadlock_report
    ADD TARGET package0.event_file (
        SET filename = N'Deadlocks.xel',
            max_file_size = 50,
            max_rollover_files = 5
    )
    WITH (STARTUP_STATE = ON, MAX_DISPATCH_LATENCY = 5 SECONDS);
END;
GO

ALTER EVENT SESSION Deadlocks ON SERVER STATE = START;
GO

-- Read it back
SELECT
    CAST(event_data AS xml).value('(event/@timestamp)[1]', 'datetime2') AS deadlock_time_utc,
    CAST(event_data AS xml).query('(event/data/value/deadlock)[1]')     AS deadlock_graph
FROM sys.fn_xe_file_target_read_file('Deadlocks*.xel', NULL, NULL, NULL)
ORDER BY deadlock_time_utc DESC;

-- To remove it:
-- DROP EVENT SESSION Deadlocks ON SERVER;
