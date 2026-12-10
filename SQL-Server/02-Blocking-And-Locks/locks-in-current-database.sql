/*
  Locks in the current database

  Use this when: you need to see exactly which objects are locked, by whom and
  in what mode. Good for watching lock escalation during a big UPDATE/DELETE,
  or seeing what an index rebuild or DBCC actually takes.

  Run it in the database you care about. Shared (S) locks are filtered out by
  default because there are usually thousands of them; remove that line if you
  need them.

  Needs: VIEW SERVER STATE. Lock modes are explained in ../02-Blocking-And-Locks/README.md.
*/

SELECT
    tl.request_session_id      AS session_id,
    es.login_name,
    es.host_name,
    es.program_name,
    tl.resource_type,
    COALESCE(obj.name, parobj.name) AS object_name,
    paridx.name                AS index_name,
    tl.resource_description,
    tl.request_mode,
    tl.request_status,          -- GRANT, WAIT or CONVERT
    tl.request_owner_type,
    tat.name                   AS transaction_name,
    tat.transaction_begin_time,
    DATEDIFF(SECOND, tat.transaction_begin_time, SYSDATETIME()) AS transaction_age_s
FROM sys.dm_tran_locks AS tl
JOIN sys.dm_exec_sessions AS es
    ON es.session_id = tl.request_session_id
LEFT JOIN sys.dm_tran_active_transactions AS tat
    ON tat.transaction_id = tl.request_owner_id
   AND tl.request_owner_type = 'TRANSACTION'
LEFT JOIN sys.objects AS obj
    ON obj.object_id = tl.resource_associated_entity_id
   AND tl.resource_type = 'OBJECT'
LEFT JOIN sys.partitions AS par
    ON par.hobt_id = tl.resource_associated_entity_id
   AND tl.resource_type IN ('PAGE', 'KEY', 'RID', 'HOBT')
LEFT JOIN sys.objects AS parobj
    ON parobj.object_id = par.object_id
LEFT JOIN sys.indexes AS paridx
    ON paridx.object_id = par.object_id
   AND paridx.index_id = par.index_id
WHERE tl.resource_database_id = DB_ID()
  AND tl.request_session_id <> @@SPID
  AND tl.request_mode <> 'S'          -- remove to include shared locks
ORDER BY tl.request_status DESC, object_name, tl.request_mode;
