# Indexing (Postgres)

| I need to... | Script |
|---|---|
| Find indexes that are never used | `unused-indexes.sql` |
| Find duplicate or overlapping indexes | `duplicate-indexes.sql` |
| Find invalid indexes and foreign keys with no index | `index-health.sql` |
| Find tables that probably need an index | `../03-Query-Performance/table-access-patterns.sql` |

PostgreSQL has no "missing index" view like SQL Server's. The equivalent is to find big tables with lots of sequential scans, then look at the slow queries in `pg_stat_statements` that hit them and check their plans with `EXPLAIN (ANALYZE, BUFFERS)`. The `hypopg` extension lets you test a hypothetical index against a plan without building it.

## Notes

- Always use `CREATE INDEX CONCURRENTLY` and `DROP INDEX CONCURRENTLY` on live tables. The plain versions block writes (create) or everything (drop) for as long as they take. If a concurrent build fails, it leaves an invalid index behind (`index-health.sql` finds them).
- PostgreSQL doesn't index foreign key columns for you. You nearly always want one.
- Column order matters in a multi-column B-tree index: equality columns first, range columns last. An index on `(a, b)` serves queries on `a` alone, but not on `b` alone.
- Partial indexes (`WHERE status = 'pending'`) and expression indexes (`lower(email)`) are often a much better fit than a plain index on the whole column.
- `INCLUDE` columns (PG 11+) let an index cover a query for an index-only scan, but index-only scans only help if the visibility map is up to date, which means vacuum needs to be keeping up.
- `REINDEX CONCURRENTLY` (PG 12+) rebuilds a bloated index without locking out writes.
