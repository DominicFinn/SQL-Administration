/*
  Lock counts by database

  Use this when: you want a quick feel for lock volume across the instance.
  Large numbers of X (exclusive) or anything in WAIT status is worth a look.
  Follow up with locks-in-current-database.sql or blocking-chain.sql.

  Needs: VIEW SERVER STATE.
*/

SELECT
    DB_NAME(tl.resource_database_id) AS database_name,
    tl.resource_type,
    tl.request_mode,
    tl.request_status,
    COUNT(*) AS lock_count
FROM sys.dm_tran_locks AS tl
GROUP BY tl.resource_database_id, tl.resource_type, tl.request_mode, tl.request_status
ORDER BY lock_count DESC;
