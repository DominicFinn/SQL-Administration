/*
  Statistics: settings and staleness

  Use this when: query plans look wrong (estimated rows wildly different from
  actual rows), performance falls off a cliff after a big data load, or you
  want to check the database is set up sensibly.

  What it tells you:
    1. Auto create / auto update / async update settings for every database.
    2. Statistics in the current database with how old they are and how many
       rows have changed since they were last updated.

  On the settings: AUTO_UPDATE_STATISTICS should be on. Turning on
  AUTO_UPDATE_STATISTICS_ASYNC means a query that triggers an update doesn't
  wait for it; it runs with the old stats and the update happens in the
  background. That's useful on big tables where a synchronous update would stall
  queries, at the cost of the odd query running on stale stats. I used it on a
  system where applying indexes kept stalling on stats updates.

  Since SQL Server 2016 (compat level 130) the auto-update threshold scales down
  for large tables, so the old trace flag 2371 is no longer needed.

  Needs: SQL Server 2016 SP1+ for sys.dm_db_stats_properties on all versions.
*/

-- 1. Database settings
SELECT name, is_auto_create_stats_on, is_auto_update_stats_on, is_auto_update_stats_async_on, compatibility_level
FROM sys.databases
ORDER BY name;

-- ALTER DATABASE [YourDatabase] SET AUTO_UPDATE_STATISTICS_ASYNC ON;

-- 2. Stats in this database, most changed first
SELECT
    OBJECT_SCHEMA_NAME(st.object_id) + '.' + OBJECT_NAME(st.object_id) AS table_name,
    st.name                     AS stats_name,
    st.auto_created,
    st.user_created,
    sp.last_updated,
    DATEDIFF(DAY, sp.last_updated, SYSDATETIME()) AS days_old,
    sp.rows,
    sp.rows_sampled,
    CAST(100.0 * sp.rows_sampled / NULLIF(sp.rows, 0) AS decimal(5,1)) AS sample_pct,
    sp.modification_counter,
    CAST(100.0 * sp.modification_counter / NULLIF(sp.rows, 0) AS decimal(9,1)) AS modified_pct
FROM sys.stats AS st
CROSS APPLY sys.dm_db_stats_properties(st.object_id, st.stats_id) AS sp
WHERE OBJECTPROPERTY(st.object_id, 'IsUserTable') = 1
ORDER BY sp.modification_counter DESC;

-- Update one table's stats, or everything in the database
-- UPDATE STATISTICS dbo.YourTable WITH FULLSCAN;
-- EXEC sp_updatestats;   -- only updates stats that have had modifications

-- Look at a statistics histogram
-- DBCC SHOW_STATISTICS('dbo.YourTable', 'IX_YourIndex');
