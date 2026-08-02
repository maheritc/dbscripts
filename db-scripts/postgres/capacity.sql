-- ============================================================
-- PostgreSQL: Capacity & Storage Diagnostics
-- ============================================================

-- --------------------------------------------------------
-- 1. Database sizes
-- --------------------------------------------------------
SELECT
    datname                                    AS database_name,
    pg_size_pretty(pg_database_size(datname)) AS size,
    pg_database_size(datname)                  AS size_bytes
FROM pg_database
ORDER BY pg_database_size(datname) DESC;

-- --------------------------------------------------------
-- 2. Top 30 largest tables (heap + toast + indexes)
-- --------------------------------------------------------
SELECT
    n.nspname                                          AS schema_name,
    c.relname                                          AS table_name,
    pg_size_pretty(pg_total_relation_size(c.oid))      AS total_size,
    pg_size_pretty(pg_relation_size(c.oid))            AS table_size,
    pg_size_pretty(pg_indexes_size(c.oid))             AS indexes_size,
    pg_size_pretty(
        pg_total_relation_size(c.oid)
        - pg_relation_size(c.oid)
        - pg_indexes_size(c.oid)
    )                                                  AS toast_size,
    c.reltuples::bigint                                AS estimated_rows
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE c.relkind = 'r'
  AND n.nspname NOT IN ('pg_catalog', 'information_schema')
ORDER BY pg_total_relation_size(c.oid) DESC
LIMIT 30;

-- --------------------------------------------------------
-- 3. Top 20 largest indexes
-- --------------------------------------------------------
SELECT
    n.nspname                                      AS schema_name,
    t.relname                                      AS table_name,
    i.relname                                      AS index_name,
    pg_size_pretty(pg_relation_size(i.oid))        AS index_size,
    pg_relation_size(i.oid)                        AS index_bytes,
    ix.indisunique                                 AS is_unique,
    ix.indisprimary                                AS is_primary
FROM pg_index ix
JOIN pg_class i ON i.oid = ix.indexrelid
JOIN pg_class t ON t.oid = ix.indrelid
JOIN pg_namespace n ON n.oid = t.relnamespace
WHERE n.nspname NOT IN ('pg_catalog', 'information_schema')
ORDER BY pg_relation_size(i.oid) DESC
LIMIT 20;

-- --------------------------------------------------------
-- 4. Table bloat estimate
--    (requires pg_catalog access; approximation only)
-- --------------------------------------------------------
SELECT
    schemaname,
    tablename,
    pg_size_pretty(real_size)         AS real_size,
    pg_size_pretty(bloat_size)        AS bloat_size,
    round(bloat_pct, 1)               AS bloat_pct,
    is_na                             AS stats_unavailable
FROM (
    SELECT
        schemaname,
        tablename,
        (relpages::bigint * current_setting('block_size')::bigint) AS real_size,
        CASE WHEN relpages - est_pages > 0
             THEN (relpages - est_pages)::bigint * current_setting('block_size')::bigint
             ELSE 0
        END                                                          AS bloat_size,
        CASE WHEN relpages > 0
             THEN 100.0 * (relpages - est_pages) / relpages
             ELSE 0
        END                                                          AS bloat_pct,
        is_na
    FROM (
        SELECT
            ns.nspname                                            AS schemaname,
            tbl.relname                                           AS tablename,
            tbl.relpages,
            ceil(
                tbl.reltuples * (
                    23 + COALESCE(nullhdr + 4, 0)
                    + CASE WHEN tbl.relhasoids THEN 4 ELSE 0 END
                ) / (current_setting('block_size')::integer - 24.0)
            )::integer                                            AS est_pages,
            (tbl.reltuples = -1)                                  AS is_na
        FROM pg_class tbl
        JOIN pg_namespace ns ON ns.oid = tbl.relnamespace
        WHERE tbl.relkind = 'r'
          AND ns.nspname NOT IN ('pg_catalog', 'information_schema')
    ) sub
) bloat
WHERE bloat_pct > 10
ORDER BY bloat_size DESC
LIMIT 30;

-- --------------------------------------------------------
-- 5. Tablespace usage
-- --------------------------------------------------------
SELECT
    spcname                                          AS tablespace_name,
    pg_size_pretty(pg_tablespace_size(spcname))     AS size,
    pg_tablespace_location(oid)                      AS location
FROM pg_tablespace
ORDER BY pg_tablespace_size(spcname) DESC;

-- --------------------------------------------------------
-- 6. Row counts and dead tuple accumulation
-- --------------------------------------------------------
SELECT
    schemaname,
    relname           AS table_name,
    n_live_tup        AS live_rows,
    n_dead_tup        AS dead_rows,
    round(100.0 * n_dead_tup / nullif(n_live_tup + n_dead_tup, 0), 2) AS dead_pct,
    last_vacuum,
    last_autovacuum
FROM pg_stat_user_tables
ORDER BY n_dead_tup DESC
LIMIT 30;

-- --------------------------------------------------------
-- 7. Temporary file usage (spill to disk)
-- --------------------------------------------------------
SELECT
    datname,
    temp_files,
    pg_size_pretty(temp_bytes) AS temp_size,
    temp_bytes
FROM pg_stat_database
WHERE temp_bytes > 0
ORDER BY temp_bytes DESC;

-- --------------------------------------------------------
-- 8. WAL / checkpoint activity
-- --------------------------------------------------------
SELECT
    checkpoints_timed,
    checkpoints_req,
    buffers_checkpoint,
    buffers_clean,
    buffers_backend,
    buffers_alloc,
    pg_size_pretty(buffers_checkpoint * current_setting('block_size')::bigint) AS checkpoint_written,
    pg_size_pretty(buffers_backend   * current_setting('block_size')::bigint) AS backend_written,
    stats_reset
FROM pg_stat_bgwriter;
