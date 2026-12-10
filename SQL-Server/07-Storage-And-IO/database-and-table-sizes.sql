/*
  Database, file and table sizes

  Use this when: disks are filling up, you need to know what's big, or you're
  checking whether a shrink is worth it (usually it isn't, the files just grow
  back and the shrink fragments every index).

  What it tells you:
    1. Every database file with size, space used, free space and autogrowth.
       Percentage growth on big files and tiny fixed growth (1 MB) are both
       worth fixing; a fixed growth of 256 MB to 1 GB is a sensible default.
    2. The biggest tables in the current database, split into data and index.

  Needs: VIEW ANY DEFINITION for section 1 across databases.
*/

-- 1. Files in every database (free space is only accurate for the current db,
--    so run it in each database you care about, or use the size columns only)
SELECT
    DB_NAME(mf.database_id)                 AS database_name,
    mf.name                                 AS logical_name,
    mf.type_desc,
    mf.physical_name,
    mf.size * 8 / 1024                      AS size_mb,
    CASE WHEN mf.database_id = DB_ID()
         THEN FILEPROPERTY(mf.name, 'SpaceUsed') * 8 / 1024 END        AS used_mb,
    CASE WHEN mf.database_id = DB_ID()
         THEN (mf.size - FILEPROPERTY(mf.name, 'SpaceUsed')) * 8 / 1024 END AS free_mb,
    CASE mf.is_percent_growth
         WHEN 1 THEN CAST(mf.growth AS varchar(10)) + '%'
         ELSE CAST(mf.growth * 8 / 1024 AS varchar(10)) + ' MB' END     AS autogrowth,
    CASE mf.max_size WHEN -1 THEN 'unlimited'
         ELSE CAST(CAST(mf.max_size AS bigint) * 8 / 1024 AS varchar(20)) + ' MB' END AS max_size
FROM sys.master_files AS mf
ORDER BY size_mb DESC;

-- Log space used in every database
SELECT * FROM sys.dm_db_log_space_usage;  -- current database
-- DBCC SQLPERF(LOGSPACE);                -- all databases

-- 2. Biggest tables in the current database
SELECT TOP (50)
    s.name + '.' + o.name                                                     AS table_name,
    SUM(CASE WHEN ps.index_id IN (0, 1) THEN ps.row_count ELSE 0 END)         AS row_count,
    SUM(ps.reserved_page_count) * 8 / 1024                                    AS reserved_mb,
    SUM(CASE WHEN ps.index_id IN (0, 1) THEN ps.used_page_count ELSE 0 END) * 8 / 1024 AS data_mb,
    SUM(CASE WHEN ps.index_id > 1 THEN ps.used_page_count ELSE 0 END) * 8 / 1024       AS index_mb
FROM sys.dm_db_partition_stats AS ps
JOIN sys.objects AS o ON o.object_id = ps.object_id
JOIN sys.schemas AS s ON s.schema_id = o.schema_id
WHERE o.is_ms_shipped = 0
GROUP BY s.name, o.name
ORDER BY reserved_mb DESC;
