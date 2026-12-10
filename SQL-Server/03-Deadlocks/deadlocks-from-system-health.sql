/*
  Recent deadlocks from the system_health session

  Use this when: someone reports "Transaction (Process ID n) was deadlocked on
  lock resources with another process and has been chosen as the deadlock
  victim" and you want to see what happened.

  You don't need to set anything up. The built-in system_health Extended Events
  session captures every deadlock graph by default (SQL Server 2012+). Its files
  roll over, so on a busy server you may only have a few days of history. If you
  need longer, create the dedicated session in deadlock-xe-session.sql.

  How to read it: click deadlock_graph in SSMS, save it as .xdl and reopen it to
  get the picture. The <victim-list>, <process-list> (who, what SQL, what
  isolation level) and <resource-list> (which index/page) tell you the story.
  The usual fixes: access tables in the same order in both code paths, make the
  transactions shorter, add an index so fewer rows get locked, or turn on
  READ_COMMITTED_SNAPSHOT.

  Needs: VIEW SERVER STATE. Can take a while if the .xel files are big.
*/

WITH xe AS (
    SELECT CAST(event_data AS xml) AS event_xml
    FROM sys.fn_xe_file_target_read_file('system_health*.xel', NULL, NULL, NULL)
    WHERE object_name = 'xml_deadlock_report'
)
SELECT
    event_xml.value('(event/@timestamp)[1]', 'datetime2')                    AS deadlock_time_utc,
    event_xml.value('(//victim-list/victimProcess/@id)[1]', 'varchar(50)')    AS victim_process_id,
    event_xml.value('(//process-list/process/@currentdbname)[1]', 'sysname') AS database_name,
    event_xml.query('(event/data/value/deadlock)[1]')                         AS deadlock_graph
FROM xe
ORDER BY deadlock_time_utc DESC;
