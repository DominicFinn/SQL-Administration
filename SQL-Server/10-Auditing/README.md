# Auditing (SQL Server)

| I need to... | Use |
|---|---|
| Find out quickly who or what keeps changing a table | `track-changes-trigger.sql` |
| Keep the full history of every row | Temporal tables |
| Feed changes to another system (ETL, events) | Change Data Capture or Change Tracking |
| Prove who read or changed what, for compliance | SQL Server Audit |

The trigger is a diagnostic tool. Put it on, find the culprit, take it off.

For anything permanent:

- **Temporal tables** (2016+): `ALTER TABLE ... ADD PERIOD FOR SYSTEM_TIME` and `SYSTEM_VERSIONING = ON`. SQL Server keeps every previous version of each row in a history table, and you can query the table `FOR SYSTEM_TIME AS OF` a point in time. The best option when you want to know what the data used to be.
- **Change Data Capture**: reads the transaction log and records inserts, updates and deletes with before and after values. Built for ETL. Needs SQL Agent (or runs as a scheduler on Azure SQL).
- **Change Tracking**: lighter than CDC. Records which rows changed, not the values. Good for sync scenarios.
- **SQL Server Audit**: server and database audit specifications, written to a file or the event log. This is the one for compliance, because it records reads (`SELECT`) as well as changes, and it's hard for an admin to tamper with quietly.
