# Activity (Postgres)

| I need to... | Script |
|---|---|
| See what's running right now and what it's waiting on | `whats-running-now.sql` |
| Check connection headroom, who's connected, and idle-in-transaction sessions | `connections.sql` |

Everything here comes from `pg_stat_activity`. To see other users' queries you need to be a superuser or in `pg_read_all_stats`. Granting `pg_monitor` to a monitoring role is the easy way to do that.
