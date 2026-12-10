/*
  Index fragmentation, with generated fix statements

  Use this when: you want to see fragmentation for one database and fix a few
  indexes by hand.

  For regular maintenance don't use this, use Ola Hallengren's IndexOptimize
  (see ../08-Maintenance/README.md). It does the same job, logs what it did, and
  handles the edge cases.

  On fragmentation in general: on SSDs and SANs, logical fragmentation matters
  far less than it did on spinning disks, and a lot of rebuild jobs burn IO and
  log space for little gain. Page density (avg_page_space_used_in_percent) is
  usually the more useful number, because half-empty pages waste memory. Up to
  date statistics matter more than either; a rebuild "fixing" performance is
  very often the statistics update it does as a side effect.

  Thresholds below are the traditional ones (reorganise 5-30%, rebuild > 30%)
  and only consider indexes over 1,000 pages. Smaller ones aren't worth it.

  Mode: 'LIMITED' is fast but doesn't return page density. 'SAMPLED' reads 1% of
  pages and does. 'DETAILED' reads everything and can take a long time on big
  databases.

  Run in the database you care about. Needs: VIEW DATABASE STATE.
*/

DECLARE @min_pages int = 1000,
        @min_frag  float = 5.0,
        @rebuild_at float = 30.0;

SELECT
    s.name                                 AS schema_name,
    o.name                                 AS table_name,
    i.name                                 AS index_name,
    ps.index_type_desc,
    ps.partition_number,
    ps.page_count,
    CAST(ps.avg_fragmentation_in_percent AS decimal(5,1))    AS fragmentation_pct,
    CAST(ps.avg_page_space_used_in_percent AS decimal(5,1))  AS page_density_pct,
    i.fill_factor,
    'ALTER INDEX ' + QUOTENAME(i.name) + ' ON ' + QUOTENAME(s.name) + '.' + QUOTENAME(o.name)
        + CASE WHEN ps.avg_fragmentation_in_percent >= @rebuild_at
               THEN ' REBUILD'   -- add WITH (ONLINE = ON) on Enterprise / Azure
               ELSE ' REORGANIZE' END
        + CASE WHEN p.partition_count > 1
               THEN ' PARTITION = ' + CAST(ps.partition_number AS varchar(10)) ELSE '' END
        + ';'                              AS fix_statement
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'SAMPLED') AS ps
JOIN sys.indexes AS i ON i.object_id = ps.object_id AND i.index_id = ps.index_id
JOIN sys.objects AS o ON o.object_id = ps.object_id
JOIN sys.schemas AS s ON s.schema_id = o.schema_id
CROSS APPLY (SELECT COUNT(*) AS partition_count FROM sys.partitions AS pp
             WHERE pp.object_id = i.object_id AND pp.index_id = i.index_id) AS p
WHERE ps.index_id > 0                      -- skip heaps
  AND ps.alloc_unit_type_desc = 'IN_ROW_DATA'
  AND ps.page_count >= @min_pages
  AND ps.avg_fragmentation_in_percent >= @min_frag
ORDER BY ps.page_count DESC;

/*
  Heaps (tables without a clustered index) can't be reorganised, and suffer
  from forwarded records instead. Find them with:

  SELECT OBJECT_NAME(object_id) AS table_name, forwarded_record_count, page_count
  FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'DETAILED')
  WHERE index_id = 0 AND forwarded_record_count > 0;

  ALTER TABLE <table> REBUILD fixes them. Adding a clustered index is usually
  the better answer.
*/
