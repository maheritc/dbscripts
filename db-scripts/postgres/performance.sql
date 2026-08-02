-- ============================================================
-- PostgreSQL: Performance Diagnostics
-- Requires: pg_stat_statements extension enabled
-- ============================================================

-- --------------------------------------------------------
-- 1. Top 20 slowest queries (average execution time)
-- --------------------------------------------------------
SELECT
    userid::regrole                     AS user_name,
    dbid::regdatabase                   AS database_name,
    calls,
    round(total_exec_time::numeric, 2)  AS total_ms,
    round(mean_exec_time::numeric, 2)   AS avg_ms,
    round(stddev_exec_time::numeric, 2) AS stddev_ms,
    rows,
    round((100 * total_exec_time / sum(total_exec_time) OVER ())::numeric, 2) AS pct_total,
    left(query, 120)                    AS query_snippet
FROM pg_stat_statements
ORDER BY mean_exec_time DESC
LIMIT 20;

-- --------------------------------------------------------
-- 2. Top 20 queries by total execution time
-- --------------------------------------------------------
SELECT
    userid::regrole                     AS user_name,
    dbid::regdatabase                   AS database_name,
    calls,
    round(total_exec_time::numeric, 2)  AS total_ms,
    round(mean_exec_time::numeric, 2)   AS avg_ms,
    rows,
    round((100 * total_exec_time / sum(total_exec_time) OVER ())::numeric, 2) AS pct_total,
    left(query, 120)                    AS query_snippet
FROM pg_stat_statements
ORDER BY total_exec_time DESC
LIMIT 20;

-- --------------------------------------------------------
-- 3. Queries with highest I/O (shared blocks hit+read)
-- --------------------------------------------------------
SELECT
    calls,
    round(mean_exec_time::numeric, 2)       AS avg_ms,
    shared_blks_hit + shared_blks_read      AS total_blks,
    shared_blks_hit                         AS blks_hit,
    shared_blks_read                        AS blks_read,
    round(
        100.0 * shared_blks_hit
        / nullif(shared_blks_hit + shared_blks_read, 0), 2
    )                                       AS hit_pct,
    left(query, 120)                        AS query_snippet
FROM pg_stat_statements
ORDER BY (shared_blks_hit + shared_blks_read) DESC
LIMIT 20;

-- --------------------------------------------------------
-- 4. Cache hit ratio (target >= 99%)
-- --------------------------------------------------------
SELECT
    sum(heap_blks_read)  AS heap_read,
    sum(heap_blks_hit)   AS heap_hit,
    round(
        100.0 * sum(heap_blks_hit)
        / nullif(sum(heap_blks_hit) + sum(heap_blks_read), 0), 2
    )                    AS cache_hit_pct
FROM pg_statio_user_tables;

-- --------------------------------------------------------
-- 5. Sequential vs index scans per table
-- --------------------------------------------------------
SELECT
    schemaname,
    relname                          AS table_name,
    seq_scan,
    seq_tup_read,
    idx_scan,
    idx_tup_fetch,
    round(
        100.0 * seq_scan
        / nullif(seq_scan + idx_scan, 0), 2
    )                                AS seq_scan_pct
FROM pg_stat_user_tables
WHERE seq_scan + idx_scan > 0
ORDER BY seq_scan DESC
LIMIT 30;

-- --------------------------------------------------------
-- 6. Unused indexes (no scans since last stats reset)
-- --------------------------------------------------------
SELECT
    schemaname,
    relname     AS table_name,
    indexrelname AS index_name,
    idx_scan,
    pg_size_pretty(pg_relation_size(indexrelid)) AS index_size
FROM pg_stat_user_indexes
WHERE idx_scan = 0
  AND indexrelid NOT IN (
      SELECT conindid FROM pg_constraint WHERE contype IN ('p','u')
  )
ORDER BY pg_relation_size(indexrelid) DESC;

-- --------------------------------------------------------
-- 7. Long-running queries (running > 5 minutes)
-- --------------------------------------------------------
SELECT
    pid,
    now() - pg_stat_activity.query_start AS duration,
    usename,
    datname,
    state,
    wait_event_type,
    wait_event,
    left(query, 200) AS query_snippet
FROM pg_stat_activity
WHERE state != 'idle'
  AND query_start < now() - interval '5 minutes'
ORDER BY duration DESC;

-- --------------------------------------------------------
-- 8. Autovacuum / analyze frequency per table
-- --------------------------------------------------------
SELECT
    schemaname,
    relname                     AS table_name,
    n_dead_tup,
    n_live_tup,
    round(100.0 * n_dead_tup / nullif(n_live_tup + n_dead_tup, 0), 2) AS dead_pct,
    last_vacuum,
    last_autovacuum,
    last_analyze,
    last_autoanalyze,
    vacuum_count,
    autovacuum_count
FROM pg_stat_user_tables
ORDER BY n_dead_tup DESC
LIMIT 30;

-- --------------------------------------------------------
-- 9. Index usage efficiency
-- --------------------------------------------------------
SELECT
    t.schemaname,
    t.relname        AS table_name,
    t.seq_scan,
    t.idx_scan,
    i.indexrelname   AS index_name,
    i.idx_scan       AS index_scans,
    i.idx_tup_read,
    i.idx_tup_fetch
FROM pg_stat_user_tables t
JOIN pg_stat_user_indexes i ON t.relid = i.relid
ORDER BY i.idx_scan DESC
LIMIT 30;

-- --------------------------------------------------------
-- 10. Transaction wraparound risk (age of oldest XID)
-- --------------------------------------------------------
SELECT
    datname,
    age(datfrozenxid)                        AS xid_age,
    2147483648 - age(datfrozenxid)           AS xids_remaining,
    round(100.0 * age(datfrozenxid) / 2147483648, 2) AS wraparound_pct
FROM pg_database
ORDER BY age(datfrozenxid) DESC;
