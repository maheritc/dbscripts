-- ============================================================
-- MySQL: Performance Diagnostics
-- Requires: performance_schema enabled (default on MySQL 5.6+)
-- ============================================================

-- --------------------------------------------------------
-- 1. Top 20 queries by total latency (sys schema)
-- --------------------------------------------------------
SELECT
    digest_text                                   AS query_digest,
    count_star                                    AS executions,
    round(avg_timer_wait / 1e9, 2)               AS avg_ms,
    round(sum_timer_wait / 1e9, 2)               AS total_ms,
    round(max_timer_wait / 1e9, 2)               AS max_ms,
    sum_rows_sent                                 AS rows_sent,
    sum_rows_examined                             AS rows_examined,
    round(sum_rows_examined / nullif(sum_rows_sent, 0), 1) AS rows_examined_per_sent,
    schema_name
FROM performance_schema.events_statements_summary_by_digest
WHERE schema_name IS NOT NULL
ORDER BY sum_timer_wait DESC
LIMIT 20;

-- --------------------------------------------------------
-- 2. Top 20 queries by average latency
-- --------------------------------------------------------
SELECT
    digest_text                           AS query_digest,
    count_star                            AS executions,
    round(avg_timer_wait / 1e9, 2)       AS avg_ms,
    round(sum_timer_wait / 1e9, 2)       AS total_ms,
    sum_rows_examined                     AS rows_examined,
    schema_name
FROM performance_schema.events_statements_summary_by_digest
WHERE schema_name IS NOT NULL
  AND count_star >= 5
ORDER BY avg_timer_wait DESC
LIMIT 20;

-- --------------------------------------------------------
-- 3. Queries doing full table scans (no index)
-- --------------------------------------------------------
SELECT
    digest_text                           AS query_digest,
    count_star                            AS executions,
    sum_no_index_used                     AS full_scans,
    sum_no_good_index_used                AS bad_index_used,
    round(avg_timer_wait / 1e9, 2)       AS avg_ms,
    schema_name
FROM performance_schema.events_statements_summary_by_digest
WHERE sum_no_index_used > 0
  AND schema_name IS NOT NULL
ORDER BY sum_no_index_used DESC
LIMIT 20;

-- --------------------------------------------------------
-- 4. InnoDB buffer pool hit ratio (target > 99%)
-- --------------------------------------------------------
SELECT
    variable_name,
    variable_value
FROM performance_schema.global_status
WHERE variable_name IN (
    'Innodb_buffer_pool_reads',
    'Innodb_buffer_pool_read_requests',
    'Innodb_buffer_pool_pages_total',
    'Innodb_buffer_pool_pages_free',
    'Innodb_buffer_pool_pages_dirty'
);

SELECT
    round(
        100 - (
            (SELECT variable_value FROM performance_schema.global_status WHERE variable_name = 'Innodb_buffer_pool_reads')
            / nullif(
                (SELECT variable_value FROM performance_schema.global_status WHERE variable_name = 'Innodb_buffer_pool_read_requests'),
                0
            ) * 100
        ), 4
    ) AS buffer_pool_hit_pct;

-- --------------------------------------------------------
-- 5. Table I/O statistics (most-read tables)
-- --------------------------------------------------------
SELECT
    object_schema,
    object_name             AS table_name,
    count_read,
    count_write,
    count_fetch,
    count_insert,
    count_update,
    count_delete,
    round(sum_timer_read / 1e9, 2)   AS read_ms,
    round(sum_timer_write / 1e9, 2)  AS write_ms
FROM performance_schema.table_io_waits_summary_by_table
WHERE object_schema NOT IN ('mysql', 'performance_schema', 'information_schema', 'sys')
ORDER BY count_read + count_write DESC
LIMIT 20;

-- --------------------------------------------------------
-- 6. Index usage per table
-- --------------------------------------------------------
SELECT
    object_schema,
    object_name    AS table_name,
    index_name,
    count_star     AS access_count,
    round(sum_timer_wait / 1e9, 2) AS total_wait_ms
FROM performance_schema.table_io_waits_summary_by_index_usage
WHERE object_schema NOT IN ('mysql', 'performance_schema', 'information_schema', 'sys')
  AND index_name IS NOT NULL
ORDER BY count_star DESC
LIMIT 30;

-- --------------------------------------------------------
-- 7. Unused indexes
-- --------------------------------------------------------
SELECT
    object_schema,
    object_name    AS table_name,
    index_name
FROM performance_schema.table_io_waits_summary_by_index_usage
WHERE index_name IS NOT NULL
  AND index_name != 'PRIMARY'
  AND count_star = 0
  AND object_schema NOT IN ('mysql', 'performance_schema', 'information_schema', 'sys')
ORDER BY object_schema, object_name;

-- --------------------------------------------------------
-- 8. Global status counters useful for performance baseline
-- --------------------------------------------------------
SELECT variable_name, variable_value
FROM performance_schema.global_status
WHERE variable_name IN (
    'Questions',
    'Com_select',
    'Com_insert',
    'Com_update',
    'Com_delete',
    'Slow_queries',
    'Select_full_join',
    'Select_scan',
    'Sort_merge_passes',
    'Created_tmp_disk_tables',
    'Created_tmp_tables',
    'Handler_read_rnd',
    'Handler_read_rnd_next'
)
ORDER BY variable_name;

-- --------------------------------------------------------
-- 9. Temp table to disk ratio (high = needs more tmp_table_size)
-- --------------------------------------------------------
SELECT
    (SELECT variable_value FROM performance_schema.global_status WHERE variable_name = 'Created_tmp_disk_tables') AS disk_tmp_tables,
    (SELECT variable_value FROM performance_schema.global_status WHERE variable_name = 'Created_tmp_tables')      AS total_tmp_tables,
    round(
        100.0
        * (SELECT variable_value FROM performance_schema.global_status WHERE variable_name = 'Created_tmp_disk_tables')
        / nullif((SELECT variable_value FROM performance_schema.global_status WHERE variable_name = 'Created_tmp_tables'), 0)
    , 2)                                                                                                           AS disk_tmp_pct;
