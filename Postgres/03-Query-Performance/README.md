# Query performance (Postgres)

| I need to... | Script |
|---|---|
| Find the queries costing the most time | `top-queries.sql` |
| Check cache hit ratio and find heavily seq-scanned tables | `table-access-patterns.sql` |

`pg_stat_statements` is the single most useful thing to have turned on. If it isn't, enable it before anything else (see the header of `top-queries.sql`).

## Reading a plan

`EXPLAIN (ANALYZE, BUFFERS) <query>` runs the query and shows the actual plan with timings and buffer usage. Wrap writes in `BEGIN; ... ROLLBACK;` because `ANALYZE` really executes them. https://explain.dalibo.com is good for visualising big plans.

Things to look for:

- Estimated rows (`rows=`) far from actual rows. Usually stale statistics (run `ANALYZE` on the table) or correlated columns the planner can't see (look at `CREATE STATISTICS`).
- `Seq Scan` on a big table with a selective filter. Probably a missing index, or a predicate that can't use one (a function on the column, a type mismatch).
- `Rows Removed by Filter` that's much larger than the rows returned.
- `Sort Method: external merge` or hash batches > 1. The operation spilled to disk; `work_mem` is too small for it.
- Nested loops with a high `loops=` count on the inner side.

To catch slow queries automatically, set `log_min_duration_statement` (for example `'500ms'`) and look at `auto_explain` to log their plans.
