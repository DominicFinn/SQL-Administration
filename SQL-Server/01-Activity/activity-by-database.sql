/*
  Activity by database

  Use this when: you want a one-screen view of which databases are busy right
  now, and whether any have a log that can't be reused.

  What it tells you: per database, how many sessions, distinct logins and hosts,
  CPU and reads for currently running requests, open transactions, and
  log_reuse_wait_desc.

  log_reuse_wait_desc is the one to check if a log file keeps growing:
    LOG_BACKUP          -> FULL recovery with no log backups running.
    ACTIVE_TRANSACTION  -> a long open transaction. See sessions-and-connections.sql.
    REPLICATION / AVAILABILITY_REPLICA -> a log reader or secondary is behind.

  Needs: VIEW SERVER STATE. Replaces the old sys.sysprocesses version.
*/

WITH sess AS (
    SELECT
        s.database_id,
        COUNT(*)                      AS sessions,
        COUNT(DISTINCT s.login_name)  AS logins,
        COUNT(DISTINCT s.host_name)   AS hosts,
        SUM(s.open_transaction_count) AS open_tran,
        MAX(s.last_request_start_time) AS last_request
    FROM sys.dm_exec_sessions AS s
    WHERE s.is_user_process = 1
    GROUP BY s.database_id
),
req AS (
    SELECT
        r.database_id,
        COUNT(*)            AS running_requests,
        SUM(r.cpu_time)     AS running_cpu_ms,
        SUM(r.logical_reads) AS running_logical_reads
    FROM sys.dm_exec_requests AS r
    JOIN sys.dm_exec_sessions AS s ON s.session_id = r.session_id
    WHERE s.is_user_process = 1
    GROUP BY r.database_id
)
SELECT
    d.name AS database_name,
    d.state_desc,
    d.recovery_model_desc,
    d.log_reuse_wait_desc,
    ISNULL(sess.sessions, 0)         AS sessions,
    ISNULL(sess.logins, 0)           AS logins,
    ISNULL(sess.hosts, 0)            AS hosts,
    ISNULL(sess.open_tran, 0)        AS open_tran,
    ISNULL(req.running_requests, 0)  AS running_requests,
    ISNULL(req.running_cpu_ms, 0)    AS running_cpu_ms,
    ISNULL(req.running_logical_reads, 0) AS running_logical_reads,
    sess.last_request
FROM sys.databases AS d
LEFT JOIN sess ON sess.database_id = d.database_id
LEFT JOIN req  ON req.database_id  = d.database_id
ORDER BY running_cpu_ms DESC, sessions DESC;
