/*
  CPU and IO workload over a short sample

  Use this when: the server is busy and you want to know which sessions are
  doing the work *right now*, not which ones have been connected longest.

  What it does: snapshots CPU and reads per session, waits (default 5 seconds),
  snapshots again and shows the difference, with each session's share of the
  total.

  Cumulative counters on their own are misleading because a session connected
  for a week will always look expensive. The delta is what matters.

  Needs: VIEW SERVER STATE. Replaces the old sys.sysprocesses version.
  Caveat: pooled connections can be reused between snapshots. The join on
  login_time filters most of that out.
*/

SET NOCOUNT ON;

DROP TABLE IF EXISTS #before;

SELECT session_id, login_time, cpu_time, reads, logical_reads, writes
INTO #before
FROM sys.dm_exec_sessions
WHERE is_user_process = 1 AND session_id <> @@SPID;

WAITFOR DELAY '00:00:05';

WITH delta AS (
    SELECT
        a.session_id,
        a.cpu_time      - b.cpu_time      AS cpu_ms,
        a.logical_reads - b.logical_reads AS logical_reads,
        a.reads         - b.reads         AS physical_reads,
        a.writes        - b.writes        AS writes
    FROM sys.dm_exec_sessions AS a
    JOIN #before AS b
        ON b.session_id = a.session_id
       AND b.login_time = a.login_time
)
SELECT
    d.session_id,
    d.cpu_ms,
    CAST(100.0 * d.cpu_ms / NULLIF(SUM(d.cpu_ms) OVER (), 0) AS decimal(5,2))               AS cpu_pct,
    d.logical_reads,
    CAST(100.0 * d.logical_reads / NULLIF(SUM(d.logical_reads) OVER (), 0) AS decimal(5,2)) AS reads_pct,
    d.physical_reads,
    d.writes,
    DB_NAME(s.database_id) AS database_name,
    s.login_name,
    s.host_name,
    s.program_name,
    r.wait_type,
    t.text AS sql_text
FROM delta AS d
JOIN sys.dm_exec_sessions AS s ON s.session_id = d.session_id
LEFT JOIN sys.dm_exec_requests AS r ON r.session_id = d.session_id
LEFT JOIN sys.dm_exec_connections AS c ON c.session_id = d.session_id
OUTER APPLY sys.dm_exec_sql_text(ISNULL(r.sql_handle, c.most_recent_sql_handle)) AS t
WHERE d.cpu_ms > 0 OR d.logical_reads > 0 OR d.writes > 0
ORDER BY d.cpu_ms + d.logical_reads DESC;

DROP TABLE #before;
