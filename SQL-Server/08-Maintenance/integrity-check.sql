/*
  Integrity checks and (last resort) repair

  Use this when: you want to check a database for corruption, or you've found
  corruption and need to decide what to do.

  Schedule integrity checks with Ola's DatabaseIntegrityCheck (see README.md)
  rather than running this by hand.

  If CHECKDB reports corruption on production:
    1. Don't panic, and don't run REPAIR_ALLOW_DATA_LOSS first.
    2. Read the output. It tells you the minimum repair level needed and which
       objects are affected. If it's only nonclustered indexes, dropping and
       recreating those indexes fixes it with no data loss.
    3. The proper fix is restoring from a good backup (page restore if only a
       few pages are damaged, Enterprise edition can do it online).
    4. Find out why. Corruption is nearly always storage. Check
       msdb.dbo.suspect_pages and the OS / SAN logs.
    5. REPAIR_ALLOW_DATA_LOSS throws away whatever it can't fix. Only use it when
       there's no backup, and expect to lose rows, including in tables with
       foreign keys pointing at them.
*/

-- Check the current database. NO_INFOMSGS keeps the output to errors only.
DBCC CHECKDB WITH NO_INFOMSGS, ALL_ERRORMSGS;

-- Quicker physical-only check, for very large databases between full checks
-- DBCC CHECKDB WITH PHYSICAL_ONLY, NO_INFOMSGS;

-- Pages SQL Server has already flagged as bad
SELECT DB_NAME(database_id) AS database_name, file_id, page_id, event_type, error_count, last_update_date
FROM msdb.dbo.suspect_pages;

-- When did CHECKDB last succeed on each database? (2016 SP2+)
SELECT name, DATABASEPROPERTYEX(name, 'LastGoodCheckDbTime') AS last_good_checkdb
FROM sys.databases
ORDER BY name;

/*
  Last resort repair. Dev / test copies, or production with no usable backup.
  Running it inside a transaction means you can look at the result and roll it
  back if you don't like it.

  ALTER DATABASE [YourDatabase] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;

  BEGIN TRANSACTION;
      DBCC CHECKDB (N'YourDatabase', REPAIR_ALLOW_DATA_LOSS);
      -- check the data, then COMMIT or ROLLBACK
  -- COMMIT TRANSACTION;

  ALTER DATABASE [YourDatabase] SET MULTI_USER;
*/
