/*
  Unused (or barely used) indexes

  Use this when: you want to find indexes that cost more than they give.

  Every nonclustered index is updated on every INSERT, DELETE and on UPDATEs that
  touch its columns. If it's never read, that's pure overhead: slower writes,
  more disk, more memory, longer maintenance and backups.

  How to read it: user_updates high and reads (seeks + scans + lookups) at or
  near zero is a candidate for dropping.

  Before dropping anything:
    - Usage stats reset when the instance restarts (and on older versions when
      the index is rebuilt). Check sqlserver_start_time at the bottom. A
      month-end or year-end report may use an index that looks dead most of the
      year.
    - On an Availability Group, check the readable secondaries as well, since
      their reads aren't recorded on the primary.
    - Script the index out first so you can put it back.

  Run in the database you care about. Needs: VIEW SERVER STATE.
*/

SELECT
    s.name                                            AS schema_name,
    o.name                                            AS table_name,
    i.name                                            AS index_name,
    i.index_id,
    ISNULL(us.user_seeks, 0)                          AS user_seeks,
    ISNULL(us.user_scans, 0)                          AS user_scans,
    ISNULL(us.user_lookups, 0)                        AS user_lookups,
    ISNULL(us.user_updates, 0)                        AS user_updates,
    us.last_user_seek,
    us.last_user_scan,
    ps.row_count,
    ps.size_mb,
    'DROP INDEX ' + QUOTENAME(i.name) + ' ON ' + QUOTENAME(s.name) + '.' + QUOTENAME(o.name) + ';' AS drop_statement
FROM sys.indexes AS i
JOIN sys.objects AS o ON o.object_id = i.object_id
JOIN sys.schemas AS s ON s.schema_id = o.schema_id
LEFT JOIN sys.dm_db_index_usage_stats AS us
    ON us.object_id = i.object_id
   AND us.index_id = i.index_id
   AND us.database_id = DB_ID()
CROSS APPLY (
    SELECT SUM(p.row_count) AS row_count,
           SUM(p.used_page_count) * 8 / 1024 AS size_mb
    FROM sys.dm_db_partition_stats AS p
    WHERE p.object_id = i.object_id AND p.index_id = i.index_id
) AS ps
WHERE o.is_ms_shipped = 0
  AND o.type = 'U'
  AND i.type_desc = 'NONCLUSTERED'
  AND i.is_primary_key = 0
  AND i.is_unique_constraint = 0
  AND i.is_unique = 0          -- unique indexes enforce rules even if never read
ORDER BY (ISNULL(us.user_seeks, 0) + ISNULL(us.user_scans, 0) + ISNULL(us.user_lookups, 0)) ASC,
         ISNULL(us.user_updates, 0) DESC;

SELECT sqlserver_start_time AS usage_stats_since FROM sys.dm_os_sys_info;
