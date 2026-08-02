-- ============================================================
-- PostgreSQL: Connection Diagnostics
-- ============================================================

-- --------------------------------------------------------
-- 1. Connection counts vs max_connections
-- --------------------------------------------------------
SELECT
    max_conn,
    used,
    res_for_super,
    (max_conn - used - res_for_super) AS available
FROM (
    SELECT
        (SELECT setting::int FROM pg_settings WHERE name = 'max_connections')        AS max_conn,
        count(*)                                                                      AS used,
        (SELECT setting::int FROM pg_settings WHERE name = 'superuser_reserved_connections') AS res_for_super
    FROM pg_stat_activity
) t;

-- --------------------------------------------------------
-- 2. Connections grouped by state
-- --------------------------------------------------------
SELECT
    state,
    count(*)       AS count,
    usename,
    datname
FROM pg_stat_activity
WHERE pid <> pg_backend_pid()
GROUP BY state, usename, datname
ORDER BY count DESC;

-- --------------------------------------------------------
-- 3. Connections per database
-- --------------------------------------------------------
SELECT
    datname,
    count(*)                                         AS connections,
    (SELECT datconnlimit FROM pg_database d2 WHERE d2.datname = a.datname) AS conn_limit
FROM pg_stat_activity a
GROUP BY datname
ORDER BY connections DESC;

-- --------------------------------------------------------
-- 4. Connections per user
-- --------------------------------------------------------
SELECT
    usename,
    count(*)                                                      AS connections,
    (SELECT rolconnlimit FROM pg_roles r WHERE r.rolname = a.usename) AS role_limit
FROM pg_stat_activity a
GROUP BY usename
ORDER BY connections DESC;

-- --------------------------------------------------------
-- 5. Long-running idle-in-transaction connections
-- --------------------------------------------------------
SELECT
    pid,
    usename,
    datname,
    state,
    now() - state_change    AS time_in_state,
    now() - xact_start      AS txn_age,
    client_addr,
    application_name,
    left(query, 200)        AS last_query
FROM pg_stat_activity
WHERE state IN ('idle in transaction', 'idle in transaction (aborted)')
ORDER BY xact_start;

-- --------------------------------------------------------
-- 6. All active sessions with client info
-- --------------------------------------------------------
SELECT
    pid,
    usename,
    datname,
    application_name,
    client_addr,
    client_port,
    backend_start,
    state,
    wait_event_type,
    wait_event,
    now() - backend_start   AS session_age,
    left(query, 120)        AS current_query
FROM pg_stat_activity
WHERE pid <> pg_backend_pid()
ORDER BY backend_start;

-- --------------------------------------------------------
-- 7. Connection slots used by role (pooler awareness)
-- --------------------------------------------------------
SELECT
    rolname,
    rolconnlimit,
    count(a.pid)  AS active_connections
FROM pg_roles r
LEFT JOIN pg_stat_activity a ON a.usename = r.rolname
GROUP BY rolname, rolconnlimit
ORDER BY active_connections DESC;

-- --------------------------------------------------------
-- 8. Terminate idle connections older than 10 minutes
--    (review output before uncommenting termination)
-- --------------------------------------------------------
SELECT pid, usename, datname, state, now() - state_change AS idle_for
FROM pg_stat_activity
WHERE state = 'idle'
  AND now() - state_change > interval '10 minutes'
  AND pid <> pg_backend_pid();

-- Uncomment to terminate:
-- SELECT pg_terminate_backend(pid)
-- FROM pg_stat_activity
-- WHERE state = 'idle'
--   AND now() - state_change > interval '10 minutes'
--   AND pid <> pg_backend_pid();
