# Database Performance Diagnostics — SQL Script Library

A collection of ready-to-run SQL scripts for diagnosing performance, capacity, contention, lock, and connection issues across multiple database engines.

---

## Directory Structure

```
db-scripts/
├── postgres/
│   ├── performance.sql
│   ├── capacity.sql
│   ├── contention.sql
│   ├── locks.sql
│   └── connections.sql
└── mysql/
    ├── performance.sql
    ├── capacity.sql
    ├── contention.sql
    ├── locks.sql
    └── connections.sql
```

---

## Script Categories

| File | Purpose |
|---|---|
| `performance.sql` | Identify slow, high-cost, or high-I/O queries; cache hit ratios; index efficiency |
| `capacity.sql` | Table/database sizes, fragmentation, bloat, storage pressure |
| `contention.sql` | Wait events, hot tables, idle-in-transaction sessions, background writer pressure |
| `locks.sql` | Active locks, blocking chains, metadata/advisory locks |
| `connections.sql` | Connection counts vs limits, idle sessions, per-user/host breakdown |

---

## PostgreSQL

**Minimum version:** 9.6+  
**Required extension:** `pg_stat_statements` (for `performance.sql`)

```sql
-- Enable pg_stat_statements (add to postgresql.conf, then restart)
shared_preload_libraries = 'pg_stat_statements'

-- Create extension in the target database
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;
```

### Script Reference

#### performance.sql
| Query | What it finds |
|---|---|
| Top 20 by avg latency | Slowest individual query executions |
| Top 20 by total time | Queries consuming the most cumulative CPU/time |
| Highest I/O queries | Queries with the most block reads (buffer pressure) |
| Cache hit ratio | Shared buffer effectiveness (target ≥ 99%) |
| Sequential scans | Tables being scanned without index use |
| Unused indexes | Indexes with zero scans since last stats reset |
| Long-running queries | Active queries running > 5 minutes |
| Autovacuum frequency | Dead tuple accumulation and vacuum lag |
| XID wraparound risk | Transaction ID age — alert if > 1.5B |

#### capacity.sql
| Query | What it finds |
|---|---|
| Database sizes | Total size per database |
| Top 30 largest tables | Heap, index, and TOAST breakdown |
| Top 20 largest indexes | Index size with uniqueness/PK flags |
| Table bloat estimate | Wasted space in heap pages |
| Tablespace usage | Size and path per tablespace |
| Dead tuple accumulation | Tables needing vacuum attention |
| Temp file spill | Sorts/hashes spilling to disk (work_mem pressure) |
| WAL/checkpoint stats | Background writer load and checkpoint frequency |

#### locks.sql
| Query | What it finds |
|---|---|
| All current locks | Lock type, mode, and grant status per PID |
| Blocking tree | Recursive chain of who is blocking whom |
| Table-level lock summary | Lock mode count and wait presence per table |
| Advisory locks | Application-managed advisory lock inventory |
| Lock wait age | Sessions waiting on locks with elapsed time |

#### contention.sql
| Query | What it finds |
|---|---|
| Wait events by type | Session count per wait event (Lock, LWLock, IO, etc.) |
| Idle-in-transaction | Sessions holding open transactions without executing |
| Hot update rate | Tables with high UPDATE volume (row-level contention) |
| Buffer cache pressure | Tables with high physical block reads |
| Background writer | `buffers_backend_fsync > 0` signals bgwriter falling behind |
| Replication slot lag | WAL retained per slot (slot bloat risk) |
| Session state summary | Active / idle / idle-in-txn / waiting counts |
| Vacuum contention | Tables with high dead tuples blocked from autovacuum |

#### connections.sql
| Query | What it finds |
|---|---|
| Connections vs max | Used / reserved / available connection slots |
| State breakdown | Active, idle, idle-in-transaction counts |
| Connections per database | Per-db usage vs connection limit |
| Connections per user | Per-role usage vs role connection limit |
| Idle-in-transaction | Sessions in open transaction with elapsed time |
| All active sessions | Full session list with client IP and application name |
| Terminate idle sessions | Template to kill idle sessions older than 10 minutes |

---

## MySQL

**Minimum version:** 5.7+ (some queries note 8.0 variants)  
**Required:** `performance_schema = ON` (default since MySQL 5.6)

```sql
-- Verify performance_schema is enabled
SHOW VARIABLES LIKE 'performance_schema';

-- Check instruments are enabled (if queries return no rows)
UPDATE performance_schema.setup_instruments
SET ENABLED = 'YES', TIMED = 'YES'
WHERE NAME LIKE 'wait/%';

UPDATE performance_schema.setup_consumers
SET ENABLED = 'YES'
WHERE NAME IN ('events_waits_current', 'events_waits_history', 'events_statements_history_long');
```

### Script Reference

#### performance.sql
| Query | What it finds |
|---|---|
| Top 20 by total latency | Queries consuming the most cumulative time |
| Top 20 by avg latency | Slowest individual query executions (min 5 calls) |
| Full table scans | Queries with `sum_no_index_used > 0` |
| Buffer pool hit ratio | InnoDB cache effectiveness (target > 99%) |
| Table I/O stats | Read/write counts and latency per table |
| Index usage | Access count and wait time per index |
| Unused indexes | Indexes with zero reads since last reset |
| Global status counters | Slow queries, sort spills, temp table rates |
| Temp-to-disk ratio | `Created_tmp_disk_tables` / `Created_tmp_tables` (target < 5%) |

#### capacity.sql
| Query | What it finds |
|---|---|
| Database sizes | Data + index + free space per schema |
| Top 30 largest tables | Fragmentation percentage included |
| InnoDB buffer pool | Pages total / free / dirty |
| Fragmentation candidates | Tables with high `data_free` (OPTIMIZE TABLE targets) |
| Row format info | Compression and row format per table |
| InnoDB tablespace files | Per-file allocated size |
| Binary log usage | `SHOW BINARY LOGS` — disk consumed by binlogs |
| Capacity-relevant variables | `innodb_buffer_pool_size`, `tmp_table_size`, etc. |

#### locks.sql
| Query | What it finds |
|---|---|
| InnoDB lock waits | Waiting vs blocking transaction with age |
| Active transactions | All InnoDB transactions, rows locked/modified |
| Lock details (5.7) | `information_schema.innodb_locks` |
| Lock details (8.0+) | `performance_schema.data_locks` (commented) |
| Lock wait details (8.0+) | `performance_schema.data_lock_waits` (commented) |
| Metadata locks | DDL locks from `performance_schema.metadata_locks` |
| MDL with session info | Metadata locks joined to processlist |

#### contention.sql
| Query | What it finds |
|---|---|
| Top wait events | Global wait time by event name |
| Per-thread waits | Active wait per connected session |
| Table I/O hotspots | Total wait time per table (read vs write) |
| Index I/O contention | Wait time per index |
| Table lock contention | Read/write lock request counts and wait time |
| File I/O contention | Wait time and bytes per file event type |
| Mutex/spin waits | InnoDB internal mutex contention |
| Queries waiting on locks | Processlist filtered to lock/flush wait states |

#### connections.sql
| Query | What it finds |
|---|---|
| Connections vs max | Current / peak / refused / aborted counts |
| Thread state summary | Command + state breakdown across all sessions |
| All connections | Full processlist with query and elapsed time |
| Connections per user | Session count by MySQL user |
| Connections per host | Session count by client host |
| Long-running queries | Active queries running > 30 seconds |
| Sleeping connections | Idle sessions by age |
| Connection variables | `wait_timeout`, `thread_cache_size`, `back_log`, etc. |
| Thread cache miss rate | `Threads_created / Connections` — high = increase `thread_cache_size` |

---

## Common Thresholds / Quick Reference

| Metric | Engine | Alert Level |
|---|---|---|
| Cache / buffer pool hit rate | PG / MySQL | < 99% |
| Temp files to disk | PG | Any sustained usage |
| Temp tables to disk ratio | MySQL | > 5% |
| Dead tuple percentage | PG | > 10% |
| Table fragmentation (`data_free`) | MySQL | > 20% |
| XID wraparound age | PG | > 1.5 billion |
| Replication slot lag | PG | > 1 GB |
| Idle-in-transaction age | PG / MySQL | > 5 minutes |
| Long-running queries | PG / MySQL | > 5 minutes |
| Connections used | PG / MySQL | > 80% of max |
| Thread cache miss rate | MySQL | > 1% |

---

## Notes

- All scripts are **read-only** except where explicitly commented with a `KILL` or `pg_terminate_backend` stub.
- Statements modifying data or killing sessions are commented out — review and uncomment deliberately.
- Row counts in `information_schema` and `pg_class.reltuples` are **estimates** — run `ANALYZE` / `ANALYZE TABLE` for accuracy.
- Stats-based queries (`pg_stat_statements`, `performance_schema`) reflect activity **since last stats reset**, not all-time history.
