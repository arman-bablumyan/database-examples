/*
https://sql-versus.com/en/post/sql-server-application-lock
============================================================
SQL SERVER APPLICATION LOCKS (sp_getapplock)
============================================================

Objective:
Demonstrate how SQL Server application locks prevent
two sessions from executing the same ETL process
simultaneously.

Configuration:
    Resource name : DAILY_ETL_PROCESS
    Lock mode     : Exclusive
    Lock owner    : Session
    Lock timeout  : 0
    Sessions      : 2

Session-level ownership is selected because an ETL
process may contain multiple transactions and commits.

IMPORTANT:
Open two independent SQL Server sessions.
Both sessions must be connected to the same database.
Execute each step separately in the specified session.

============================================================
STEP 1. CREATE A TEST TABLE
============================================================

Execute once in Session 1.
*/

CREATE TABLE dbo.ETL_TEST_LOG (
    LOG_ID       INT IDENTITY PRIMARY KEY,
    SESSION_ID   INT,
    ACTION_NAME  VARCHAR(100),
    LOG_DATE     DATETIME2 DEFAULT SYSDATETIME()
);

GO

/*
============================================================
STEP 2. SESSION 1 - ACQUIRE THE APPLICATION LOCK
============================================================

Session 1 requests an exclusive application lock.

LockTimeout = 0 means that SQL Server will not wait
if the requested resource is already locked.
*/

DECLARE @ReturnCode INT;

EXEC @ReturnCode = sp_getapplock
    @Resource    = 'DAILY_ETL_PROCESS',
    @LockMode    = 'Exclusive',
    @LockOwner   = 'Session',
    @LockTimeout = 0;

SELECT @@SPID AS SessionID,
       @ReturnCode AS ReturnCode;

IF @ReturnCode >= 0
BEGIN
    INSERT INTO dbo.ETL_TEST_LOG (
        SESSION_ID,
        ACTION_NAME
    )
    VALUES (
        @@SPID,
        'ETL PROCESS STARTED'
    );
END;

GO

/*
Expected result:

SessionID    ReturnCode
---------    ----------
51           0

ReturnCode = 0 means that the application lock
has been successfully acquired without waiting.

Keep Session 1 connected.

Do not release the application lock yet.

============================================================
STEP 3. SESSION 2 - ATTEMPT TO ACQUIRE THE SAME LOCK
============================================================

Open another independent SQL Server session.

Session 2 attempts to acquire an exclusive lock
on the same application resource.
*/

DECLARE @ReturnCode INT;

EXEC @ReturnCode = sp_getapplock
    @Resource    = 'DAILY_ETL_PROCESS',
    @LockMode    = 'Exclusive',
    @LockOwner   = 'Session',
    @LockTimeout = 0;

SELECT @@SPID AS SessionID,
       @ReturnCode AS ReturnCode;

IF @ReturnCode >= 0
BEGIN
    INSERT INTO dbo.ETL_TEST_LOG (
        SESSION_ID,
        ACTION_NAME
    )
    VALUES (
        @@SPID,
        'ETL PROCESS STARTED'
    );
END
ELSE
BEGIN
    PRINT 'Application lock acquisition failed.';
    PRINT 'ETL execution skipped.';
END;

GO

/*
Expected result:

SessionID    ReturnCode
---------    ----------
52           -1

ReturnCode = -1 means that the lock request timed out.

Session 2 cannot acquire the application lock because
Session 1 already holds an exclusive lock on the same
resource.

The ETL process is not executed by Session 2.

============================================================
STEP 4. MONITOR APPLICATION LOCKS
============================================================

Execute the following query in either session.

The sys.dm_tran_locks dynamic management view
provides information about active lock requests.

Appropriate monitoring permissions may be required.
*/

SELECT request_session_id,
       resource_type,
       resource_database_id,
       resource_description,
       request_mode,
       request_status,
       request_owner_type
FROM sys.dm_tran_locks
WHERE resource_type = 'APPLICATION';

GO

/*
Expected result:

SessionID  ResourceType  Mode  Status  Owner
---------  ------------  ----  ------  -------
51         APPLICATION   X     GRANT   SESSION

Session 1 holds an exclusive application lock.

Session 2 does not appear as a waiting request because
its lock timeout was set to zero and its request
has already failed.

============================================================
STEP 5. SESSION 1 - CHECK THE CURRENT LOCK MODE
============================================================

APPLOCK_MODE returns the lock mode currently held
by the specified owner.
*/

SELECT APPLOCK_MODE(
    'public',
    'DAILY_ETL_PROCESS',
    'Session'
) AS LockMode;

GO

/*
Expected result:

LockMode
---------
Exclusive

============================================================
STEP 6. SESSION 2 - TEST LOCK AVAILABILITY
============================================================

APPLOCK_TEST checks whether the requested lock
can currently be granted without acquiring it.
*/

SELECT APPLOCK_TEST(
    'public',
    'DAILY_ETL_PROCESS',
    'Exclusive',
    'Session'
) AS CanAcquireLock;

GO

/*
Expected result:

CanAcquireLock
--------------
0

The requested lock cannot be granted because
Session 1 still holds the exclusive lock.

============================================================
STEP 7. SESSION 1 - COMPLETE THE PROCESS
============================================================

Simulate successful completion of the ETL process.
*/

INSERT INTO dbo.ETL_TEST_LOG (
    SESSION_ID,
    ACTION_NAME
)
VALUES (
    @@SPID,
    'ETL PROCESS COMPLETED'
);

GO

/*
============================================================
STEP 8. SESSION 1 - RELEASE THE APPLICATION LOCK
============================================================

Explicitly release the session-level application lock.
*/

EXEC sp_releaseapplock
    @Resource  = 'DAILY_ETL_PROCESS',
    @LockOwner = 'Session';

GO

/*
Check the current lock mode after releasing the lock.
*/

SELECT APPLOCK_MODE(
    'public',
    'DAILY_ETL_PROCESS',
    'Session'
) AS LockMode;

GO

/*
Expected result:

LockMode
--------
NoLock

The application lock has been successfully released.

============================================================
STEP 9. SESSION 2 - TEST LOCK AVAILABILITY AGAIN
============================================================
*/

SELECT APPLOCK_TEST(
    'public',
    'DAILY_ETL_PROCESS',
    'Exclusive',
    'Session'
) AS CanAcquireLock;

GO

/*
Expected result:

CanAcquireLock
--------------
1

The application lock is now available.

However, APPLOCK_TEST does not acquire the lock.

============================================================
STEP 10. SESSION 2 - ACQUIRE THE APPLICATION LOCK AGAIN
============================================================
*/

DECLARE @ReturnCode INT;

EXEC @ReturnCode = sp_getapplock
    @Resource    = 'DAILY_ETL_PROCESS',
    @LockMode    = 'Exclusive',
    @LockOwner   = 'Session',
    @LockTimeout = 0;

SELECT @@SPID AS SessionID,
       @ReturnCode AS ReturnCode;

IF @ReturnCode >= 0
BEGIN
    INSERT INTO dbo.ETL_TEST_LOG (
        SESSION_ID,
        ACTION_NAME
    )
    VALUES (
        @@SPID,
        'ETL PROCESS STARTED'
    );
END;

GO

/*
Expected result:

SessionID    ReturnCode
---------    ----------
52           0

Session 2 successfully acquires the application lock
and can now execute the ETL process.

============================================================
STEP 11. SESSION 2 - COMPLETE THE PROCESS
============================================================
*/

INSERT INTO dbo.ETL_TEST_LOG (
    SESSION_ID,
    ACTION_NAME
)
VALUES (
    @@SPID,
    'ETL PROCESS COMPLETED'
);

GO

/*
============================================================
STEP 12. SESSION 2 - RELEASE THE APPLICATION LOCK
============================================================
*/

EXEC sp_releaseapplock
    @Resource  = 'DAILY_ETL_PROCESS',
    @LockOwner = 'Session';

GO

/*
============================================================
STEP 13. CHECK EXECUTION HISTORY
============================================================

Execute in either session.
*/

SELECT LOG_ID,
       SESSION_ID,
       ACTION_NAME,
       LOG_DATE
FROM dbo.ETL_TEST_LOG
ORDER BY LOG_ID;

GO

/*
Expected result:

LOG_ID  SESSION_ID  ACTION_NAME
------  ----------  ---------------------
1       51          ETL PROCESS STARTED
2       51          ETL PROCESS COMPLETED
3       52          ETL PROCESS STARTED
4       52          ETL PROCESS COMPLETED

The execution history demonstrates that Session 2
started the ETL process only after Session 1 completed
its execution and released the application lock.

============================================================
EXECUTION TIMELINE
============================================================

SESSION 1                     SESSION 2
    |                             |
Acquire lock                      |
Return: 0                         |
    |                             |
Execute ETL                   Request lock
    |                         Return: -1
    |                             |
Lock remains active           Execution skipped
    |                             |
Complete ETL                      |
    |                             |
Release lock                      |
    |                             |
    |                         Acquire lock again
    |                         Return: 0
    |                             |
    |                         Execute ETL
    |                             |
    |                         Complete ETL
    |                             |
    |                         Release lock

============================================================
CONCLUSION
============================================================

Using sp_getapplock, SQL Server developers can prevent
concurrent execution of an entire business process
without:

    - Creating additional control tables.
    - Maintaining execution flags.
    - Explicitly locking business tables.
    - Maintaining external synchronization mechanisms.

Application locks provide developer-controlled,
database-engine-managed concurrency protection.

Session-level application locks remain active across
multiple transactions and intermediate commits.

All participating processes must acquire the same
application lock before executing protected operations.

Application locks prevent simultaneous execution,
but do not prevent repeated sequential execution.

============================================================
OPTIONAL CLEANUP
============================================================

Execute after completing all tests.

DROP TABLE dbo.ETL_TEST_LOG;

============================================================
*/