/*
  Missing index suggestions

  Use this when: you want to see which indexes the optimiser wished it had.

  Treat these as hints. The DMVs don't consider indexes you already have, they
  happily suggest five near-identical indexes for the same table, the column
  order is just equality columns then inequality columns, and they never suggest
  filtered or columnstore indexes. Look at the suggestions for one table together,
  compare them with the existing indexes, and design one or two good indexes
  instead of creating everything on the list.

  The counters reset on restart and when the table's indexes change, so a
  quiet week can make a valuable index look pointless.

  Run in the database you care about.
  Needs: VIEW SERVER STATE. Originally based on a Pinal Dave script (2011).
*/

SELECT TOP (25)
    CAST(migs.avg_user_impact * (migs.user_seeks + migs.user_scans) AS bigint) AS estimated_benefit,
    migs.avg_user_impact      AS avg_improvement_pct,
    migs.user_seeks,
    migs.user_scans,
    migs.last_user_seek,
    mid.statement             AS table_name,
    mid.equality_columns,
    mid.inequality_columns,
    mid.included_columns,
    'CREATE INDEX ' + QUOTENAME('IX_' + OBJECT_NAME(mid.object_id, mid.database_id) + '_'
        + REPLACE(REPLACE(REPLACE(ISNULL(mid.equality_columns, '')
            + CASE WHEN mid.equality_columns IS NOT NULL AND mid.inequality_columns IS NOT NULL THEN '_' ELSE '' END
            + ISNULL(mid.inequality_columns, ''), ', ', '_'), '[', ''), ']', ''))
    + ' ON ' + mid.statement
    + ' (' + ISNULL(mid.equality_columns, '')
    + CASE WHEN mid.equality_columns IS NOT NULL AND mid.inequality_columns IS NOT NULL THEN ', ' ELSE '' END
    + ISNULL(mid.inequality_columns, '') + ')'
    + ISNULL(' INCLUDE (' + mid.included_columns + ')', '')
    + ';'                     AS create_statement
FROM sys.dm_db_missing_index_groups AS mig
JOIN sys.dm_db_missing_index_group_stats AS migs
    ON migs.group_handle = mig.index_group_handle
JOIN sys.dm_db_missing_index_details AS mid
    ON mid.index_handle = mig.index_handle
WHERE mid.database_id = DB_ID()
ORDER BY estimated_benefit DESC;
