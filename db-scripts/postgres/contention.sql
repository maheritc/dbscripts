-- ============================================================
-- PostgreSQL: Contention & Wait Event Diagnostics
-- ============================================================

-- --------------------------------------------------------
-- 1. Current wait events by type and event
-- --------------------------------------------------------
SELECT
    wait_event_type,
    wait_event,
    count(*)          AS session_count,
    state
FROM pg_stat_activity
WHERE wait_event IS NOT NULL
  AND pid <> pg_backend_pid()
GROUP BY wait_event_type, wait_event, state
ORDER BY session_count DESC;

-- --------------------------------------------------------
-- 2. Idle-in-transaction sessions (hold locks without working)
-- --------------------------------------------------------
SELECT
    pid,
    usename,
    datname,
    now() - xact_start        AS txn_age,
    now() - query_start       AS query_age,
    state,
    left(query, 200)          AS last_query
FROM pg_stat_activity
WHERE state = 'idle in transaction'
ORDER BY xact_start;

-- --------------------------------------------------------
-- 3. Row-level contention: tables with highest hot update rate
-- --------------------------------------------------------
SELECT
    schemaname,
    relname            AS table_name,
    n_tup_upd          AS updates,
    n_tup_hot_upd      AS hot_updates,
    round(100.0 * n_tup_hot_upd / nullif(n_tup_upd, 0), 2) AS hot_update_pct,
    n_tup_ins          AS inserts,
    n_tup_del          AS deletes
FROM pg_stat_user_tables
WHERE n_tup_upd > 0
ORDER BY n_tup_upd DESC
LIMIT 20;

-- --------------------------------------------------------
-- 4. Tuple contention: tables with most heap fetches
--    (high heap_blks_read vs hit = pressure on shared buffers)
-- --------------------------------------------------------
SELECT
    schemaname,
    relname                            AS table_name,
    heap_blks_read,
    heap_blks_hit,
    round(100.0 * heap_blks_hit
        / nullif(heap_blks_hit + heap_blks_read, 0), 2) AS cache_hit_pct,
    idx_blks_read,
    idx_blks_hit
FROM pg_statio_user_tables
WHERE heap_blks_read + heap_blks_hit > 0
ORDER BY heap_blks_read DESC
LIMIT 20;

-- --------------------------------------------------------
-- 5. Background writer contention (buffers_backend_fsync > 0
--    means backends are doing fsync work themselves)
-- --------------------------------------------------------
SELECT
    buffers_checkpoint,
    buffers_clean,
    maxwritten_clean,
    buffers_backend,
    buffers_backend_fsync,
    buffers_alloc,
    stats_reset
FROM pg_stat_bgwriter;

-- --------------------------------------------------------
-- 6. Replication lag (standby contention / slot bloat)
-- --------------------------------------------------------
SELECT
    slot_name,
    slot_type,
    active,
    pg_size_pretty(
        pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn)
    )                   AS lag_bytes,
    restart_lsn,
    confirmed_flush_lsn
FROM pg_replication_slots
ORDER BY pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn) DESC;

-- --------------------------------------------------------
-- 7. Lock contention summary from pg_stat_activity
-- --------------------------------------------------------
SELECT
    count(*) FILTER (WHERE state = 'active')               AS active,
    count(*) FILTER (WHERE state = 'idle')                 AS idle,
    count(*) FILTER (WHERE state = 'idle in transaction')  AS idle_in_txn,
    count(*) FILTER (WHERE wait_event_type = 'Lock')       AS waiting_on_lock,
    count(*) FILTER (WHERE wait_event_type = 'LWLock')     AS waiting_on_lwlock,
    count(*) FILTER (WHERE wait_event_type = 'IO')         AS waiting_on_io,
    count(*)                                               AS total
FROM pg_stat_activity
WHERE pid <> pg_backend_pid();

-- --------------------------------------------------------
-- 8. Vacuum contention (tables blocked from autovacuum)
-- --------------------------------------------------------
SELECT
    schemaname,
    relname               AS table_name,
    n_dead_tup,
    last_autovacuum,
    last_vacuum,
    autovacuum_count,
    pg_size_pretty(pg_total_relation_size(relid)) AS total_size
FROM pg_stat_user_tables
WHERE n_dead_tup > 10000
ORDER BY n_dead_tup DESC
LIMIT 20;
