# Player Season Batting Summary Experiment

## Research question and findings

This experiment evaluates whether storing player-season batting totals improves
repeated analytical queries over the project's game-level data. It compares
on-demand aggregation with retrieval from `PlayerSeasonBattingSummary`, checks
equivalent results, and measures query latency, construction cost, and storage.

The recorded run produced identical results and median speedups of 55.57x,
35.27x, and 15.56x across three workloads. Building the summary took a median
of 2.960 seconds. Its additional InnoDB tablespace file occupied 9 MiB.
These benefits apply to repeated queries over a fixed snapshot. Source changes
require an explicit summary refresh and another correctness check.

## Data scope and summary design

The source contains 703,387 `PlayerGameBatting` rows associated with 24,293
regular-season games from 2006-2010 and 2021-2025. The summary contains 13,710
player-season rows. Each row combines all teams for one player in one season.
Its primary key is `(player_id, season_year)`, with a foreign key to `Player`.

The build joins `PlayerGameBatting` to `Game` using `game_id`, applies the year
and game-type filters, and groups by `player_id` and `season_year`. It counts
distinct game IDs as `games` and sums 11 batting statistics:

`plate_appearances`, `at_bats`, `runs`, `hits`, `doubles`, `triples`,
`home_runs`, `walks`, `strikeouts`, `hit_by_pitch`, and `sacrifice_flies`.

The result has 14 columns, including the two keys and game count. Distinct game
counting accommodates multiple team records for a player in the same game.
SQL SUM semantics preserve missing-value behavior. Batting average is computed
as total hits divided by total at-bats, using NULLIF to handle zero at-bats.

The equivalent summary is derived from the same game-level source used by the
baseline. Lahman's `PlayerSeasonBatting` remains a separate season-level source
with its own coverage and stint definitions.

## Correctness and experimental method

The benchmark compared the complete sorted 14-column result from both paths.
All 13,710 rows matched, establishing that the result sets had no missing rows,
extra rows, or differing values. Each measured workload execution was also
compared with its reference output. Each scratch summary build was checked
against the source-derived result.

The experiment ran against `mlb_project`. Its archived completion timestamp is
November 22, 2026 at 18:20:31 America/Los_Angeles, corresponding to
2026-11-23T02:20:31 UTC. The current project contains the saved artifacts from
that run. Full CSV and sample reconstruction tests have separate evidence in
`../rebuild/results/`.

| Environment setting | Recorded value |
|---|---|
| MySQL | 8.0.46 |
| Python | 3.11.16 |
| mysql-connector-python | 26.10.0 |
| Operating system | Windows, recorded platform Windows-10-10.0.26300-SP0 |
| InnoDB buffer pool | 128 MiB |
| InnoDB page size | 16 KiB |

Each workload received two warmup rounds followed by seven measured executions
per variant. Raw and summary execution order alternated across trials. The
analysis uses the median of those seven measurements. All 42 measured records
are retained in [query_runs.csv](results/query_runs.csv).

Latency includes client-side execute and fetchall time. Connection setup is
excluded. The buffer pool and operating-system cache were retained throughout
the experiment, so these measurements describe warm repeated execution. The
first-observed timings are recorded separately and do not establish cold-cache
performance.

The baseline retained its existing primary-key and foreign-key indexes. The
summary had only its primary key. The recorded index inventory is included in
[benchmark_report.json](results/benchmark_report.json).

## Workloads and query latency

| Workload | Question and parameters | Output grain |
|---|---|---|
| All player-seasons | Retrieve all player-season totals in the study scope, ordered by player and season. | One player-season |
| 2025 home-run leaders | Rank 2025 players with at least 300 at-bats by home runs descending, hits descending, and player ID ascending. Return the first 20. | One qualifying player in 2025 |
| One player's history | Retrieve study-period season totals for player ID `cabremi01`, ordered by season. The benchmark selected the player with the most total at-bats, breaking ties by player ID. | One season for the selected player |

| Workload | Rows returned | Raw median ms | Summary median ms | Speedup | Median difference ms |
|---|---:|---:|---:|---:|---:|
| All player-seasons | 13,710 | 2,131.2458 | 38.3502 | 55.57x | 2,092.8956 |
| 2025 home-run leaders | 20 | 165.5153 | 4.6929 | 35.27x | 160.8224 |
| One player's history | 8 | 10.9776 | 0.7056 | 15.56x | 10.2720 |

Speedup equals raw median latency divided by summary median latency. The median
difference expresses the absolute latency saved. The player-history workload
improved by 15.56x while saving approximately 10 ms per execution. The full
workload saved approximately 2.09 seconds per execution.

| Workload | Raw range ms | Summary range ms |
|---|---:|---:|
| All player-seasons | 1,902.7721-2,489.1552 | 29.7531-50.0046 |
| 2025 home-run leaders | 142.5504-209.1276 | 4.1916-6.5794 |
| One player's history | 9.3193-16.9748 | 0.2016-0.8536 |

Exact SQL and parameters are retained in [workloads.json](results/workloads.json).
The readable query pairs are in
[03_comparison_queries.sql](sql/03_comparison_queries.sql).

## Execution plan interpretation

The observed operators below come from
[explain_analyze.json](results/explain_analyze.json). EXPLAIN ANALYZE was run
separately from the seven client-timed repetitions. Its operator timings have
a different measurement boundary, and parent times include child work.

### All player-seasons

The raw plan scans 24,293 Game rows and applies the scope filter. A nested-loop
join performs primary-key lookups into PlayerGameBatting for each game. The
lookup node executes 24,293 times and reports approximately 29 batting rows
per lookup. The join produces 703,387 rows. MySQL then sorts by player ID and
season and performs grouped aggregation, producing 13,710 rows.

The main observed operations are:

```text
Game scan and scope filter
  -> Nested-loop join with indexed batting lookups
  -> Sort 703,387 rows by player and season
  -> Grouped aggregation into 13,710 rows
```

The summary plan performs one primary-key index scan over 13,710 rows. The
primary-key order `(player_id, season_year)` satisfies the requested output
order. The plan contains a single scan operator. Precomputation moves the
join, sorting, and aggregation work into the summary build, reducing the work
required on each subsequent retrieval.

### 2025 home-run leaders

The raw plan scans Game and retains 2,430 games for 2025. Indexed batting
lookups produce 71,550 rows. Aggregation using a temporary table yields 1,470
player-season groups. The minimum-at-bat condition retains 256 players, which
are ranked to return the first 20 rows.

The summary plan scans 13,710 summary rows, applies the year and at-bat filters,
retains the same 256 candidates, and performs a top-20 sort. The primary key
starts with player ID, so this plan scans the summary for the season filter.
The observed benefit comes from retrieving existing totals from a smaller
relation and avoiding query-time joining and aggregation. Ranking still
requires the sort shown in the summary plan.

### One player's history

The raw plan uses `fk_batting_player` to retrieve 1,124 batting rows for
`cabremi01`. It looks up each corresponding Game row through Game's primary
key, checks scope, sorts by season, and aggregates into eight season rows.

The summary plan uses the leading `player_id` portion of its primary key to
retrieve those eight rows directly. The baseline's selective indexed access
already limits the work, explaining its relatively small absolute latency.
The summary further reduces the rows processed and supplies season totals
in primary-key order.

These three plans show that the experiment evaluates precomputation alongside
the recorded access paths. It does not isolate the effect of summary row
count from the effect of the summary's primary-key organization.

## Summary construction cost

Three fresh ordinary scratch tables used the summary's columns, primary key,
and player foreign key. Timing included CREATE TABLE, INSERT SELECT, and COMMIT.
Equality validation, ANALYZE TABLE, space inspection, and scratch-table removal
occurred outside the construction timing.

| Trial | Create ms | Populate and commit ms | Total ms |
|---|---:|---:|---:|
| 1 | 39.1390 | 3,168.8792 | 3,208.0182 |
| 2 | 23.9992 | 2,935.7341 | 2,959.7333 |
| 3 | 22.0920 | 2,825.3789 | 2,847.4709 |

The median total was 2,959.7333 ms, or approximately 2.960 seconds. The saved
report confirms that scratch tables were removed and that the existing summary
contents were unchanged after the experiment.

For a fixed snapshot, a simple amortization estimate divides the median build
cost by the median latency saved per query and rounds up. This gives two full
player-season queries, 19 leaderboard queries, or 289 player-history queries
to exceed one build cost. These are separate single-workload estimates based
on this run. Refresh frequency, concurrent workloads, and storage costs affect
the practical decision.

## Storage cost

| Table | Exact rows | Data plus secondary indexes MiB | Tablespace file MiB |
|---|---:|---:|---:|
| PlayerGameBatting | 703,387 | 173.078 | 184 |
| Game | 24,293 | 4.031 | 12 |
| PlayerSeasonBattingSummary | 13,710 | 1.516 | 9 |

One MiB equals 1,048,576 bytes. DATA_LENGTH plus INDEX_LENGTH describes InnoDB
allocation estimates for the clustered structure and secondary indexes. InnoDB
includes primary-key storage in DATA_LENGTH. The summary's zero secondary-index
bytes is consistent with its primary-key-only design.

The summary's FILE_SIZE was 9,437,184 bytes, or 9 MiB. This includes allocation
overhead and available space within its tablespace. DATA_FREE was 4 MiB and
must not be added again to FILE_SIZE. Exact row counts came from COUNT(*).
The separate TABLE_ROWS estimates can differ from those exact counts.

The source tables are retained, so the 9 MiB summary file is additional storage.
It supports the recorded aggregate queries while the detailed tables continue
to support game-level analysis.

## Refresh policy and limitations

The current implementation stores a snapshot. Inserts, corrections, and deletes
in the source require a deliberate summary refresh and equality validation.
The measured construction cost provides a baseline for rebuilding from the
fixed source. Incremental refresh and concurrent refresh consistency require
additional implementation and measurement.

The experiment uses three workloads on one Windows/MySQL environment and one
dataset snapshot. Seven warm repetitions describe the observed runs, with
the recorded ranges showing variation. Cold starts, concurrent users, other
hardware, changed indexes, and larger datasets can produce different results.
Sub-millisecond summary timings are particularly sensitive to client and
scheduling overhead.

The chosen grain supports totals by player and season. Analyses requiring
opponent, ballpark, team stint, individual game, or event context continue to
use appropriately detailed sources. The observed plans do not establish
whether a sort spilled to disk. Additional instrumentation would be required
to analyze sort I/O.

## Conclusion and reproduction

For the recorded repeated aggregate queries, the stored player-season summary
preserved all checked results and reduced median latency substantially. The
observed plans explain the benefit through fewer processed rows and reduced
query-time joining and aggregation, with primary-key ordering helping the full
retrieval and player-history workloads. The tradeoff is a measured 2.960-second
median build cost, 9 MiB of extra tablespace, and explicit refresh maintenance.

To reproduce the experiment, load the same core dataset, then run
[summary_table.ipynb](summary_table.ipynb) in order. Verify the printed target
and input scope before execution. The current summary SQL and benchmark target
`mlb_project`. Connection overrides use `MLB_DB_HOST`, `MLB_DB_PORT`, and
`MLB_DB_USER`; the password is requested at runtime. Core rebuild configuration
uses the separate `MLB_MYSQL_*` settings. Storage inspection needs PROCESS
privileges. Run with a stable source and record competing workload conditions.

The experiment writes the artifacts below and replaces prior files at the
same result paths on rerun:

- [benchmark_report.json](results/benchmark_report.json) for environment,
  equivalence, index inventory, timings, construction, storage, and cleanup.
- [query_runs.csv](results/query_runs.csv) for all measured executions.
- [query_summary.csv](results/query_summary.csv) for latency summaries.
- [build_runs.csv](results/build_runs.csv) for construction measurements.
- [storage.csv](results/storage.csv) for row counts and allocation figures.
- [workloads.json](results/workloads.json) for exact executed SQL and parameters.
- [explain_analyze.json](results/explain_analyze.json) for observed plan trees.

The associated creation and equivalence checks are in
[01_create_summary.sql](sql/01_create_summary.sql) and
[02_validate_summary.sql](sql/02_validate_summary.sql).
