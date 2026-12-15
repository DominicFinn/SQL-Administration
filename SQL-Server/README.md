# SQL Server

Scripts are grouped by the job you're trying to do. Each folder has a README saying which script to use for what, and each script has a header covering when to use it, how to read the output, and what version and permissions it needs.

Unless a script says otherwise, it targets SQL Server 2016 or later and Azure SQL Managed Instance. Most of the DMV scripts also work on Azure SQL Database, where `VIEW SERVER STATE` becomes `VIEW DATABASE STATE`. Nearly everything is read-only. The few that change something (create a session, a trigger, a table) say so at the top.

## Something is slow right now

1. `01-Activity/whats-running-now.sql`: what's executing and what it's waiting on.
2. `02-Blocking-And-Locks/blocking-chain.sql`: if anything shows a `blocking_session_id`.
3. `04-Waits/current-waits.sql`: what everything is waiting on at this moment.
4. `01-Activity/cpu-io-workload-delta.sql`: which sessions are doing the work.

## It's been slow for a while

1. `04-Waits/wait-stats.sql`: where the server spends its time overall.
2. `05-Query-Performance/query-store-top-queries.sql` (or `top-queries.sql` without Query Store): which queries cost the most.
3. `06-Indexing/missing-indexes.sql` and `statistics.sql`.
4. `07-Storage-And-IO/io-latency-by-file.sql`: if the waits point at IO.

## I've just inherited this server

1. `08-Maintenance/backup-history.sql`: are there backups?
2. `08-Maintenance/integrity-check.sql`: when did `CHECKDB` last succeed?
3. `09-Security/server-roles-and-logins.sql`: who is sysadmin?
4. `07-Storage-And-IO/database-and-table-sizes.sql`: what's big and how files grow.
5. Install Ola Hallengren's Maintenance Solution if it isn't there (`08-Maintenance/README.md`), and run Brent Ozar's `sp_Blitz` for a broader health check.

## Folders

| Folder | For |
|---|---|
| `01-Activity` | Who's connected and what's running |
| `02-Blocking-And-Locks` | Blocking chains and lock details, plus notes on how locking works |
| `03-Deadlocks` | Reading deadlock graphs from Extended Events |
| `04-Waits` | Wait statistics and what the wait types mean |
| `05-Query-Performance` | Expensive queries, Query Store, plans and the plan cache |
| `06-Indexing` | Missing, unused and duplicate indexes, fragmentation, statistics |
| `07-Storage-And-IO` | Disk latency, file and table sizes, growth, memory per table |
| `08-Maintenance` | Backups, integrity checks, Ola Hallengren's scripts |
| `09-Security` | Permissions, logins and server roles |
| `10-Auditing` | Tracking who changes data |
| `11-Importing` | Loading CSV files |
