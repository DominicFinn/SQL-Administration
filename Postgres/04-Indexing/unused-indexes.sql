/*
  Unused indexes

  Use this when: you want to find indexes that slow down writes and take up
  space without ever being read.

  Every index has to be updated on INSERT, on DELETE (via vacuum), and on UPDATE
  unless the update is HOT. Unused indexes also stop updates from being HOT.

  Before dropping:
    - idx_scan counts since the last stats reset. Check stats_reset at the
      bottom covers a full business cycle.
    - Stats are per server. If you have read replicas, check them too, since
      reads there aren't counted on the primary.
    - Unique and primary key indexes enforce constraints even if never scanned,
      so they're excluded.
    - DROP INDEX CONCURRENTLY avoids locking the table.

  Run in the database you care about.
*/

SELECT
    s.schemaname || '.' || s.relname                    AS table_name,
    s.indexrelname                                      AS index_name,
    s.idx_scan,
    pg_size_pretty(pg_relation_size(s.indexrelid))      AS index_size,
    pg_relation_size(s.indexrelid)                      AS index_bytes,
    'DROP INDEX CONCURRENTLY ' || quote_ident(s.schemaname) || '.' || quote_ident(s.indexrelname) || ';' AS drop_statement
FROM pg_stat_user_indexes AS s
JOIN pg_index AS i ON i.indexrelid = s.indexrelid
WHERE s.idx_scan = 0
  AND NOT i.indisunique
  AND NOT i.indisprimary
  AND NOT EXISTS (SELECT 1 FROM pg_constraint AS c WHERE c.conindid = s.indexrelid)
ORDER BY pg_relation_size(s.indexrelid) DESC;

SELECT stats_reset FROM pg_stat_database WHERE datname = current_database();
