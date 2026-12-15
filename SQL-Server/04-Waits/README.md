# Waits (SQL Server)

| I need to... | Script |
|---|---|
| Know what the server spends its time waiting on | `wait-stats.sql` |
| See what's waiting at this moment | `current-waits.sql` |
| Look up what a wait type means | `wait-types-explained.sql` |

Every time a query can't make progress it records a wait: for disk, a lock, memory, CPU, the network and so on. Adding those up tells you where the server is actually losing time, which is a better starting point than guessing.

`wait-stats.sql` has a short guide to the common wait types in its header. The numbers are cumulative since the last restart, so think about what window you're looking at.
