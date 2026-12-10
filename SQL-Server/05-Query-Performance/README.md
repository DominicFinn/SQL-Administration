# Query performance (SQL Server)

| I need to... | Script |
|---|---|
| Find the most expensive queries since the last restart | `top-queries.sql` |
| Find expensive or regressed queries with history | `query-store-top-queries.sql` |
| Get the execution plan for a query | `get-query-plans.sql` |
| Find queries doing large table scans | `plans-with-table-scans.sql` |
| Check for plan cache bloat and excessive recompiles | `plan-cache-health.sql` |

If Query Store is on, use it. It survives restarts and shows when a query's plan changed, which the plan cache can't tell you. `top-queries.sql` is for servers where it isn't on, or when you need an answer from what's in memory right now.

## How the optimiser picks a plan

A query goes through parse (is it valid SQL), bind (do the objects and columns exist, do the types match), optimise, then execute.

The optimiser isn't looking for the best possible plan. It's looking for a good enough plan without spending longer optimising than the query would take to run. Roughly:

1. Is there a usable plan in cache already? Use it.
2. Is it a trivial plan (a simple lookup with only one sensible option)? Use it.
3. Simplify the query tree.
4. Cost-based search in phases. Search 0 tries basic join strategies, search 1 tries more join orders and parallelism, search 2 tries everything. It stops as soon as the plan is cheap enough.

If lots of queries are reaching search 2 or hitting `timeout` in `sys.dm_exec_query_optimizer_info`, the queries are complicated enough that the optimiser is giving up early. Simplifying them or breaking them up usually helps.

## Join types in a plan

- **Nested loops**: for each row in the outer input, look up matches in the inner input. Very good when the outer side is small and the inner side has an index on the join key. Very bad when both are large.
- **Merge join**: walks two inputs that are both sorted on the join key. Good for medium to large inputs that are already in order (for example both have an index on the key). If the plan has to add a Sort to get there, that's a cost to look at.
- **Hash match**: builds a hash table from the smaller input, then probes it with the larger one. Scales well and works well in parallel, but needs a memory grant and spills to tempdb if the grant was too small.

## Things worth looking for in a plan

- Big differences between estimated and actual rows. That usually means stale or missing statistics, or a parameter sniffing problem.
- Warnings: implicit conversions, spills to tempdb, missing join predicates.
- Key lookups on a lot of rows. An index with `INCLUDE` columns can often remove them.
- Scans where you'd expect a seek. Check that the predicate is sargable (no functions wrapped round the column, no mismatched data types).
