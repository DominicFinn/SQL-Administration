/*
  Roles and privileges

  Use this when: auditing who can do what, or tidying up before handing a
  database over.

  What it tells you:
    1. Every role with its attributes. Superuser, createrole and bypassrls are
       the powerful ones and that list should be short.
    2. Role membership (who is in which group role).
    3. Table privileges per role in the current database.
    4. Objects owned by each role. Owners can do anything to their objects, and
       you can't drop a role that still owns things (REASSIGN OWNED BY fixes that).
    5. Default privileges, i.e. what new objects will be granted automatically.

  In PostgreSQL users and groups are both roles. A "user" is a role with LOGIN.
*/

-- 1. Roles
SELECT
    rolname,
    rolcanlogin       AS can_login,
    rolsuper          AS superuser,
    rolcreaterole     AS create_role,
    rolcreatedb       AS create_db,
    rolbypassrls      AS bypass_rls,
    rolreplication    AS replication,
    rolconnlimit      AS connection_limit,
    rolvaliduntil     AS password_expires
FROM pg_roles
WHERE rolname NOT LIKE 'pg\_%'
ORDER BY rolsuper DESC, rolcanlogin DESC, rolname;

-- 2. Membership
SELECT
    member.rolname  AS member,
    grp.rolname     AS member_of,
    m.admin_option
FROM pg_auth_members AS m
JOIN pg_roles AS member ON member.oid = m.member
JOIN pg_roles AS grp    ON grp.oid = m.roleid
ORDER BY member.rolname, grp.rolname;

-- 3. Table privileges in this database
SELECT
    grantee,
    table_schema,
    table_name,
    string_agg(privilege_type, ', ' ORDER BY privilege_type) AS privileges
FROM information_schema.role_table_grants
WHERE table_schema NOT IN ('pg_catalog', 'information_schema')
GROUP BY grantee, table_schema, table_name
ORDER BY grantee, table_schema, table_name;

-- Schema-level privileges (USAGE to see objects, CREATE to add them)
SELECT
    n.nspname AS schema_name,
    r.rolname AS role_name,
    has_schema_privilege(r.oid, n.oid, 'USAGE')  AS usage,
    has_schema_privilege(r.oid, n.oid, 'CREATE') AS "create"
FROM pg_namespace AS n
CROSS JOIN pg_roles AS r
WHERE n.nspname NOT LIKE 'pg\_%' AND n.nspname <> 'information_schema'
  AND r.rolname NOT LIKE 'pg\_%'
  AND (has_schema_privilege(r.oid, n.oid, 'USAGE') OR has_schema_privilege(r.oid, n.oid, 'CREATE'))
ORDER BY schema_name, role_name;

-- 4. Ownership
SELECT
    pg_get_userbyid(c.relowner) AS owner,
    c.relkind,
    count(*)                    AS objects
FROM pg_class AS c
JOIN pg_namespace AS n ON n.oid = c.relnamespace
WHERE n.nspname NOT IN ('pg_catalog', 'information_schema')
  AND n.nspname NOT LIKE 'pg_toast%'
GROUP BY c.relowner, c.relkind
ORDER BY owner, c.relkind;

-- 5. Default privileges
SELECT
    pg_get_userbyid(d.defaclrole) AS granted_by,
    n.nspname                     AS schema_name,
    d.defaclobjtype               AS object_type,   -- r = table, S = sequence, f = function, T = type, n = schema
    d.defaclacl                   AS privileges
FROM pg_default_acl AS d
LEFT JOIN pg_namespace AS n ON n.oid = d.defaclnamespace;
