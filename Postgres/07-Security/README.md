# Security (Postgres)

| I need to... | Script |
|---|---|
| See roles, membership and who can access which tables | `roles-and-privileges.sql` |

A setup that works well:

- Apps connect as a login role with no special attributes, and get their rights from group roles (`app_read`, `app_write`).
- Objects are owned by a separate non-login role, so the app can't drop or alter tables.
- `ALTER DEFAULT PRIVILEGES` on that owner role so new tables get the right grants automatically. Forgetting this is the usual reason a new table is "permission denied" for the app.
- Since PostgreSQL 15 the `public` schema no longer lets every user create objects. On older versions, run `REVOKE CREATE ON SCHEMA public FROM PUBLIC;`.
- Use the built-in `pg_read_all_data`, `pg_write_all_data` (PG 14+) and `pg_monitor` roles rather than handing out superuser.
