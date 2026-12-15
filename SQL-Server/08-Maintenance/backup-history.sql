/*
  Last backup per database

  Use this when: checking backups are actually happening. Run it on any server
  you've just inherited.

  What it tells you: the most recent full, differential and log backup for each
  database, and flags the gaps:
    - no full backup in the last 7 days
    - FULL recovery model with no log backup in the last hour. That database's
      log will grow until the disk fills, and you can't do point-in-time
      restores.

  A backup you've never restored isn't a backup. Test restores regularly.

  Needs: SELECT on msdb.
*/

WITH last_backup AS (
    SELECT
        database_name,
        MAX(CASE WHEN type = 'D' THEN backup_finish_date END) AS last_full,
        MAX(CASE WHEN type = 'I' THEN backup_finish_date END) AS last_diff,
        MAX(CASE WHEN type = 'L' THEN backup_finish_date END) AS last_log
    FROM msdb.dbo.backupset
    WHERE is_copy_only = 0
    GROUP BY database_name
)
SELECT
    d.name AS database_name,
    d.recovery_model_desc,
    d.state_desc,
    lb.last_full,
    lb.last_diff,
    lb.last_log,
    CASE
        WHEN d.name = 'tempdb' THEN ''
        WHEN lb.last_full IS NULL THEN 'NEVER BACKED UP'
        WHEN lb.last_full < DATEADD(DAY, -7, GETDATE()) THEN 'No full backup in 7 days'
        WHEN d.recovery_model_desc <> 'SIMPLE'
         AND ISNULL(lb.last_log, '19000101') < DATEADD(HOUR, -1, GETDATE()) THEN 'FULL recovery, no recent log backup'
        ELSE ''
    END AS problem
FROM sys.databases AS d
LEFT JOIN last_backup AS lb ON lb.database_name = d.name
ORDER BY problem DESC, d.name;

-- Recent backups with size and duration
SELECT TOP (100)
    bs.database_name,
    CASE bs.type WHEN 'D' THEN 'Full' WHEN 'I' THEN 'Diff' WHEN 'L' THEN 'Log' ELSE bs.type END AS backup_type,
    bs.backup_start_date,
    DATEDIFF(SECOND, bs.backup_start_date, bs.backup_finish_date) AS duration_s,
    CAST(bs.backup_size / 1048576.0 AS decimal(12,1))            AS size_mb,
    CAST(bs.compressed_backup_size / 1048576.0 AS decimal(12,1)) AS compressed_mb,
    bmf.physical_device_name
FROM msdb.dbo.backupset AS bs
JOIN msdb.dbo.backupmediafamily AS bmf ON bmf.media_set_id = bs.media_set_id
ORDER BY bs.backup_start_date DESC;
