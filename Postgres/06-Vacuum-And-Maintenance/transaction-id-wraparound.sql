/*
  Transaction ID wraparound

  Use this when: doing a health check, or you've seen "database is not accepting
  commands to avoid wraparound data loss" in the logs (in which case it's urgent).

  Why it matters: PostgreSQL transaction IDs are 32-bit. Every row has to be
  "frozen" by vacuum before its transaction ID is about 2 billion transactions
  old. If that doesn't happen, the database stops accepting writes to protect
  itself. Autovacuum normally handles this with anti-wraparound vacuums, but a
  long-running transaction, an abandoned replication slot or a very busy
  database can let it fall behind.

  How to read it: pct_towards_wraparound under 50% is fine. Autovacuum starts
  forcing freeze vacuums at autovacuum_freeze_max_age (default 200 million,
  roughly 10%). Over 50% means something is blocking those vacuums. Find it
  with section 3 of vacuum-health.sql.
*/

-- Per database
SELECT
    datname,
    age(datfrozenxid)                                            AS xid_age,
    round(100.0 * age(datfrozenxid) / 2147483647, 1)             AS pct_towards_wraparound,
    current_setting('autovacuum_freeze_max_age')::bigint         AS autovacuum_freeze_max_age
FROM pg_database
ORDER BY age(datfrozenxid) DESC;

-- Oldest tables in the current database
SELECT
    c.oid::regclass                                  AS table_name,
    age(c.relfrozenxid)                              AS xid_age,
    round(100.0 * age(c.relfrozenxid) / 2147483647, 1) AS pct_towards_wraparound,
    pg_size_pretty(pg_total_relation_size(c.oid))    AS total_size
FROM pg_class AS c
WHERE c.relkind IN ('r', 'm', 't')
ORDER BY age(c.relfrozenxid) DESC
LIMIT 20;

-- To freeze one table by hand:
-- VACUUM (FREEZE, VERBOSE) the_table;
