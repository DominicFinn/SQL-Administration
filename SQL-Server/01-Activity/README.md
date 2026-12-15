# Activity (SQL Server)

| I need to... | Script |
|---|---|
| See what's running right now and what it's waiting on | `whats-running-now.sql` |
| See who's connected, from where, and who's sitting on an open transaction | `sessions-and-connections.sql` |
| See which databases are busy, or why a log won't stop growing | `activity-by-database.sql` |
| Find which sessions are burning CPU and IO over the next few seconds | `cpu-io-workload-delta.sql` |

`whats-running-now.sql` replaces `sp_who2`. It shows the actual statement within a batch, the wait type and the plan, which `sp_who2` never did.

If you're doing this a lot, install `sp_WhoIsActive` (https://github.com/amachanic/sp_whoisactive). It does all of this and more, and it's been the standard tool for years.

## Session status, for reference

- **running**: executing on a CPU right now.
- **runnable**: ready to go, waiting its turn for a CPU. Lots of these means CPU pressure.
- **suspended**: waiting on something (a lock, IO, memory). Check `wait_type`.
- **sleeping**: connected but idle. Normal, unless it has an open transaction.
- **background**: system tasks like the deadlock monitor and checkpoint.
