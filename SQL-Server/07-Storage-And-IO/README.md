# Storage and IO (SQL Server)

| I need to... | Script |
|---|---|
| Find slow disks or the busiest files | `io-latency-by-file.sql` |
| See if IO is queuing up right now | `pending-io.sql` |
| Find out what's using the most space | `database-and-table-sizes.sql` |
| Forecast growth from backup history | `database-growth-from-backups.sql` |
| See which tables are taking up memory | `buffer-pool-by-object.sql` |

If wait stats show `PAGEIOLATCH_*` near the top, check `io-latency-by-file.sql` before buying faster disks. High read latency with reasonable volume suggests the storage. Huge read volume with reasonable latency suggests queries scanning too much, or not enough memory, which is cheaper to fix.

Avoid shrinking data files as routine maintenance. The space comes back as soon as the data grows, and a shrink fragments every index it touches. Shrinking a log file once after a one-off event (a missed log backup, a giant migration) is fine.
