-- ============================================================
-- MySQL: Lock Diagnostics
-- Requires: performance_schema enabled
-- ============================================================

-- --------------------------------------------------------
-- 1. Current InnoDB lock waits
-- --------------------------------------------------------
SELECT
    r.trx_id                           AS waiting_trx_id,
    r.trx_mysql_thread_id              AS waiting_thread,
    r.trx_query                        AS waiting_query,
    r.trx_started                      AS waiting_started,
    timediff(now(), r.trx_started)     AS waiting_age,
    b.trx_id                           AS blocking_trx_id,
    b.trx_mysql_thread_id              AS blocking_thread,
    b.trx_query                        AS blocking_query,
    b.trx_started                      AS blocking_started,
    timediff(now(), b.trx_started)     AS blocking_age
FROM information_schema.innodb_lock_waits w
JOIN information_schema.innodb_trx r ON r.trx_id = w.requesting_trx_id
JOIN information_schema.innodb_trx b ON b.trx_id = w.blocking_trx_id;

-- --------------------------------------------------------
-- 2. All current InnoDB transactions
-- --------------------------------------------------------
SELECT
    trx_id,
    trx_state,
    trx_started,
    timediff(now(), trx_started)       AS txn_age,
    trx_requested_lock_id,
    trx_wait_started,
    trx_mysql_thread_id                AS thread_id,
    trx_tables_in_use,
    trx_tables_locked,
    trx_lock_structs,
    trx_rows_locked,
    trx_rows_modified,
    left(trx_query, 200)               AS query_snippet
FROM information_schema.innodb_trx
ORDER BY trx_started;

-- --------------------------------------------------------
-- 3. Lock details (MySQL 5.7 / 8.0 compatible)
-- --------------------------------------------------------
-- MySQL 5.7: use information_schema.innodb_locks
-- MySQL 8.0: use performance_schema.data_locks

-- MySQL 5.7:
SELECT
    lock_id,
    lock_trx_id,
    lock_mode,
    lock_type,
    lock_table,
    lock_index,
    lock_rec,
    lock_data
FROM information_schema.innodb_locks
ORDER BY lock_trx_id;

-- MySQL 8.0+:
-- SELECT
--     ENGINE_LOCK_ID,
--     ENGINE_TRANSACTION_ID,
--     THREAD_ID,
--     OBJECT_SCHEMA,
--     OBJECT_NAME,
--     INDEX_NAME,
--     LOCK_TYPE,
--     LOCK_MODE,
--     LOCK_STATUS,
--     LOCK_DATA
-- FROM performance_schema.data_locks
-- ORDER BY ENGINE_TRANSACTION_ID;

-- --------------------------------------------------------
-- 4. Lock wait details (MySQL 8.0+)
-- --------------------------------------------------------
-- SELECT
--     REQUESTING_ENGINE_LOCK_ID,
--     BLOCKING_ENGINE_LOCK_ID,
--     REQUESTING_ENGINE_TRANSACTION_ID,
--     BLOCKING_ENGINE_TRANSACTION_ID,
--     REQUESTING_THREAD_ID,
--     BLOCKING_THREAD_ID
-- FROM performance_schema.data_lock_waits;

-- --------------------------------------------------------
-- 5. Metadata locks (DDL locks) - MySQL 5.7+
-- --------------------------------------------------------
SELECT
    object_type,
    object_schema,
    object_name,
    lock_type,
    lock_status,
    source,
    owner_thread_id
FROM performance_schema.metadata_locks
ORDER BY lock_status, owner_thread_id;

-- --------------------------------------------------------
-- 6. Threads holding metadata locks (join with processlist)
-- --------------------------------------------------------
SELECT
    ml.object_schema,
    ml.object_name,
    ml.lock_type,
    ml.lock_status,
    p.id                          AS process_id,
    p.user,
    p.host,
    p.db,
    p.command,
    p.time                        AS seconds,
    p.state,
    left(p.info, 200)             AS query
FROM performance_schema.metadata_locks ml
JOIN performance_schema.threads t ON t.thread_id = ml.owner_thread_id
JOIN information_schema.processlist p ON p.id = t.processlist_id
WHERE ml.lock_status = 'GRANTED'
ORDER BY p.time DESC;

-- --------------------------------------------------------
-- 7. Kill a blocking connection (uncomment to use)
-- --------------------------------------------------------
-- KILL <thread_id>;

-- --------------------------------------------------------
-- 8. InnoDB lock monitor output (verbose)
-- --------------------------------------------------------
-- SHOW ENGINE INNODB STATUS\G
