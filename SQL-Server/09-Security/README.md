# Security (SQL Server)

| I need to... | Script |
|---|---|
| See who can access what inside a database | `who-has-what-permissions.sql` |
| See who has server-level rights (sysadmin etc.) | `server-roles-and-logins.sql` |
| Find orphaned users after a restore | `server-roles-and-logins.sql`, section 4 |

Grant permissions to roles, then put users (or better, AD / Entra groups) in the roles. Direct grants to individual users get forgotten about and are hard to audit.
