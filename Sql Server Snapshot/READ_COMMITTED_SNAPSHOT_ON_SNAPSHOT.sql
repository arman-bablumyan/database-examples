-- CASE 2: RCSI ON, ASI OFF, SNAPSHOT
-- SQL Server / SSMS. Run setup once in a separate window.
-- Dedicated demo database; setup resets the demo table.
USE master;
GO
IF DB_ID(N'SnapshotDemo_Case2') IS NULL
    EXEC(N'CREATE DATABASE [SnapshotDemo_Case2]');
GO
ALTER DATABASE [SnapshotDemo_Case2] SET READ_COMMITTED_SNAPSHOT ON;
GO
ALTER DATABASE [SnapshotDemo_Case2] SET ALLOW_SNAPSHOT_ISOLATION OFF;
GO
USE [SnapshotDemo_Case2];
GO
IF OBJECT_ID(N'dbo.Employees', N'U') IS NOT NULL DROP TABLE dbo.Employees;
CREATE TABLE dbo.Employees (EmployeeID int PRIMARY KEY, Salary int NOT NULL);
INSERT dbo.Employees VALUES (1, 1000);
GO
SELECT name, is_read_committed_snapshot_on, snapshot_isolation_state_desc
FROM sys.databases WHERE name = DB_NAME();
GO

-- SESSION 1: open a new query window and run only this section first.
USE [SnapshotDemo_Case2];
GO
SET TRANSACTION ISOLATION LEVEL SNAPSHOT;
BEGIN TRANSACTION;
BEGIN TRY
    SELECT Salary FROM dbo.Employees WHERE EmployeeID = 1;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK;
-- Expected: error 3952, SNAPSHOT isolation is not enabled.
GO
-- SESSION 2: run separately to demonstrate READ COMMITTED still works.
USE [SnapshotDemo_Case2];
GO
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT Salary FROM dbo.Employees WHERE EmployeeID = 1; -- 1000
GO
-- Close both session windows before rerunning setup.
-- Do not execute this entire file in one window.
