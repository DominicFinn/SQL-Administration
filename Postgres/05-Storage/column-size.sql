/*
  How much space each column takes in a table

  Use this when: a table is bigger than you expected and you want to know which
  column is responsible (it's usually a text, jsonb or bytea column).

  The main query reads the planner's statistics, so it's instant and gives
  the average width of each column. For measured sizes, pg_column_size gives the
  stored size of each value after compression. That reads every row, so on a big
  table use the TABLESAMPLE version at the bottom.

  Replace public.your_table throughout.
*/

-- One column against the table's total size
-- SELECT
--     pg_size_pretty(sum(pg_column_size(your_column)))  AS column_total,
--     avg(pg_column_size(your_column))::int              AS avg_bytes,
--     round(100.0 * sum(pg_column_size(your_column))
--           / pg_total_relation_size('public.your_table'), 1) AS pct_of_table
-- FROM public.your_table;

-- Every column, from the planner statistics (instant; run ANALYZE first if stale)
SELECT
    a.attname                                                       AS column_name,
    format_type(a.atttypid, a.atttypmod)                            AS data_type,
    s.avg_width                                                     AS planner_avg_width_bytes,
    s.null_frac
FROM pg_attribute AS a
LEFT JOIN pg_stats AS s
    ON s.schemaname = 'public' AND s.tablename = 'your_table' AND s.attname = a.attname
WHERE a.attrelid = 'public.your_table'::regclass
  AND a.attnum > 0
  AND NOT a.attisdropped
ORDER BY s.avg_width DESC NULLS LAST;

/*
  The query above uses the planner's statistics (from ANALYZE), which is
  instant. For measured sizes, generate one query per column with:

  SELECT string_agg(
      format('SELECT %L AS column_name, pg_size_pretty(sum(pg_column_size(%I))) AS total, avg(pg_column_size(%I))::int AS avg_bytes FROM %s TABLESAMPLE SYSTEM (1)',
             attname, attname, attname, attrelid::regclass),
      E'\nUNION ALL\n')
  FROM pg_attribute
  WHERE attrelid = 'public.your_table'::regclass AND attnum > 0 AND NOT attisdropped;

  then run the SQL it produces (in psql, end the query with \gexec instead of ;
  to run it directly). The totals are for the 1% sample, so multiply by 100.
*/
