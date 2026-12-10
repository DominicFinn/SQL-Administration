/*
  Server-level access: logins, server roles and risky settings

  Use this when: auditing a server, or you've inherited one and want to know who
  can do what. Anyone in sysadmin can do anything, including read every
  database, so that list should be short and you should recognise every name.

  What it tells you:
    1. Members of each fixed and custom server role.
    2. Logins with server-level permissions granted directly (CONTROL SERVER is
       effectively sysadmin).
    3. SQL logins with weak password settings, disabled logins and logins whose
       password has never changed.
    4. Database users with no matching login (orphaned users), current database.

  Needs: VIEW ANY DEFINITION / securityadmin to see everything.
*/

-- 1. Server role membership
SELECT r.name AS server_role, m.name AS login_name, m.type_desc, m.is_disabled
FROM sys.server_role_members AS rm
JOIN sys.server_principals AS r ON r.principal_id = rm.role_principal_id
JOIN sys.server_principals AS m ON m.principal_id = rm.member_principal_id
ORDER BY CASE r.name WHEN 'sysadmin' THEN 0 ELSE 1 END, r.name, m.name;

-- 2. Server-level permissions granted directly
SELECT p.name AS login_name, p.type_desc, sp.permission_name, sp.state_desc
FROM sys.server_permissions AS sp
JOIN sys.server_principals AS p ON p.principal_id = sp.grantee_principal_id
WHERE p.name NOT LIKE '##%'
  AND sp.permission_name NOT IN ('CONNECT SQL', 'CONNECT')
ORDER BY CASE sp.permission_name WHEN 'CONTROL SERVER' THEN 0 ELSE 1 END, p.name;

-- 3. SQL logins and their password policy
SELECT
    name,
    is_disabled,
    is_policy_checked,
    is_expiration_checked,
    LOGINPROPERTY(name, 'PasswordLastSetTime') AS password_last_set,
    LOGINPROPERTY(name, 'IsLocked')            AS is_locked,
    create_date,
    default_database_name
FROM sys.sql_logins
WHERE name NOT LIKE '##%'
ORDER BY is_policy_checked, name;

-- 4. Orphaned users in the current database (SQL users whose login is missing,
--    typically after restoring a database onto a different server).
--    Fix with: ALTER USER [user] WITH LOGIN = [login];
SELECT dp.name AS user_name, dp.type_desc, dp.create_date
FROM sys.database_principals AS dp
LEFT JOIN sys.server_principals AS sp ON sp.sid = dp.sid
WHERE sp.sid IS NULL
  AND dp.type = 'S'
  AND dp.authentication_type_desc = 'INSTANCE'
  AND dp.name NOT IN ('guest', 'INFORMATION_SCHEMA', 'sys', 'dbo');
