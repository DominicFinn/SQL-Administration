/*
  Wait stats: what is the server spending its time waiting on?

  Use this when: you want the big picture of why the server is slow, rather
  than chasing one query. It's the first thing I'd run on an unfamiliar server.

  What it tells you: cumulative waits since the last restart (or since someone
  cleared them), with the harmless background waits filtered out, as a
  percentage of the total.

  Common ones and what they usually mean:
    PAGEIOLATCH_*        reading data pages from disk. Not enough memory, or
                         queries scanning more than they should.
    WRITELOG             waiting for log writes. Slow log disk, or lots of
                         tiny commits (row-by-row inserts in their own transaction).
    LCK_M_*              blocking. See ../02-Blocking-And-Locks.
    CXPACKET / CXCONSUMER  parallelism. Normal in moderation; check MAXDOP and
                         cost threshold for parallelism (default of 5 is too low,
                         25 to 50 is a common starting point).
    SOS_SCHEDULER_YIELD  CPU pressure, or lots of scans on in-memory data.
    RESOURCE_SEMAPHORE   queries waiting for a memory grant. Often bad estimates.
    ASYNC_NETWORK_IO     the client isn't reading results fast enough. Usually an
                         app pulling a huge result set and processing row by row.
    THREADPOOL           out of worker threads. Serious, usually massive blocking.

  signal_pct is the share of the wait spent waiting for CPU after the resource
  became available. Above roughly 20 to 25% suggests CPU pressure.

  Needs: VIEW SERVER STATE. The exclusion list is based on Paul Randal's
  (https://www.sqlskills.com/blogs/paul/wait-statistics-or-please-tell-me-where-it-hurts/).
  For descriptions of every wait type, see wait-types-explained.sql.
*/

WITH waits AS (
    SELECT
        wait_type,
        wait_time_ms / 1000.0                        AS wait_s,
        (wait_time_ms - signal_wait_time_ms) / 1000.0 AS resource_s,
        signal_wait_time_ms / 1000.0                 AS signal_s,
        waiting_tasks_count
    FROM sys.dm_os_wait_stats
    WHERE wait_time_ms > 0
      AND waiting_tasks_count > 0
      AND wait_type NOT IN (
        N'BROKER_EVENTHANDLER', N'BROKER_RECEIVE_WAITFOR', N'BROKER_TASK_STOP',
        N'BROKER_TO_FLUSH', N'BROKER_TRANSMITTER', N'CHECKPOINT_QUEUE',
        N'CHKPT', N'CLR_AUTO_EVENT', N'CLR_MANUAL_EVENT', N'CLR_SEMAPHORE',
        N'DBMIRROR_DBM_EVENT', N'DBMIRROR_EVENTS_QUEUE', N'DBMIRROR_WORKER_QUEUE',
        N'DBMIRRORING_CMD', N'DIRTY_PAGE_POLL', N'DISPATCHER_QUEUE_SEMAPHORE',
        N'EXECSYNC', N'FSAGENT', N'FT_IFTS_SCHEDULER_IDLE_WAIT', N'FT_IFTSHC_MUTEX',
        N'HADR_CLUSAPI_CALL', N'HADR_FILESTREAM_IOMGR_IOCOMPLETION',
        N'HADR_LOGCAPTURE_WAIT', N'HADR_NOTIFICATION_DEQUEUE',
        N'HADR_TIMER_TASK', N'HADR_WORK_QUEUE', N'KSOURCE_WAKEUP',
        N'LAZYWRITER_SLEEP', N'LOGMGR_QUEUE', N'MEMORY_ALLOCATION_EXT',
        N'ONDEMAND_TASK_QUEUE', N'PARALLEL_REDO_DRAIN_WORKER',
        N'PARALLEL_REDO_LOG_CACHE', N'PARALLEL_REDO_TRAN_LIST',
        N'PARALLEL_REDO_WORKER_SYNC', N'PARALLEL_REDO_WORKER_WAIT_WORK',
        N'PREEMPTIVE_OS_FLUSHFILEBUFFERS', N'PREEMPTIVE_XE_GETTARGETSTATE',
        N'PVS_PREALLOCATE', N'PWAIT_ALL_COMPONENTS_INITIALIZED',
        N'PWAIT_DIRECTLOGCONSUMER_GETNEXT', N'PWAIT_EXTENSIBILITY_CLEANUP_TASK',
        N'QDS_PERSIST_TASK_MAIN_LOOP_SLEEP', N'QDS_ASYNC_QUEUE',
        N'QDS_CLEANUP_STALE_QUERIES_TASK_MAIN_LOOP_SLEEP', N'QDS_SHUTDOWN_QUEUE',
        N'REDO_THREAD_PENDING_WORK', N'REQUEST_FOR_DEADLOCK_SEARCH',
        N'RESOURCE_QUEUE', N'SERVER_IDLE_CHECK', N'SLEEP_BPOOL_FLUSH',
        N'SLEEP_DBSTARTUP', N'SLEEP_DCOMSTARTUP', N'SLEEP_MASTERDBREADY',
        N'SLEEP_MASTERMDREADY', N'SLEEP_MASTERUPGRADED', N'SLEEP_MSDBSTARTUP',
        N'SLEEP_SYSTEMTASK', N'SLEEP_TASK', N'SLEEP_TEMPDBSTARTUP',
        N'SNI_HTTP_ACCEPT', N'SOS_WORK_DISPATCHER', N'SP_SERVER_DIAGNOSTICS_SLEEP',
        N'SQLTRACE_BUFFER_FLUSH', N'SQLTRACE_INCREMENTAL_FLUSH_SLEEP',
        N'SQLTRACE_WAIT_ENTRIES', N'VDI_CLIENT_OTHER', N'WAIT_FOR_RESULTS',
        N'WAITFOR', N'WAITFOR_TASKSHUTDOWN', N'WAIT_XTP_RECOVERY',
        N'WAIT_XTP_HOST_WAIT', N'WAIT_XTP_OFFLINE_CKPT_NEW_LOG',
        N'WAIT_XTP_CKPT_CLOSE', N'XE_DISPATCHER_JOIN', N'XE_DISPATCHER_WAIT',
        N'XE_TIMER_EVENT', N'XE_LIVE_TARGET_TVF'
      )
)
SELECT TOP (25)
    wait_type,
    CAST(wait_s AS decimal(16,1))                                   AS wait_s,
    CAST(100.0 * wait_s / SUM(wait_s) OVER () AS decimal(5,2))      AS pct,
    CAST(100.0 * SUM(wait_s) OVER (ORDER BY wait_s DESC ROWS UNBOUNDED PRECEDING)
         / SUM(wait_s) OVER () AS decimal(5,2))                     AS running_pct,
    CAST(100.0 * signal_s / NULLIF(wait_s, 0) AS decimal(5,2))      AS signal_pct,
    waiting_tasks_count,
    CAST(1000.0 * wait_s / waiting_tasks_count AS decimal(16,2))    AS avg_wait_ms
FROM waits
ORDER BY wait_s DESC;

-- When were these last reset? (uptime, unless someone cleared them)
SELECT sqlserver_start_time FROM sys.dm_os_sys_info;

/*
  Cumulative numbers since restart hide what's happening today. To measure a
  specific window, either snapshot this into a table twice and diff it, or
  reset the counters (affects everyone looking at them):

  DBCC SQLPERF('sys.dm_os_wait_stats', CLEAR);

  Query Store (2017+) also records waits per query: see
  ../05-Query-Performance/query-store-top-queries.sql.
*/
