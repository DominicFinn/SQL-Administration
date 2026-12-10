/*
  Example calls for Ola Hallengren's Maintenance Solution

  Use this when: you've installed MaintenanceSolution.sql (see README.md) and
  want to run something by hand, or set up an Agent job step.

  Change the database name in each EXECUTE if you installed it somewhere other
  than master. Full parameter docs are on https://ola.hallengren.com.
*/

-- Index and statistics maintenance on all user databases
EXECUTE dbo.IndexOptimize
    @Databases = 'USER_DATABASES',
    @FragmentationLow = NULL,
    @FragmentationMedium = 'INDEX_REORGANIZE,INDEX_REBUILD_ONLINE,INDEX_REBUILD_OFFLINE',
    @FragmentationHigh = 'INDEX_REBUILD_ONLINE,INDEX_REBUILD_OFFLINE',
    @FragmentationLevel1 = 5,
    @FragmentationLevel2 = 30,
    @MinNumberOfPages = 1000,
    @UpdateStatistics = 'ALL',
    @OnlyModifiedStatistics = 'Y',
    @LogToTable = 'Y';

-- Statistics only (cheap enough to run nightly)
EXECUTE dbo.IndexOptimize
    @Databases = 'USER_DATABASES',
    @FragmentationLow = NULL,
    @FragmentationMedium = NULL,
    @FragmentationHigh = NULL,
    @UpdateStatistics = 'ALL',
    @OnlyModifiedStatistics = 'Y',
    @LogToTable = 'Y';

-- Integrity check
EXECUTE dbo.DatabaseIntegrityCheck
    @Databases = 'ALL_DATABASES',
    @CheckCommands = 'CHECKDB',
    @LogToTable = 'Y';

-- Full backup with verify and checksum, delete files older than 7 days (168 h)
EXECUTE dbo.DatabaseBackup
    @Databases = 'USER_DATABASES',
    @Directory = N'D:\Backup',      -- or @URL for Azure blob storage
    @BackupType = 'FULL',
    @Verify = 'Y',
    @CheckSum = 'Y',
    @Compress = 'Y',
    @CleanupTime = 168,
    @LogToTable = 'Y';

-- Log backup (schedule every 5 to 15 minutes)
EXECUTE dbo.DatabaseBackup
    @Databases = 'USER_DATABASES',
    @Directory = N'D:\Backup',
    @BackupType = 'LOG',
    @CheckSum = 'Y',
    @Compress = 'Y',
    @CleanupTime = 48,
    @LogToTable = 'Y';

-- As an Agent CmdExec job step (what Ola's installer creates):
-- sqlcmd -E -S $(ESCAPE_SQUOTE(SRVR)) -d master -Q "EXECUTE dbo.IndexOptimize @Databases = 'USER_DATABASES', @LogToTable = 'Y'" -b

-- What ran, how long it took, and what failed
SELECT TOP (100) DatabaseName, CommandType, ObjectName, IndexName,
       StartTime, DATEDIFF(SECOND, StartTime, EndTime) AS duration_s,
       ErrorNumber, ErrorMessage
FROM dbo.CommandLog
ORDER BY StartTime DESC;
