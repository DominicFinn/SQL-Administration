/*
  Log who is changing a table (quick and dirty trigger)

  Use this when: data in a table keeps changing or disappearing and nobody knows
  what's doing it. I wrote this in 2014 for exactly that, because I didn't want a
  trace running for weeks.

  What it does: every INSERT, UPDATE or DELETE on the table writes one row to a
  log table with the time, login, host, application and the SQL that was sent.
  It doesn't record the data that changed. It records who did it and with what
  statement, which is usually enough to find the culprit.

  Replace dbo.SomeTable with the table you're watching. Drop the trigger when
  you've found the answer, as it adds a little overhead to every write.

  Needs: SQL Server 2016+ (sys.dm_exec_input_buffer). The trigger runs as the
  caller, so callers need VIEW SERVER STATE to see other sessions' details.
  Without it, they can still see their own session, which is all this uses.

  For something permanent, look at the alternatives in README.md instead.
*/

CREATE TABLE dbo.SomeTable_ChangeLog (
    id           bigint IDENTITY(1,1) PRIMARY KEY,
    changed_at   datetime2(3)   NOT NULL DEFAULT SYSDATETIME(),
    action       char(1)        NOT NULL,   -- I, U or D
    row_count    int            NOT NULL,
    login_name   nvarchar(128)  NULL,
    host_name    nvarchar(128)  NULL,
    program_name nvarchar(128)  NULL,
    query_text   nvarchar(max)  NULL
);
GO

CREATE OR ALTER TRIGGER dbo.trg_SomeTable_LogChanges
ON dbo.SomeTable
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ins int = (SELECT COUNT(*) FROM inserted),
            @del int = (SELECT COUNT(*) FROM deleted);

    IF @ins = 0 AND @del = 0 RETURN;   -- statement touched no rows

    INSERT INTO dbo.SomeTable_ChangeLog (action, row_count, login_name, host_name, program_name, query_text)
    SELECT
        CASE WHEN @ins > 0 AND @del > 0 THEN 'U' WHEN @ins > 0 THEN 'I' ELSE 'D' END,
        CASE WHEN @ins > @del THEN @ins ELSE @del END,
        ORIGINAL_LOGIN(),
        s.host_name,
        s.program_name,
        ib.event_info
    FROM sys.dm_exec_sessions AS s
    OUTER APPLY sys.dm_exec_input_buffer(@@SPID, NULL) AS ib
    WHERE s.session_id = @@SPID;
END;
GO

-- SELECT TOP (100) * FROM dbo.SomeTable_ChangeLog ORDER BY id DESC;
-- DROP TRIGGER dbo.trg_SomeTable_LogChanges;
