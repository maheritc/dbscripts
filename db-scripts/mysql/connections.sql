-- ============================================================
-- MySQL: Connection Diagnostics
-- ============================================================

-- --------------------------------------------------------
-- 1. Connection counts vs max_connections
-- --------------------------------------------------------
SELECT
    (SELECT variable_value FROM performance_schema.global_variables  WHERE variable_name = 'max_connections')         AS max_connections,
    (SELECT variable_value FROM performance_schema.global_status     WHERE variable_name = 'Threads_connected')       AS current_connections,
    (SELECT variable_value FROM performance_schema.global_status     WHERE variable_name = 'Max_used_connections')    AS peak_connections,
    (SELECT variable_value FROM performance_schema.global_status     WHERE variable_name = 'Connection_errors_max_connections') AS refused_connections,
    (SELECT variable_value FROM performance_schema.global_status     WHERE variable_name = 'Aborted_connects')        AS aborted_connects,
    (SELECT variable_value FROM performance_schema.global_status     WHERE variable_name = 'Aborted_clients')         AS aborted_clients;

-- --------------------------------------------------------
-- 2. Thread / connection state summary
-- --------------------------------------------------------
SELECT
    command,
    state,
    count(*) AS count
FROM information_schema.processlist
GROUP BY command, state
ORDER BY count DESC;

-- --------------------------------------------------------
-- 3. All current connections with detail
-- --------------------------------------------------------
SELECT
    id          AS pid,
    user,
    host,
    db,
    command,
    time        AS seconds,
    state,
    left(info, 200) AS query
FROM information_schema.processlist
ORDER BY time DESC;

-- --------------------------------------------------------
-- 4. Connections per user
-- --------------------------------------------------------
SELECT
    user,
    count(*) AS connections
FROM information_schema.processlist
GROUP BY user
ORDER BY connections DESC;

-- --------------------------------------------------------
-- 5. Connections per host
-- --------------------------------------------------------
SELECT
    substring_index(host, ':', 1) AS client_host,
    count(*)                      AS connections
FROM information_schema.processlist
GROUP BY client_host
ORDER BY connections DESC;

-- --------------------------------------------------------
-- 6. Long-running queries (> 30 seconds)
-- --------------------------------------------------------
SELECT
    id,
    user,
    host,
    db,
    command,
    time,
    state,
    left(info, 300) AS query
FROM information_schema.processlist
WHERE time > 30
  AND command != 'Sleep'
ORDER BY time DESC;

-- --------------------------------------------------------
-- 7. Sleeping connections (holding idle connections)
-- --------------------------------------------------------
SELECT
    id,
    user,
    host,
    db,
    time                AS idle_seconds,
    left(info, 200)     AS last_query
FROM information_schema.processlist
WHERE command = 'Sleep'
ORDER BY time DESC
LIMIT 30;

-- --------------------------------------------------------
-- 8. Connection-relevant global variables
-- --------------------------------------------------------
SELECT variable_name, variable_value
FROM performance_schema.global_variables
WHERE variable_name IN (
    'max_connections',
    'max_user_connections',
    'wait_timeout',
    'interactive_timeout',
    'connect_timeout',
    'thread_cache_size',
    'back_log'
)
ORDER BY variable_name;

-- --------------------------------------------------------
-- 9. Thread cache effectiveness
-- --------------------------------------------------------
SELECT
    (SELECT variable_value FROM performance_schema.global_status    WHERE variable_name = 'Threads_created')    AS threads_created,
    (SELECT variable_value FROM performance_schema.global_status    WHERE variable_name = 'Connections')         AS total_connections,
    (SELECT variable_value FROM performance_schema.global_variables WHERE variable_name = 'thread_cache_size')   AS thread_cache_size,
    round(
        100.0
        * (SELECT variable_value FROM performance_schema.global_status WHERE variable_name = 'Threads_created')
        / nullif((SELECT variable_value FROM performance_schema.global_status WHERE variable_name = 'Connections'), 0)
    , 2)                                                                                                          AS thread_cache_miss_pct;

-- --------------------------------------------------------
-- 10. Kill a specific connection (uncomment to use)
-- --------------------------------------------------------
-- KILL CONNECTION <pid>;
