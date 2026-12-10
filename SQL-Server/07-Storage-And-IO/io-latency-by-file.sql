/*
  IO latency and volume by database file

  Use this when: you suspect storage is the bottleneck (lots of PAGEIOLATCH or
  WRITELOG waits), or you're planning where to put databases.

  What it tells you: for every data and log file, reads, writes, bytes and the
  average latency per read and per write since startup. Then the same rolled up
  per drive.

  Rough guide for average latency:
    data files: under 10 ms good, 10-20 ok, over 20 worth investigating
    log files:  under 2-5 ms good; WRITELOG waits climb quickly above that
  On modern SSD/NVMe you'd expect well under these.

  These are averages since startup, so a nightly ETL can drag the numbers up.
  Snapshot twice and diff to measure a specific window.

  Needs: VIEW SERVER STATE.
*/

SELECT
    DB_NAME(vfs.database_id)                 AS database_name,
    mf.name                                  AS logical_name,
    mf.type_desc                             AS file_type,
    mf.physical_name,
    vfs.size_on_disk_bytes / 1048576         AS size_mb,
    vfs.num_of_reads,
    vfs.num_of_bytes_read / 1048576          AS mb_read,
    CAST(1.0 * vfs.io_stall_read_ms  / NULLIF(vfs.num_of_reads, 0)  AS decimal(10,1)) AS avg_read_ms,
    vfs.num_of_writes,
    vfs.num_of_bytes_written / 1048576       AS mb_written,
    CAST(1.0 * vfs.io_stall_write_ms / NULLIF(vfs.num_of_writes, 0) AS decimal(10,1)) AS avg_write_ms,
    vfs.io_stall / 1000                      AS total_stall_s
FROM sys.dm_io_virtual_file_stats(NULL, NULL) AS vfs
JOIN sys.master_files AS mf
    ON mf.database_id = vfs.database_id
   AND mf.file_id = vfs.file_id
ORDER BY vfs.io_stall DESC;

-- Per drive / volume
SELECT
    vs.volume_mount_point,
    SUM(vfs.num_of_reads)                     AS reads,
    SUM(vfs.num_of_writes)                    AS writes,
    CAST(1.0 * SUM(vfs.io_stall_read_ms)  / NULLIF(SUM(vfs.num_of_reads), 0)  AS decimal(10,1)) AS avg_read_ms,
    CAST(1.0 * SUM(vfs.io_stall_write_ms) / NULLIF(SUM(vfs.num_of_writes), 0) AS decimal(10,1)) AS avg_write_ms,
    MAX(vs.total_bytes) / 1073741824          AS volume_gb,
    MAX(vs.available_bytes) / 1073741824      AS free_gb
FROM sys.dm_io_virtual_file_stats(NULL, NULL) AS vfs
CROSS APPLY sys.dm_os_volume_stats(vfs.database_id, vfs.file_id) AS vs
GROUP BY vs.volume_mount_point
ORDER BY vs.volume_mount_point;
