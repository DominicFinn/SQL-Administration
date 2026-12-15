/*
  Duplicate and overlapping indexes

  Use this when: tidying up indexes on a schema that's grown organically.

  Two queries:
    1. Exact duplicates: same table, same columns in the same order, same
       expressions, same predicate (for partial indexes), same operator classes.
       Keep one (the one backing a constraint, if either is).
    2. Left-prefix overlaps: an index on (a) when there's also one on (a, b).
       The (a, b) index can serve queries on a alone, so the narrower one is
       usually redundant. Check it isn't unique and isn't partial before
       dropping it.

  Run in the database you care about.
*/

-- 1. Exact duplicates
SELECT
    indrelid::regclass                                   AS table_name,
    array_agg(indexrelid::regclass ORDER BY indexrelid)  AS duplicate_indexes,
    pg_size_pretty(sum(pg_relation_size(indexrelid)))    AS total_size
FROM pg_index
GROUP BY indrelid, indkey::text, indclass::text, indcollation::text,
         COALESCE(pg_get_expr(indexprs, indrelid), ''),
         COALESCE(pg_get_expr(indpred, indrelid), '')
HAVING count(*) > 1;

-- 2. Left-prefix overlaps
SELECT
    a.indrelid::regclass              AS table_name,
    a.indexrelid::regclass            AS narrower_index,
    pg_get_indexdef(a.indexrelid)     AS narrower_def,
    b.indexrelid::regclass            AS wider_index,
    pg_get_indexdef(b.indexrelid)     AS wider_def,
    a.indisunique                     AS narrower_is_unique
FROM pg_index AS a
JOIN pg_index AS b
    ON b.indrelid = a.indrelid
   AND b.indexrelid <> a.indexrelid
   AND b.indnkeyatts > a.indnkeyatts   -- key columns only (PG 11+)
   AND (b.indkey::int2[])[0:a.indnkeyatts - 1] = (a.indkey::int2[])[0:a.indnkeyatts - 1]
JOIN pg_class AS c ON c.oid = a.indrelid
JOIN pg_namespace AS n ON n.oid = c.relnamespace
WHERE a.indexprs IS NULL AND b.indexprs IS NULL
  AND a.indpred IS NULL AND b.indpred IS NULL
  AND n.nspname NOT IN ('pg_catalog', 'information_schema')
ORDER BY table_name, narrower_index;
