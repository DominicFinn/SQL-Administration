/*
  Index health: invalid indexes, missing foreign key indexes, index bloat

  Use this when: doing a general check of a database's indexes.

  What it tells you:
    1. Invalid indexes. Left behind when CREATE INDEX CONCURRENTLY or REINDEX
       CONCURRENTLY fails. They're maintained on every write but never used.
       Drop and recreate them.
    2. Foreign keys with no index on the referencing columns. PostgreSQL doesn't
       create these automatically. Without one, every DELETE or key UPDATE on the
       parent table scans the whole child table, and joins on the key can't use
       an index.
    3. Index bloat, using pgstatindex. Needs CREATE EXTENSION pgstattuple, and
       reads the whole index, so pick specific indexes rather than running it on
       everything. avg_leaf_density well below 90% (the default fillfactor) on a
       big index means REINDEX CONCURRENTLY (PG 12+) would reclaim space.
*/

-- 1. Invalid indexes
SELECT indexrelid::regclass AS index_name, indrelid::regclass AS table_name
FROM pg_index
WHERE NOT indisvalid;

-- 2. Foreign keys without a supporting index
SELECT
    c.conrelid::regclass                AS table_name,
    c.conname                           AS foreign_key,
    pg_get_constraintdef(c.oid)         AS definition,
    pg_size_pretty(pg_relation_size(c.conrelid)) AS table_size
FROM pg_constraint AS c
WHERE c.contype = 'f'
  AND NOT EXISTS (
      SELECT 1
      FROM pg_index AS i
      WHERE i.indrelid = c.conrelid
        AND (i.indkey::int2[])[0:cardinality(c.conkey) - 1] @> c.conkey
        AND (i.indkey::int2[])[0:cardinality(c.conkey) - 1] <@ c.conkey
  )
ORDER BY pg_relation_size(c.conrelid) DESC;

-- 3. Bloat for one index (needs pgstattuple)
-- CREATE EXTENSION IF NOT EXISTS pgstattuple;
-- SELECT * FROM pgstatindex('public.your_index_name');
-- REINDEX INDEX CONCURRENTLY public.your_index_name;
