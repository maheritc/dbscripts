-- ============================================================
-- PostgreSQL: Lock Diagnostics
-- ============================================================

-- --------------------------------------------------------
-- 1. All current locks with associated query info
-- --------------------------------------------------------
SELECT
    l.pid,
    l.locktype,
    l.relation::regclass  AS locked_object,
    l.mode,
    l.granted,
    a.usename,
    a.datname,
    a.state,
    a.wait_event_type,
    a.wait_event,
    now() - a.query_start AS query_duration,
    left(a.query, 200)    AS current_query
FROM pg_locks l
JOIN pg_stat_activity a ON a.pid = l.pid
WHERE l.locktype = 'relation'
ORDER BY l.granted, query_duration DESC;

-- --------------------------------------------------------
-- 2. Blocking tree: who is blocking whom
-- --------------------------------------------------------
WITH RECURSIVE blocking AS (
    SELECT
        l.pid                                AS waiting_pid,
        bl.pid                               AS blocking_pid,
        l.locktype,
        l.relation::regclass                 AS locked_object,
        l.mode                               AS waiting_mode,
        bl.mode                              AS blocking_mode,
        a_wait.usename                       AS waiting_user,
        a_wait.query                         AS waiting_query,
        a_block.usename                      AS blocking_user,
        a_block.query                        AS blocking_query
    FROM pg_locks l
    JOIN pg_locks bl
        ON  bl.locktype      = l.locktype
        AND bl.database      IS NOT DISTINCT FROM l.database
        AND bl.relation      IS NOT DISTINCT FROM l.relation
        AND bl.page          IS NOT DISTINCT FROM l.page
        AND bl.tuple         IS NOT DISTINCT FROM l.tuple
        AND bl.transactionid IS NOT DISTINCT FROM l.transactionid
        AND bl.classid       IS NOT DISTINCT FROM l.classid
        AND bl.objid         IS NOT DISTINCT FROM l.objid
        AND bl.objsubid      IS NOT DISTINCT FROM l.objsubid
        AND bl.pid           != l.pid
        AND bl.granted       AND NOT l.granted
    JOIN pg_stat_activity a_wait  ON a_wait.pid  = l.pid
    JOIN pg_stat_activity a_block ON a_block.pid = bl.pid
)
SELECT * FROM blocking;

-- --------------------------------------------------------
-- 3. Table-level lock summary
-- --------------------------------------------------------
SELECT
    c.relname              AS table_name,
    l.mode,
    count(*)               AS lock_count,
    bool_or(l.granted)     AS any_granted,
    bool_or(NOT l.granted) AS any_waiting
FROM pg_locks l
JOIN pg_class c ON c.oid = l.relation
WHERE l.locktype = 'relation'
GROUP BY c.relname, l.mode
ORDER BY lock_count DESC;

-- --------------------------------------------------------
-- 4. Advisory locks
-- --------------------------------------------------------
SELECT
    pid,
    classid,
    objid,
    objsubid,
    locktype,
    mode,
    granted
FROM pg_locks
WHERE locktype = 'advisory'
ORDER BY pid;

-- --------------------------------------------------------
-- 5. Lock waits with age
-- --------------------------------------------------------
SELECT
    a.pid,
    a.usename,
    a.datname,
    a.wait_event_type,
    a.wait_event,
    now() - a.query_start AS waiting_duration,
    left(a.query, 200)    AS query_snippet
FROM pg_stat_activity a
WHERE a.wait_event_type = 'Lock'
ORDER BY waiting_duration DESC;

-- --------------------------------------------------------
-- 6. Terminate a blocking session (uncomment to use)
-- --------------------------------------------------------
-- SELECT pg_terminate_backend(<pid>);

-- --------------------------------------------------------
-- 7. Cancel (not terminate) a blocking query (softer)
-- --------------------------------------------------------
-- SELECT pg_cancel_backend(<pid>);
