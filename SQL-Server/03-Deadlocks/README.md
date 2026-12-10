# Deadlocks (SQL Server)

| I need to... | Script |
|---|---|
| See deadlocks that have already happened | `deadlocks-from-system-health.sql` |
| Keep a longer history of deadlocks | `deadlock-xe-session.sql` |

You don't need to set anything up to see recent deadlocks. The `system_health` session has been capturing them since SQL Server 2012, so start there.

## Notes

- SQL Server checks for deadlocks every 5 seconds, and more often once it starts finding them. It kills the session that's cheapest to roll back, unless you've set `SET DEADLOCK_PRIORITY` to steer it. LOW is useful for background jobs that should always lose.
- Trace flag 1222 (`DBCC TRACEON(1222, -1)`) writes deadlock graphs to the error log. That was the standard approach before Extended Events. It still works, but it clutters the log and you don't need it any more.
- A deadlock is a symptom. The fix is nearly always in the code or the indexing. See the comments in `deadlocks-from-system-health.sql` for what to look for in the graph.
- Locking terms are explained in `../02-Blocking-And-Locks/README.md`.
