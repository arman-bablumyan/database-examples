-- CASE 1: RCSI ON, ASI OFF, READ COMMITTED
-- SQL Server / SSMS. Run setup once in a separate window.
-- Dedicated demo database; setup resets the demo table.
USE master;
GO
IF DB_ID(N'SnapshotDemo_Case1') IS NULL
    EXEC(N'CREATE DATABASE [SnapshotDemo_Case1]');
GO
ALTER DATABASE [SnapshotDemo_Case1] SET READ_COMMITTED_SNAPSHOT ON;
GO
ALTER DATABASE [SnapshotDemo_Case1] SET ALLOW_SNAPSHOT_ISOLATION OFF;
GO
USE [SnapshotDemo_Case1];
GO
IF OBJECT_ID(N'dbo.Employees', N'U') IS NOT NULL DROP TABLE dbo.Employees;
CREATE TABLE dbo.Employees (EmployeeID int PRIMARY KEY, Salary int NOT NULL);
INSERT dbo.Employees VALUES (1, 1000);
GO
SELECT name, is_read_committed_snapshot_on, snapshot_isolation_state_desc
FROM sys.databases WHERE name = DB_NAME();
GO

-- SESSION 1: open a new query window and run only this section first.
USE [SnapshotDemo_Case1];
GO
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
BEGIN TRANSACTION;
SELECT Salary FROM dbo.Employees WHERE EmployeeID = 1; -- 1000
-- Stop here. Run Session 2, step A, in another window.
GO
-- SESSION 2, step A: run in a second window.
USE [SnapshotDemo_Case1];
GO
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
BEGIN TRANSACTION;
UPDATE dbo.Employees SET Salary = 2000 WHERE EmployeeID = 1;
-- Stop here. Do not commit yet.
GO

-- SESSION 1, step B: run in the original Session 1 window.
SELECT Salary FROM dbo.Employees WHERE EmployeeID = 1;
-- Expected: 1000 immediately.
GO

-- SESSION 2, step B: commit in the second window.
COMMIT TRANSACTION;
GO

-- SESSION 1, step C: after Session 2 commits, run in original window.
SELECT Salary FROM dbo.Employees WHERE EmployeeID = 1; -- 2000
COMMIT TRANSACTION;
SELECT Salary FROM dbo.Employees WHERE EmployeeID = 1; -- 2000
GO
-- Close both session windows before rerunning setup.
-- Do not execute this entire file in one window.
