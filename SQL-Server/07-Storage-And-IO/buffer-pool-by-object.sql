/*
  What's in the buffer pool (memory), by table and index

  Use this when: you want to know which tables and indexes are taking up memory.
  If one big table or a single index dominates, it's often being scanned when it
  should be sought.

  The first query is per database across the instance (cheap). The second is per
  object in the current database. On servers with a lot of memory
  sys.dm_os_buffer_descriptors is big and the second query can take a while.

  Based on a TechNet Gallery script. Needs: VIEW SERVER STATE.
*/

-- Memory per database
SELECT
    CASE database_id WHEN 32767 THEN 'ResourceDb' ELSE DB_NAME(database_id) END AS database_name,
    COUNT(*) * 8 / 1024 AS buffer_mb
FROM sys.dm_os_buffer_descriptors
GROUP BY database_id
ORDER BY buffer_mb DESC;

-- Memory per object in the current database
WITH buf AS (
    SELECT allocation_unit_id, COUNT(*) AS pages
    FROM sys.dm_os_buffer_descriptors
    WHERE database_id = DB_ID()
    GROUP BY allocation_unit_id
)
SELECT
    s.name + '.' + o.name             AS table_name,
    i.name                            AS index_name,
    i.type_desc                       AS index_type,
    SUM(buf.pages) * 8 / 1024         AS buffer_mb,
    SUM(au.total_pages) * 8 / 1024    AS total_size_mb,
    CAST(100.0 * SUM(buf.pages) / NULLIF(SUM(au.total_pages), 0) AS decimal(5,1)) AS pct_in_memory
FROM buf
JOIN sys.allocation_units AS au
    ON au.allocation_unit_id = buf.allocation_unit_id
JOIN sys.partitions AS p
    ON (au.type IN (1, 3) AND au.container_id = p.hobt_id)
    OR (au.type = 2 AND au.container_id = p.partition_id)
JOIN sys.objects AS o ON o.object_id = p.object_id
JOIN sys.schemas AS s ON s.schema_id = o.schema_id
JOIN sys.indexes AS i ON i.object_id = p.object_id AND i.index_id = p.index_id
WHERE o.is_ms_shipped = 0
GROUP BY s.name, o.name, i.name, i.type_desc
ORDER BY buffer_mb DESC;
