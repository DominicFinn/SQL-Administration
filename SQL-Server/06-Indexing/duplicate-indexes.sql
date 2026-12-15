/*
  Duplicate and overlapping indexes

  Use this when: tidying up indexes on a database that's grown organically. Two
  indexes doing the same job double the write cost for no benefit.

  Two queries:
    1. Exact duplicates: same key columns in the same order, same included
       columns, same sort direction, same uniqueness and type. One of each pair
       can go (keep the one backing a constraint, if either is).
    2. Overlapping (left-prefix) indexes: an index whose key columns are the
       leading columns of another index, e.g. IX_A (CustomerId) and
       IX_B (CustomerId, OrderDate). IX_A is usually redundant because IX_B can
       serve the same seeks. Check included columns and uniqueness before
       dropping, since those can make the narrower one still worth having.

  Run in the database you care about. Needs: VIEW DEFINITION.
  Query 1 is based on a TechNet Gallery script. Query 2 needs SQL Server 2017+
  (STRING_AGG).
*/

-- 1. Exact duplicates
;WITH
-- Index ID with count of columns
COLSTAT AS
    (SELECT object_id AS ObjectID
           ,index_id  AS IndexID
           ,COUNT(*)  AS CntCols
     FROM sys.index_columns AS COL
     GROUP BY object_id, index_id)
-- Possible matching indexes by object_id and count of columns
,MATCHIDX AS
    (SELECT ST1.ObjectID AS ObjectID
           ,ST1.CntCols  AS CntCols
           ,ST1.IndexID  AS IndexID1
           ,ST2.IndexID  AS IndexID2
     FROM COLSTAT AS ST1
          INNER JOIN
          COLSTAT AS ST2
              ON ST1.ObjectID = ST2.ObjectID
                 AND ST1.CntCols = ST2.CntCols
                 AND ST1.IndexID < ST2.IndexID)  -- each pair once
-- Details of an index incl. columns.      
,IdxDetails AS
   (SELECT IDX.object_id AS ObjectID
          ,IDX.index_id  AS IndexID
          ,IDX.name      AS IndexName
          ,IDX.type_desc AS IndexType
          ,IDX.is_unique AS IsUnique
          ,COL.column_id AS ColumnID
          ,COL.index_column_id     AS IndexColumnID
          ,COL.is_descending_key   AS IsDescColumn
          ,COL.is_included_column  AS IsInclColumn
    FROM sys.indexes AS IDX
         INNER JOIN sys.index_columns AS COL
             ON IDX.object_id = COL.object_id
                AND IDX.index_id = COL.index_id)
SELECT MAX(SCH.name) + '.' + MAX(OBJ.name) AS ObjectName
      ,MAX(IDX1.IndexName) AS Index1Name
      ,MAX(IDX1.IndexType) AS Index1Type
      ,MAX(IDX2.IndexName) AS Index2Name
      ,MAX(IDX2.IndexType) AS Index2Type
FROM MATCHIDX
     INNER JOIN IdxDetails AS IDX1
         ON MATCHIDX.ObjectID = IDX1.ObjectID
            AND MATCHIDX.IndexID1 = IDX1.IndexID
     INNER JOIN IdxDetails AS IDX2
         ON MATCHIDX.ObjectID = IDX2.ObjectID
            AND MATCHIDX.IndexID2 = IDX2.IndexID
     INNER JOIN sys.objects AS OBJ
         ON MATCHIDX.ObjectID = OBJ.object_id
     INNER JOIN sys.schemas AS SCH
         ON OBJ.schema_id = SCH.schema_id
WHERE IDX1.ColumnID = IDX2.ColumnID
      AND IDX1.IndexColumnID = IDX2.IndexColumnID
      AND IDX1.IsUnique = IDX2.IsUnique
      AND IDX1.IndexType = IDX2.IndexType
      AND IDX1.IsInclColumn = IDX2.IsInclColumn
      AND IDX1.IsDescColumn = IDX2.IsDescColumn
GROUP BY MATCHIDX.ObjectID
      ,MATCHIDX.IndexID1
      ,MATCHIDX.IndexID2
      ,MATCHIDX.CntCols
HAVING MATCHIDX.CntCols = COUNT(IDX1.ColumnID)
       AND MATCHIDX.CntCols = COUNT(IDX2.ColumnID)
ORDER BY MAX(OBJ.name)
        ,MATCHIDX.IndexID1
        ,MATCHIDX.IndexID2;

-- 2. Overlapping indexes (one index's keys are a left prefix of another's)
WITH idx AS (
    SELECT
        i.object_id,
        i.index_id,
        i.name,
        i.is_unique,
        i.is_primary_key,
        -- key columns in order, with sort direction
        (SELECT STRING_AGG(CAST(c.name AS nvarchar(max)) + CASE WHEN ic.is_descending_key = 1 THEN ' DESC' ELSE '' END, ', ')
                WITHIN GROUP (ORDER BY ic.key_ordinal)
         FROM sys.index_columns AS ic
         JOIN sys.columns AS c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
         WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.is_included_column = 0) AS key_cols,
        (SELECT STRING_AGG(CAST(c.name AS nvarchar(max)), ', ') WITHIN GROUP (ORDER BY c.name)
         FROM sys.index_columns AS ic
         JOIN sys.columns AS c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
         WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.is_included_column = 1) AS include_cols
    FROM sys.indexes AS i
    JOIN sys.objects AS o ON o.object_id = i.object_id
    WHERE o.is_ms_shipped = 0
      AND i.type IN (1, 2)       -- clustered and nonclustered rowstore
      AND i.is_hypothetical = 0
)
SELECT
    OBJECT_SCHEMA_NAME(a.object_id) + '.' + OBJECT_NAME(a.object_id) AS table_name,
    a.name          AS narrower_index,
    a.key_cols      AS narrower_keys,
    a.include_cols  AS narrower_includes,
    a.is_unique     AS narrower_is_unique,
    b.name          AS wider_index,
    b.key_cols      AS wider_keys,
    b.include_cols  AS wider_includes
FROM idx AS a
JOIN idx AS b
    ON b.object_id = a.object_id
   AND b.index_id <> a.index_id
   AND (b.key_cols + ', ') LIKE (REPLACE(REPLACE(a.key_cols, '[', '[[]'), '_', '[_]') + ', %')
ORDER BY table_name, a.name;
