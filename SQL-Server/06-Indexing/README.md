# Indexing (SQL Server)

| I need to... | Script |
|---|---|
| See which indexes the optimiser thinks are missing | `missing-indexes.sql` |
| Find indexes that are maintained but never read | `unused-indexes.sql` |
| Find duplicate or overlapping indexes | `duplicate-indexes.sql` |
| Check fragmentation and fix a few indexes by hand | `index-fragmentation.sql` |
| Check statistics settings and how stale they are | `statistics.sql` |
| Show someone how heaps and B-trees work | `indexing-basics-demo.sql` |

For scheduled index and statistics maintenance use Ola Hallengren's `IndexOptimize`. See `../08-Maintenance/README.md`.

## Rules of thumb

**Unused indexes** cost disk, memory, slower writes and longer maintenance, and they make troubleshooting harder. Drop them, but check usage covers a full business cycle first (month-end reports are the classic trap).

**Duplicate indexes** slow down inserts, updates and deletes and waste space for no benefit. Drop one of each pair.

**Missing indexes** are hints, not instructions. Prefer a few narrow, well-ordered indexes over lots of wide ones. Column order matters: equality predicates first, then range predicates, then think about `INCLUDE` columns to cover the query. Track suggestions over time rather than reacting to one day's numbers.

**Clustered index**: in most cases a narrow, unique, ever-increasing key (an `int`/`bigint` identity or a sequential GUID). Every nonclustered index carries the clustering key, so a wide one makes every index bigger. If the clustering key isn't unique, SQL Server adds a hidden 4-byte uniquifier to duplicates.

**Fragmentation** matters less than it used to on SSDs. Statistics usually matter more. See the header of `index-fragmentation.sql`.
