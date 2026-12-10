/*
  Connections and idle transactions

  Use this when: you're near max_connections, an app is leaking connections, or
  something is holding a transaction open.

  What it tells you:
    1. How close you are to max_connections.
    2. Connections grouped by user, database, application and state.
    3. Sessions that are idle in a transaction, oldest first. These hold locks
       and stop vacuum from removing dead rows anywhere in the database, so a
       long one causes bloat across every table.

  Each PostgreSQL connection is a whole OS process with its own memory, so
  hundreds of mostly-idle connections are expensive. If you're seeing that, put
  a connection pooler (PgBouncer, or the one built into your platform) in front.

  Settings that protect you from forgotten transactions:
    idle_in_transaction_session_timeout = '10min'
    idle_session_timeout = '1h'          (PG 14+)
    statement_timeout                    (per role or per app, not globally)

  Needs: pg_read_all_stats or superuser to see other users' details.
*/

-- 1. Headroom
SELECT
    count(*)                                              AS connections,
    current_setting('max_connections')::int               AS max_connections,
    current_setting('superuser_reserved_connections')::int AS reserved_for_superuser,
    round(100.0 * count(*) / current_setting('max_connections')::int, 1) AS pct_used
FROM pg_stat_activity;

-- 2. Who's connected
SELECT usename, datname, application_name, client_addr, state, count(*) AS connections
FROM pg_stat_activity
WHERE backend_type = 'client backend'
GROUP BY usename, datname, application_name, client_addr, state
ORDER BY connections DESC;

-- 3. Idle in transaction
SELECT
    pid,
    usename,
    datname,
    application_name,
    client_addr,
    now() - xact_start    AS transaction_age,
    now() - state_change  AS idle_for,
    left(query, 300)      AS last_query
FROM pg_stat_activity
WHERE state IN ('idle in transaction', 'idle in transaction (aborted)')
ORDER BY xact_start;
