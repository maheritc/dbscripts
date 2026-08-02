-- ============================================================
-- MySQL: Capacity & Storage Diagnostics
-- ============================================================

-- --------------------------------------------------------
-- 1. Database sizes
-- --------------------------------------------------------
SELECT
    table_schema                                           AS database_name,
    round(sum(data_length + index_length) / 1024 / 1024, 2) AS total_size_mb,
    round(sum(data_length) / 1024 / 1024, 2)             AS data_size_mb,
    round(sum(index_length) / 1024 / 1024, 2)            AS index_size_mb,
    round(sum(data_free) / 1024 / 1024, 2)               AS free_space_mb,
    count(*)                                              AS table_count
FROM information_schema.tables
WHERE table_schema NOT IN ('mysql', 'performance_schema', 'information_schema', 'sys')
GROUP BY table_schema
ORDER BY total_size_mb DESC;

-- --------------------------------------------------------
-- 2. Top 30 largest tables
-- --------------------------------------------------------
SELECT
    table_schema                                                       AS db,
    table_name,
    engine,
    table_rows                                                         AS est_rows,
    round(data_length / 1024 / 1024, 2)                               AS data_mb,
    round(index_length / 1024 / 1024, 2)                              AS index_mb,
    round((data_length + index_length) / 1024 / 1024, 2)             AS total_mb,
    round(data_free / 1024 / 1024, 2)                                 AS free_mb,
    round(100.0 * data_free / nullif(data_length + index_length, 0), 1) AS frag_pct
FROM information_schema.tables
WHERE table_schema NOT IN ('mysql', 'performance_schema', 'information_schema', 'sys')
  AND table_type = 'BASE TABLE'
ORDER BY (data_length + index_length) DESC
LIMIT 30;

-- --------------------------------------------------------
-- 3. InnoDB buffer pool status
-- --------------------------------------------------------
SELECT
    variable_name,
    round(variable_value / 1024 / 1024, 2) AS value_mb
FROM performance_schema.global_status
WHERE variable_name IN (
    'Innodb_buffer_pool_bytes_data',
    'Innodb_buffer_pool_bytes_dirty',
    'Innodb_buffer_pool_pages_total',
    'Innodb_buffer_pool_pages_free',
    'Innodb_buffer_pool_pages_dirty',
    'Innodb_buffer_pool_pages_flushed'
);

-- --------------------------------------------------------
-- 4. Tables with highest fragmentation (candidates for OPTIMIZE)
-- --------------------------------------------------------
SELECT
    table_schema,
    table_name,
    engine,
    round(data_length / 1024 / 1024, 2)   AS data_mb,
    round(data_free / 1024 / 1024, 2)     AS free_mb,
    round(100.0 * data_free / nullif(data_length, 0), 1) AS frag_pct,
    table_rows
FROM information_schema.tables
WHERE table_schema NOT IN ('mysql', 'performance_schema', 'information_schema', 'sys')
  AND data_free > 0
  AND engine = 'InnoDB'
ORDER BY data_free DESC
LIMIT 30;

-- --------------------------------------------------------
-- 5. Row format and compression info
-- --------------------------------------------------------
SELECT
    table_schema,
    table_name,
    engine,
    row_format,
    create_options,
    round((data_length + index_length) / 1024 / 1024, 2) AS total_mb
FROM information_schema.tables
WHERE table_schema NOT IN ('mysql', 'performance_schema', 'information_schema', 'sys')
  AND table_type = 'BASE TABLE'
ORDER BY (data_length + index_length) DESC
LIMIT 30;

-- --------------------------------------------------------
-- 6. InnoDB tablespace files (per-file stats if innodb_file_per_table)
-- --------------------------------------------------------
SELECT
    space,
    name,
    round(allocated_size / 1024 / 1024, 2) AS allocated_mb
FROM information_schema.innodb_tablespaces
WHERE name NOT LIKE 'mysql/%'
  AND name NOT LIKE 'sys/%'
ORDER BY allocated_size DESC
LIMIT 30;

-- --------------------------------------------------------
-- 7. Binary log disk usage
-- --------------------------------------------------------
SHOW BINARY LOGS;

-- --------------------------------------------------------
-- 8. Key variable settings relevant to capacity
-- --------------------------------------------------------
SELECT variable_name, variable_value
FROM performance_schema.global_variables
WHERE variable_name IN (
    'innodb_buffer_pool_size',
    'innodb_log_file_size',
    'innodb_log_buffer_size',
    'max_heap_table_size',
    'tmp_table_size',
    'key_buffer_size',
    'innodb_data_home_dir',
    'datadir',
    'innodb_file_per_table'
)
ORDER BY variable_name;
