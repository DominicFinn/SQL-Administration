/*
  Bulk import a CSV file

  Use this when: you need to load a CSV into a table quickly from T-SQL.

  The file path is read by the SQL Server service, not your machine. Use a path
  on the server, or a UNC share the SQL Server service account can read.

  FORMAT = 'CSV' (SQL Server 2017+) handles quoted fields with commas inside
  them. On older versions drop it, and quoted fields won't work.

  Alternatives:
    - SSMS: right-click the database > Tasks > Import Flat File. Fine for one-offs.
    - bcp from the command line, for big files or scripting:
        bcp dbo.Names in sample.csv -S server -d database -T -c -t, -F 2
    - dbatools (PowerShell): Import-DbaCsv, which is the nicest of the lot.

  Needs: INSERT on the table and ADMINISTER BULK OPERATIONS (or bulkadmin).
*/

DROP TABLE IF EXISTS dbo.Names;

CREATE TABLE dbo.Names (
    Id   int           NOT NULL CONSTRAINT PK_Names PRIMARY KEY CLUSTERED,
    Name nvarchar(100) NOT NULL
);

BULK INSERT dbo.Names
FROM 'C:\Import\sample.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,             -- skip the header row
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0a',   -- \n. Use '\r\n' for Windows line endings if this fails
    CODEPAGE = '65001',       -- UTF-8
    TABLOCK                   -- faster, minimally logged into an empty table
);

SELECT * FROM dbo.Names;
