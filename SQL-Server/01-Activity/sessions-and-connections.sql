/*
  Sessions and connections

  Use this when: you want to know who is connected, from where, using what, and
  whether anyone is sitting on an open transaction or hogging connections.

  What it tells you, one query per section:
    1. Connection count per login and per application.
    2. Every connection with its client details (protocol, driver, encryption,
       auth scheme). Handy for "is anything still using NTLM / unencrypted?"
    3. Idle sessions holding an open transaction. These are the usual cause of
       blocking that "comes from nowhere" and of a transaction log that won't
       truncate.
    4. Cursors that have been open for more than 5 minutes.
    5. The last statement a given session ran (set @session_id).

  Needs: SQL Server 2016+ for section 5. VIEW SERVER STATE.
*/

-- 1. Connection counts. A login or app with hundreds of connections usually
--    means a connection pool leak or pool size set too high.
SELECT
    s.login_name,
    s.program_name,
    s.host_name,
    COUNT(*)                         AS session_count,
    SUM(CASE WHEN s.status = 'sleeping' THEN 1 ELSE 0 END) AS sleeping
FROM sys.dm_exec_sessions AS s
WHERE s.is_user_process = 1
GROUP BY s.login_name, s.program_name, s.host_name
ORDER BY session_count DESC;

-- 2. Connection details per session
SELECT
    c.session_id,
    s.login_name,
    s.host_name,
    c.client_net_address,
    s.program_name,
    s.client_interface_name,
    c.net_transport,
    c.protocol_type,
    CONVERT(varbinary(4), c.protocol_version) AS tds_version_hex,
    c.encrypt_option,
    c.auth_scheme,
    c.connect_time,
    s.last_request_end_time
FROM sys.dm_exec_connections AS c
JOIN sys.dm_exec_sessions AS s
    ON s.session_id = c.session_id
ORDER BY s.login_name, s.program_name;

-- 3. Idle sessions with an open transaction. Kill with care: the transaction
--    rolls back, and a big one can take as long to roll back as it took to run.
SELECT
    s.session_id,
    s.login_name,
    s.host_name,
    s.program_name,
    s.open_transaction_count,
    at.transaction_begin_time,
    DATEDIFF(SECOND, at.transaction_begin_time, SYSDATETIME()) AS open_for_s,
    s.last_request_end_time,
    t.text AS last_sql
FROM sys.dm_exec_sessions AS s
JOIN sys.dm_tran_session_transactions AS st
    ON st.session_id = s.session_id
JOIN sys.dm_tran_active_transactions AS at
    ON at.transaction_id = st.transaction_id
LEFT JOIN sys.dm_exec_connections AS c
    ON c.session_id = s.session_id
OUTER APPLY sys.dm_exec_sql_text(c.most_recent_sql_handle) AS t
WHERE NOT EXISTS (SELECT 1 FROM sys.dm_exec_requests AS r WHERE r.session_id = s.session_id)
ORDER BY at.transaction_begin_time;

-- 4. Long-lived cursors
SELECT
    c.session_id,
    s.login_name,
    c.name AS cursor_name,
    c.creation_time,
    DATEDIFF(MINUTE, c.creation_time, SYSDATETIME()) AS open_for_min,
    c.properties
FROM sys.dm_exec_cursors(0) AS c
JOIN sys.dm_exec_sessions AS s
    ON s.session_id = c.session_id
WHERE c.creation_time < DATEADD(MINUTE, -5, SYSDATETIME())
ORDER BY c.creation_time;

-- 5. What did a particular session last send?
DECLARE @session_id int = NULL;   -- set this

SELECT s.session_id, s.login_name, s.status, ib.event_type, ib.event_info
FROM sys.dm_exec_sessions AS s
CROSS APPLY sys.dm_exec_input_buffer(s.session_id, NULL) AS ib
WHERE s.session_id = @session_id;
