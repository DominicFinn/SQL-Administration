/*
  Blocking: who is waiting on whom

  Use this when: queries are hanging, or something like an ALTER TABLE won't
  finish.

  What it tells you:
    1. Every blocked session, alongside the session(s) blocking it.
    2. Every lock that is not granted, with the relation it's on.

  Classic trap: an ALTER TABLE needs an ACCESS EXCLUSIVE lock. While it waits
  behind a long-running SELECT, every new query on that table queues behind the
  ALTER, and the table looks completely locked. When running migrations, set a
  lock timeout so the ALTER gives up instead of taking the app down:
    SET lock_timeout = '5s';

  Needs: PostgreSQL 9.6+ (pg_blocking_pids). pg_read_all_stats to see other
  users' queries.
*/

-- 1. Blocked and blocking sessions
SELECT
    blocked.pid                          AS blocked_pid,
    blocked.usename                      AS blocked_user,
    now() - blocked.query_start          AS blocked_for,
    left(blocked.query, 200)             AS blocked_query,
    blocking.pid                         AS blocking_pid,
    blocking.usename                     AS blocking_user,
    blocking.state                       AS blocking_state,
    now() - blocking.xact_start          AS blocking_xact_age,
    left(blocking.query, 200)            AS blocking_query
FROM pg_stat_activity AS blocked
JOIN LATERAL unnest(pg_blocking_pids(blocked.pid)) AS b(pid) ON true
JOIN pg_stat_activity AS blocking ON blocking.pid = b.pid
ORDER BY blocked.query_start;

-- 2. Locks waiting to be granted
SELECT
    l.pid,
    l.locktype,
    l.mode,
    l.relation::regclass  AS relation,
    a.usename,
    now() - a.query_start AS waiting_for,
    left(a.query, 200)    AS query
FROM pg_locks AS l
JOIN pg_stat_activity AS a ON a.pid = l.pid
WHERE NOT l.granted
ORDER BY a.query_start;
