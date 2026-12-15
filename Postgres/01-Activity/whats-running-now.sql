/*
  What's running right now

  Use this when: the database is slow and you want to see what's executing,
  how long it's been going and what it's waiting on.

  How to read it:
    state 'active'               running a query now.
    state 'idle in transaction'  has an open transaction but is doing nothing.
                                 Holds locks and stops vacuum cleaning up. See
                                 connections.sql.
    wait_event_type 'Lock'       blocked by another session. See
                                 ../02-Blocking-And-Locks/blocking.sql.
    wait_event_type 'IO'         waiting on disk.
    wait_event_type 'LWLock'     internal contention (buffer mapping, WAL and so on).
    wait_event_type NULL with state 'active'  on the CPU.

  Needs: PostgreSQL 10+. To see other users' queries you need to be a superuser
  or a member of pg_read_all_stats (or pg_monitor).
*/

SELECT
    pid,
    usename,
    datname,
    application_name,
    client_addr,
    state,
    wait_event_type,
    wait_event,
    pg_blocking_pids(pid)                       AS blocked_by,
    now() - query_start                         AS query_runtime,
    now() - xact_start                          AS transaction_runtime,
    backend_type,
    left(query, 500)                            AS query
FROM pg_stat_activity
WHERE state <> 'idle'
  AND pid <> pg_backend_pid()
ORDER BY query_start NULLS LAST;

/*
  Stopping a query:
    SELECT pg_cancel_backend(<pid>);     -- cancel the current query, keep the connection
    SELECT pg_terminate_backend(<pid>);  -- close the connection, rolling back its transaction

  Progress of long-running maintenance (PG 12+ for most of these):
    pg_stat_progress_vacuum, pg_stat_progress_create_index,
    pg_stat_progress_cluster, pg_stat_progress_analyze, pg_stat_progress_copy (14+)

  Showing the plan of a running query isn't built in. auto_explain logs plans of
  slow queries if you set auto_explain.log_min_duration.
*/
