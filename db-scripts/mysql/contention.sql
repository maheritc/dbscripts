-- ============================================================
-- MySQL: Contention & Wait Event Diagnostics
-- Requires: performance_schema enabled
-- ============================================================

-- --------------------------------------------------------
-- 1. Top wait events by total wait time
-- --------------------------------------------------------
SELECT
    event_name,
    count_star                              AS occurrences,
    round(sum_timer_wait / 1e9, 2)         AS total_wait_ms,
    round(avg_timer_wait / 1e9, 2)         AS avg_wait_ms,
    round(max_timer_wait / 1e9, 2)         AS max_wait_ms
FROM performance_schema.events_waits_summary_global_by_event_name
WHERE sum_timer_wait > 0
  AND event_name NOT LIKE 'idle%'
ORDER BY sum_timer_wait DESC
LIMIT 20;

-- --------------------------------------------------------
-- 2. Wait events by thread (active contention per session)
-- --------------------------------------------------------
SELECT
    t.processlist_id  AS pid,
    t.processlist_user AS user,
    t.processlist_db  AS db,
    w.event_name,
    round(w.timer_wait / 1e9, 2)  AS wait_ms,
    w.object_schema,
    w.object_name,
    w.index_name,
    w.operation
FROM performance_schema.events_waits_current w
JOIN performance_schema.threads t ON t.thread_id = w.thread_id
WHERE w.event_name != 'idle'
  AND t.processlist_id IS NOT NULL
ORDER BY w.timer_wait DESC;

-- --------------------------------------------------------
-- 3. Table I/O contention (hottest tables by wait time)
-- --------------------------------------------------------
SELECT
    object_schema,
    object_name                              AS table_name,
    count_star                               AS total_ios,
    round(sum_timer_wait / 1e9, 2)          AS total_wait_ms,
    round(sum_timer_read / 1e9, 2)          AS read_wait_ms,
    round(sum_timer_write / 1e9, 2)         AS write_wait_ms,
    round(avg_timer_wait / 1e9, 2)          AS avg_wait_ms
FROM performance_schema.table_io_waits_summary_by_table
WHERE object_schema NOT IN ('mysql', 'performance_schema', 'information_schema', 'sys')
ORDER BY sum_timer_wait DESC
LIMIT 20;

-- --------------------------------------------------------
-- 4. Index-level I/O contention
-- --------------------------------------------------------
SELECT
    object_schema,
    object_name   AS table_name,
    index_name,
    count_star    AS access_count,
    round(sum_timer_wait / 1e9, 2)   AS total_wait_ms,
    round(avg_timer_wait / 1e9, 2)   AS avg_wait_ms
FROM performance_schema.table_io_waits_summary_by_index_usage
WHERE object_schema NOT IN ('mysql', 'performance_schema', 'information_schema', 'sys')
  AND count_star > 0
ORDER BY sum_timer_wait DESC
LIMIT 20;

-- --------------------------------------------------------
-- 5. Table lock contention
-- --------------------------------------------------------
SELECT
    object_schema,
    object_name                              AS table_name,
    count_star                               AS lock_requests,
    round(sum_timer_wait / 1e9, 2)          AS total_wait_ms,
    round(avg_timer_wait / 1e9, 2)          AS avg_wait_ms,
    count_read                               AS read_locks,
    count_write                              AS write_locks,
    count_read_with_shared_locks             AS shared_read_locks,
    count_read_high_priority                 AS high_priority_reads
FROM performance_schema.table_lock_waits_summary_by_table
WHERE object_schema NOT IN ('mysql', 'performance_schema', 'information_schema', 'sys')
  AND count_star > 0
ORDER BY sum_timer_wait DESC
LIMIT 20;

-- --------------------------------------------------------
-- 6. File I/O contention (datafiles, logs, etc.)
-- --------------------------------------------------------
SELECT
    event_name,
    count_star                               AS io_requests,
    round(sum_timer_wait / 1e9, 2)          AS total_wait_ms,
    round(avg_timer_wait / 1e9, 2)          AS avg_wait_ms,
    round(sum_number_of_bytes_read / 1024 / 1024, 2)    AS read_mb,
    round(sum_number_of_bytes_write / 1024 / 1024, 2)   AS write_mb
FROM performance_schema.file_summary_by_event_name
WHERE count_star > 0
ORDER BY sum_timer_wait DESC
LIMIT 20;

-- --------------------------------------------------------
-- 7. Mutex / mutex spin contention (InnoDB internals)
-- --------------------------------------------------------
SELECT
    event_name,
    count_star,
    round(sum_timer_wait / 1e9, 2) AS total_wait_ms,
    round(avg_timer_wait / 1e9, 2) AS avg_wait_ms,
    count_star - count_timed       AS non_timed_waits
FROM performance_schema.events_waits_summary_global_by_event_name
WHERE event_name LIKE 'wait/synch/mutex/innodb%'
  AND count_star > 0
ORDER BY sum_timer_wait DESC
LIMIT 20;

-- --------------------------------------------------------
-- 8. Queries currently waiting on a lock or I/O
-- --------------------------------------------------------
SELECT
    p.id          AS pid,
    p.user,
    p.host,
    p.db,
    p.command,
    p.time        AS seconds_running,
    p.state,
    left(p.info, 200) AS query
FROM information_schema.processlist p
WHERE p.state IN (
    'Waiting for table lock',
    'Waiting for table metadata lock',
    'Waiting for table flush',
    'Waiting for lock',
    'System lock',
    'Reading from net',
    'Locked'
)
ORDER BY p.time DESC;
