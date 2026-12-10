/*
  Who has what permissions in this database

  Use this when: auditing access, answering "who can see this table?", or
  cleaning up before handing a database over.

  Run it in the database you care about. It returns three sets, unioned:
    1. Permissions granted (or denied) directly to a user.
    2. Permissions a user gets through a database role.
    3. Permissions granted to public, which every user gets.

  Columns:
    user_name          The login name for Windows/Entra users and groups, or the
                       database user name for SQL and contained users.
    user_type          SQL user, Windows user, Windows group, Entra user/group.
    database_user_name The user as defined in this database (can differ from
                       the login name).
    role_name          NULL for direct grants, otherwise the role it came through.
    permission_type    SELECT, EXECUTE, CONNECT, CONTROL and so on.
    permission_state   GRANT, DENY or GRANT_WITH_GRANT_OPTION.
    object_type / object_name / column_name
                       What it's on. Blank for database-level permissions.

  Fixed roles (db_owner, db_datareader, db_datawriter and so on) have implied
  permissions that don't appear in sys.database_permissions, so a member of
  db_owner shows the role but no permission rows. Read role membership
  as well as the permission rows.

  Server-level access (sysadmin and friends) is in server-roles-and-logins.sql.

  Originally from a widely shared script (author unknown). Fixed: it used
  sys.login_token, which only knows about your own login, so Windows user names
  came back blank for everyone else.
*/

WITH principal_type AS (
    SELECT * FROM (VALUES
        ('S', 'SQL user'), ('U', 'Windows user'), ('G', 'Windows group'),
        ('E', 'Entra user'), ('X', 'Entra group'), ('C', 'Certificate user'), ('K', 'Asymmetric key user')
    ) AS t (type, type_desc)
)
-- 1. Direct grants
SELECT
    ISNULL(sp.name, dp.name)   AS user_name,
    pt.type_desc               AS user_type,
    dp.name                    AS database_user_name,
    CAST(NULL AS sysname)      AS role_name,
    perm.permission_name       AS permission_type,
    perm.state_desc            AS permission_state,
    obj.type_desc              AS object_type,
    OBJECT_SCHEMA_NAME(perm.major_id) + '.' + OBJECT_NAME(perm.major_id) AS object_name,
    col.name                   AS column_name
FROM sys.database_principals AS dp
JOIN principal_type AS pt ON pt.type = dp.type
LEFT JOIN sys.server_principals AS sp ON sp.sid = dp.sid
LEFT JOIN sys.database_permissions AS perm ON perm.grantee_principal_id = dp.principal_id
LEFT JOIN sys.objects AS obj ON obj.object_id = perm.major_id AND perm.class = 1
LEFT JOIN sys.columns AS col ON col.object_id = perm.major_id AND col.column_id = perm.minor_id AND perm.class = 1

UNION ALL

-- 2. Through a database role
SELECT
    ISNULL(sp.name, member.name),
    pt.type_desc,
    member.name,
    role.name,
    perm.permission_name,
    perm.state_desc,
    obj.type_desc,
    OBJECT_SCHEMA_NAME(perm.major_id) + '.' + OBJECT_NAME(perm.major_id),
    col.name
FROM sys.database_role_members AS drm
JOIN sys.database_principals AS role   ON role.principal_id = drm.role_principal_id
JOIN sys.database_principals AS member ON member.principal_id = drm.member_principal_id
JOIN principal_type AS pt ON pt.type = member.type
LEFT JOIN sys.server_principals AS sp ON sp.sid = member.sid
LEFT JOIN sys.database_permissions AS perm ON perm.grantee_principal_id = role.principal_id
LEFT JOIN sys.objects AS obj ON obj.object_id = perm.major_id AND perm.class = 1
LEFT JOIN sys.columns AS col ON col.object_id = perm.major_id AND col.column_id = perm.minor_id AND perm.class = 1

UNION ALL

-- 3. Granted to public (everyone), user objects only
SELECT
    '{All users}',
    '{All users}',
    '{All users}',
    role.name,
    perm.permission_name,
    perm.state_desc,
    obj.type_desc,
    OBJECT_SCHEMA_NAME(perm.major_id) + '.' + OBJECT_NAME(perm.major_id),
    col.name
FROM sys.database_principals AS role
JOIN sys.database_permissions AS perm ON perm.grantee_principal_id = role.principal_id
JOIN sys.objects AS obj ON obj.object_id = perm.major_id AND perm.class = 1
LEFT JOIN sys.columns AS col ON col.object_id = perm.major_id AND col.column_id = perm.minor_id
WHERE role.name = 'public'
  AND obj.is_ms_shipped = 0

ORDER BY user_name, object_name, column_name, permission_type, permission_state;
