# Blocking and locks (SQL Server)

| I need to... | Script |
|---|---|
| Find out who is blocking everyone | `blocking-chain.sql` |
| See exactly what is locked in one database | `locks-in-current-database.sql` |
| Get a rough count of locks per database | `locks-overview.sql` |

Start with `blocking-chain.sql`. The head blocker is usually the thing to deal with, and it's often a session that's idle with a transaction left open by an app that forgot to commit.

## Locking basics

Some notes I wrote years ago, tidied up.

A **lock** stops concurrent changes to a resource. **Blocking** is when one session wants a lock that isn't compatible with a lock another session already holds, so it waits. A **deadlock** is two sessions each waiting on a lock the other holds; SQL Server picks one as the victim and kills it (see `../03-Deadlocks`).

### Granularity

From smallest to largest. The bigger the lock, the less concurrency you get.

- `RID` / `KEY`: a single row (RID on a heap, KEY in an index)
- `PAGE`: one 8 KB page
- `HOBT`: a whole heap or B-tree (one partition)
- `OBJECT`: the whole table
- `METADATA`: the schema definition

Deleting one row takes intent-exclusive (IX) locks on the table and page, and an exclusive (X) lock on the row.

### Lock modes

- **S (shared)**: reading. Other readers are fine, writers wait.
- **U (update)**: taken while finding the row to update. Only one U at a time, which prevents the classic deadlock where two sessions both hold S and both try to convert to X.
- **X (exclusive)**: changing data. Nothing else can read it except under `NOLOCK` / `READ UNCOMMITTED`.
- **Intent (IS, IX, SIX and so on)**: placed on the parent (page, table) to say "something below me is locked", so nobody takes a table lock out from under you.
- **Sch-S / Sch-M**: schema stability and schema modification. An `ALTER TABLE` needs Sch-M, which waits for every running query on the table to finish, and everything else queues behind it.

The compatibility matrix is in the docs: https://learn.microsoft.com/sql/relational-databases/sql-server-transaction-locking-and-row-versioning-guide

### Lock escalation

Once a single statement holds roughly 5,000 locks on one table (or memory gets tight), SQL Server escalates row or page locks to a table lock. That cuts lock memory but blocks everyone else. Big batch updates are the usual cause. Doing them in chunks of a few thousand rows avoids it.

### Isolation levels

`READ UNCOMMITTED`, `READ COMMITTED` (the default), `REPEATABLE READ`, `SNAPSHOT`, `SERIALIZABLE`.

If readers and writers block each other a lot, look at turning on `READ_COMMITTED_SNAPSHOT` for the database. Readers then see the last committed version from tempdb and stop taking S locks. It's usually a much better fix than sprinkling `NOLOCK` around, which can return rows twice or skip them. Test it first, because it adds tempdb load, and code that relied on blocking behaviour can change.
