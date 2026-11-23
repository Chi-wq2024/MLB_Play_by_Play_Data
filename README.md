# MLB Historical and Game Analytics Database

## Project Overview

This project integrates Lahman season statistics and Retrosheet
regular-season game and play data in MySQL.

## Data Scope

The current dataset covers 2006–2010 and 2021–2025.
The Player reference table retains all players from the selected
Lahman source file.

## Integration Validation

Local integration validation was completed on November 14, 2026.

- All 11 core tables were loaded.
- Database row counts matched the processed CSV files.
- Foreign-key checks returned zero unmatched records.
- Each game had one home team and one visiting team.
- Game-team batting, pitching, and play coverage checks passed.
- Aggregated player runs and hits matched GameTeam totals.
- Three smoke-test queries executed successfully.

Validation SQL: `sql/12_integration_validation.sql`

Example queries: `sql/13_sample_queries.sql`

## Known Limitations

Ballpark names are reference labels and may differ from the names
used in the year of a game.

## Current Status

The existing MySQL database, analytical interface and Game Viewer have been
reported as locally tested. The recorded fixed-sample comparison passed for
100 games, with 0 failures.

The processed-CSV rebuild completed successfully on November 22, 2026,
using `rebuild/rebuild_from_csv.ipynb` and the SQL in this project revision.
All 11 core tables were loaded into `mlb_project_rebuild` and passed the
recorded validation checks. Evidence is available in
[the full rebuild report](rebuild/results/full_rebuild_report.json).

The portable raw-source ETL revision has passed synthetic-data integration
checks and still requires a full raw-data rerun on the team's machine.
Raw inputs must be supplied at the configured locations, including the original
`Parks.csv` used by the ballpark author, before a complete raw-data rebuild.


## MongoDB component and application interface
### Scope
MySQL is the primary analytical database. The Streamlit app provides nine analytical topics with ten SQL variants, because the player-period topic includes separate pitching and batting queries. Game-level queries cover the loaded project seasons, 2006–2010 and 2021–2025. Season-level queries use the corresponding loaded season tables.

MongoDB stores a fixed sample of 100 game documents for complete-game retrieval within our implemented document scope. It is a focused comparison component; the application does not replicate the full MySQL analytical workload in MongoDB.

The exact sample game IDs are recorded in `data/mongodb/game_sample_manifest.csv`.

**Sample selection rule:** We selected a fixed sample using a deterministic rule stratified by season and game category. Eligible games came from 2006–2010 and 2021–2025, contained at least one stored play record, and had actual innings greater than or equal to scheduled innings. Games were classified as regulation-length games when actual innings equaled scheduled innings, and extra-inning games when actual innings exceeded scheduled innings. Within each season–category group, games were ordered by `game_date` and then `game_id`, and the first five games were selected. This produced 100 games: 10 seasons × 2 categories × 5 games. The selected IDs were saved in `data/mongodb/game_sample_manifest.csv` and reused on subsequent runs. 
No random sampling or random seed was used.

### Game document representation
Each MongoDB document contains:

| Field | Meaning |
| --- | --- |
| `_id` | Canonical game ID |
| `game` | Game metadata and reference labels |
| `teams` | One home-team record and one visiting-team record |
| `plays` | Stored play records ordered by `event_no` |

The viewer displays game metadata, home and away team records, and all stored play records in `event_no` order.

MongoDB retrieves a stored game document with:

```python
collection.find_one({"_id": game_id})
```

### MySQL–MongoDB comparison

MySQL stores game information in related tables. Our viewer retrieves the information through three queries and assembles the results in Python. MongoDB stores the corresponding information in a nested document, retrieved using `find_one({"_id": game_id})`.

MongoDB provides a convenient representation for retrieving one game's stored information together. Copied values require synchronization when the source changes. MySQL supports our relational constraints and cross-game analytical queries.

### Batch consistency validation
All 100 games in the fixed manifest passed the recorded MySQL–MongoDB consistency check; 0 games failed.

The check covers game ID, game metadata, the two team records, play counts, all stored play fields and play-list order. The loader validation also checks that play event numbers are unique and ascending.

Each validation run saves:
- sample_manifest.csv: the exact list checked in that run.
- validation_details.csv: per-game comparison results and errors.
- validation_summary.csv: UTC timestamp, sample size, passed count and failed count.
These files are stored under results/mongodb_validation/<run_timestamp>/.


### Application files

| Path | Purpose |
| --- | --- |
| `app_mlb.py` | Existing main Streamlit application; keep the locally verified version |
| `app_game_viewer.py` | Existing MySQL/MongoDB Game Viewer; keep the locally verified version |
| `mongodb_game_demo.ipynb` | Portable sample creation and consistency validation |
| `project_config.py` | Shared notebook paths and connection settings |
| `project_paths.json` | Raw-input paths relative to the project root |
| `etl_support.py` | Streaming filters for Play and game batting inputs |
| `data/mongodb/game_sample_manifest.csv` | Fixed sample manifest |
| `sql/Q1-*.sql`, `sql/Q2-*.sql`, `sql/Q3-*.sql` | Original analytical queries |
| `results/mongodb_validation/` | Consistency evidence from actual local runs |

The analytical SQL in the app is embedded, so changes to the reference SQL files must be synchronized with the app. Q7 retains the previously verified integrated query, which includes additional counts and three-decimal derived metrics; the original Q2-3.sql has fewer output columns and two-decimal derived metrics.

### Environment and prerequisites
Required Python packages: streamlit, pandas, mysql-connector-python, and pymongo. Running the notebook also requires a Jupyter-compatible Python kernel, such as ipykernel.

The existing application expects:

| Service | Local settings |
| --- | --- |
| MySQL | `127.0.0.1:3306`, database `mlb_project` |
| MongoDB | `mongodb://127.0.0.1:27017/`, database `mlb_project`, collection `games` |

The supplied code uses a local MongoDB connection without authentication. The MySQL username and password are entered in the application at runtime. Connection settings are defined in the Python files and must match the environment where the demo runs.



## Portable ETL integration

### Install and check the environment

Keep the working demo environment. On another machine, create a virtual
environment and install the dependencies listed in `requirements.txt`.
This list is not version-pinned; capture the actual validated versions after
the full local run and retain the team's tested dependency versions.

```bash
python3 -m venv .venv-mlb
.venv-mlb/bin/python -m pip install -r requirements.txt
```

In VS Code, select the corresponding `.venv-mlb` Python kernel for each notebook.
On Windows the interpreter is under `.venv-mlb/Scripts/python.exe`.

From the project root, record actual local versions:

```bash
.venv-mlb/bin/python capture_versions.py
```

After both servers are running and the configured MySQL database exists:

```bash
.venv-mlb/bin/python capture_versions.py --servers
```

This writes `environment_versions.json` with real version values. The server
option connects to the configured services and prompts for the MySQL password;
passwords and the MongoDB URI are not included in the report.

### Shared file settings

Keep the existing project structure. The default inputs match the supplied
file inventory:

| Input | Default path |
| --- | --- |
| Lahman People | `Raw data/plays/People.csv` |
| Retrosheet player reference | `Raw data/plays/allplayers-Retrosheet.csv` |
| Lahman batting/pitching | `Raw data/Batting-lahman.csv`, `Raw data/Pitching-lahman.csv` |
| Lahman teams | `Raw data/Teams.csv` |
| Retrosheet game information | `Raw data/gameinfo/gameinfo.csv` |
| Retrosheet team statistics | `Raw data/teamstats/teamstats.csv` |
| Retrosheet player-game statistics | `Raw data/batting-Retrosheet.csv`, `Raw data/pitching-Retrosheet.csv` |
| Play inputs | `Raw data/plays/<year>plays.csv` for all ten study seasons |
| Lahman park reference | `Raw data/Parks.csv` — obtain from the original author |

Edit `project_paths.json` if an actual input has another location. Paths may
be project-relative or absolute; project-relative paths are portable. A unique
case/dash variant of the same basename is accepted. Ambiguous copies are not
chosen automatically. No processed table is substituted for a missing raw file.

Use either the list of ten yearly Play files or one consolidated `plays.csv`.
For a consolidated source, set the `plays` value to its single path string.
Do not combine consolidated and yearly copies. The helper reads files in
chunks and filters the same regular-season/year scope as the original notebooks.

All final table CSVs are written under `data/processed/`. Filtering stages for
Play and game batting are separate under `data/intermediate/`. Final names are
`Play_2006_2010.csv`, `PlayerGameBatting_2006_2010.csv`,
`PlayerGamePitching_2006_2010.csv` and their `2021_2025` counterparts, matching
the corresponding loaders and the existing file inventory.

### First check: presence and headers only

Run this before rerunning any ETL:

```bash
.venv-mlb/bin/python preflight_check.py --mode raw
```

It checks file presence and selected required headers without reading all
records or modifying either database. It exits with a failure status when a
source is missing or a required header differs. With the supplied inventory,
`Parks.csv` is a known missing raw source. This is a data handoff item, not a
reason to create fake park labels or infer the original file from Ballpark.csv.

Check the existing processed set separately:

```bash
.venv-mlb/bin/python preflight_check.py --mode processed
```

Passing the processed check verifies locations/selected headers only. It does
not demonstrate that the revised ETL has been rerun or that every row is correct.

### Transformation / notebook execution order

Open each notebook from the project root, restart its kernel and run from the
first cell. Each notebook uses the shared configuration and its own local
variables. Kernel restart is required after changing imported settings.

| Step | Notebook | Inputs / prerequisites | Output |
| --- | --- | --- | --- |
| 1 | `01_player_mapping.ipynb` | People and Retrosheet player reference | `Player.csv` |
| 2 | `02_team_mapping.ipynb` | Teams and teamstats | `TeamCodeMapping.csv` |
| 3 | `08_team_etl.ipynb` | Teams and gameinfo | `Team.csv` |
| 4 | `03_player_season.ipynb` | Lahman batting/pitching, steps 1–3 outputs | PlayerSeasonBatting/Pitching CSVs |
| 5 | `05_ballpark_etl.ipynb` | gameinfo and original Parks.csv | `Ballpark.csv` |
| 6 | `06_game_etl.ipynb` | gameinfo, teamstats and original Parks.csv | `Game.csv` with actual innings |
| 7 | `07_gameteam_etl.ipynb` | gameinfo, Teams, teamstats | `GameTeam.csv` |
| 8 | `09_teamseason_etl.ipynb` | Teams and gameinfo; Team must precede DB loading | `TeamSeason.csv` |
| 9 | `04_play_etl.ipynb` | yearly Play inputs, People and `Game.csv` | Two final Play CSVs |
| 10 | `10_game_batting.ipynb` | Retrosheet batting, People, Game and GameTeam CSVs | Two PlayerGameBatting CSVs |
| 11 | `11_game_pitching_etl.ipynb` | Retrosheet pitching, Player, Game and GameTeam CSVs | Two PlayerGamePitching CSVs |

This is a valid serial order, not numeric filename order. In particular,
notebook 03 reads `Team.csv` generated by notebook 08.

The transformation cells overwrite their generated CSV outputs. Preserve the
current processed files before a full-data comparison. Every MySQL load cell
is disabled by the first-cell setting `LOAD_TO_MYSQL = False`.
With this default, ETL does not connect to MySQL. The MongoDB notebook is a
separate workflow described below.

### MySQL schema and intentional loading

The working demo database already exists. Do not rebuild it just to test paths.
For a clean rebuild, use a separate empty database, for example in Workbench:

```sql
CREATE DATABASE IF NOT EXISTS mlb_project_rebuild
  CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE mlb_project_rebuild;
```

Run `sql/00_schema_portable.sql` in the same selected database. It contains the
11 original core table definitions in dependency order, has no `USE`, `DROP`,
`TRUNCATE` or `DELETE` statements, and uses `IF NOT EXISTS`. This does not
migrate an incompatible existing schema; use an empty test database.
The supplied schema targets MySQL 8 with its original check constraints and
`utf8mb4_0900_ai_ci` collation.

Configure the notebook target in `project_config.py`: either change the default
`MYSQL_DATABASE` value to `mlb_project_rebuild`, or set the environment variable
`MLB_MYSQL_DATABASE` before starting the notebook kernels. The defaults for
host, port and user can similarly be set with `MLB_MYSQL_HOST`,
`MLB_MYSQL_PORT` and `MLB_MYSQL_USER`. Passwords are prompted at runtime, or
read from `MLB_MYSQL_PASSWORD` when explicitly configured in the local environment.

Restart kernels, run the settings cell, and verify the printed database name.
For intentional loading into empty tables, set `LOAD_TO_MYSQL = True` in that
notebook's first code cell. The original empty-table checks, FK checks,
transactions and rollback handling are retained. Use the same serial order
above; notebook 02 only exports the crosswalk. After CSV generation, it is
also possible to run a notebook's settings cell followed by its final loader,
except notebook 03, whose loader uses the earlier in-memory transformations.

Run `sql/14_validation_current_database.sql` after loading all tables. It
preserves the integration checks and omits hard-coded `USE mlb_project`, so
it checks the database you selected in Workbench. Review table/year counts,
orphan counts, team roles, record coverage and player-to-team totals. Save
the actual results. The other numbered SQL files remain individual schema /
Workbench references and may explicitly select `mlb_project`.

### MongoDB sample and validation

After the chosen MySQL database is fully loaded, run
`mongodb_game_demo.ipynb`. It uses `MONGODB_DIR` for the manifest and shared
MySQL/MongoDB settings. The manifest is reused when present; deleting it is
not necessary for a normal validation run.

The first cell defaults to `WRITE_TO_MONGODB = False`, so sample upserts are
skipped and the final comparison reads the existing collection. To create
the sample deliberately, review the printed MySQL database and the MongoDB
target (`MONGO_DATABASE` / optional `MLB_MONGO_DATABASE` environment override),
set `WRITE_TO_MONGODB = True`, then run in order. Use a separate MongoDB
database when validating a separate MySQL rebuild to preserve the demo sample.

The final batch comparison uses the configured MySQL connection directly,
rather than importing the app's fixed connection settings. It checks document
structure, ordered/unique event numbers and equivalent content in a read-only
MySQL snapshot per game. It writes new timestamped validation evidence under
`results/mongodb_validation/`, without overwriting the sample directory variable.

The existing Streamlit files are not changed by this patch. They continue to
use the already tested demo database settings. After any connection/scope
changes, run the relevant UI acceptance checks again before presenting.

### Start the existing application

```bash
.venv-mlb/bin/python -m streamlit run app_mlb.py --server.port 8502
```

Open `http://localhost:8502`. Keep the existing `app_mlb.py` and
`app_game_viewer.py` in the project root. This update package focuses on
notebooks, schema creation, shared configuration and documentation.

### Revision validation status

- All 12 revised notebooks parse as Python, with saved outputs cleared.
- The 11 ETL notebooks were run in the documented order on synthetic inputs
  covering the ten seasons and both inning categories; final CSV names and
  selected headers were checked. Default runs did not connect to MySQL.
- A simulated MySQL/MongoDB run selected/reused a 100-game manifest and
  passed the batch consistency workflow.
- Source-path variations, duplicate Play inputs, missing Parks.csv reporting
  and failed-filter preservation of previous intermediate files were tested.
- The synthetic tests above cover the revised raw-source transformations.
  A full raw-data rerun and live validation of that transformation workflow
  remain pending. Original raw inputs, including Parks.csv, are required.
- The separate processed-CSV workflow has now passed a live full-data MySQL
  rebuild, as recorded in the rebuild evidence below.

## Data-scope note for Q8

Q8 combines game-level batting totals/game counts with season-level stolen-base
totals. Confirm equal season/team/game-type/completeness coverage before
interpreting stolen bases per game. UI agreement with the reference SQL does
not independently establish that scope equivalence.


## Rebuild from the supplied processed CSVs

Open `rebuild/rebuild_from_csv.ipynb` in VS Code and choose a Python kernel
with the packages in `requirements.txt`. Run the notebook cells in order.
This workflow reads the supplied CSVs and loads MySQL. The raw-source ETL
workflow remains documented above.

1. Review the project root, CSV directory, connection host/port/user, and
   `TARGET_DATABASE`. The default destination is `mlb_project_rebuild`.
2. Run the CSV preflight to validate columns, count rows, and fingerprint files.
3. Run the function-definition cell.
4. To perform the rebuild, set `ENABLE_REBUILD=True` in the settings cell,
   rerun that cell, and execute the final cell. Enter the MySQL password when
   prompted, unless `MLB_MYSQL_PASSWORD` is already set locally.

The notebook uses the latest local `project_config.py`,
`sql/00_schema_portable.sql`, and `sql/14_validation_current_database.sql`.
It resolves paths from the selected project folder. An `MLB_PROJECT_ROOT`
override pointing to another project is rejected. The target database is
explicitly selected by `TARGET_DATABASE`, separately from the shared
`MYSQL_DATABASE` default. Host, port, and user follow the shared settings.

The target must be absent or contain no tables/views and use utf8mb4 with
utf8mb4_0900_ai_ci. The account needs database/table creation and data-loading
permissions. The notebook creates the 11 core tables and loads them with
foreign-key enforcement and one data transaction. CSV/database counts,
15 orphan checks, home/visitor roles, batting/pitching/play coverage,
player-to-team run/hit totals, and the game scope must pass before commit.
The current schema uses `(game_id, player_id)` as the PlayerGamePitching PK.

Successful execution writes `rebuild/results/full_rebuild_report.json`.
The report includes source and SQL hashes, exact counts, live key metadata,
validation outcomes, environment versions, timestamps, and commit status.
The report is generated from that run. Failure reports record the exception
type and status. Data inserts are rolled back on failure, while DDL-created
tables may remain. A subsequent rebuild requires an empty target. Previous
reports at the same output path are overwritten.

Expected counts for the currently supplied data are Player 24,270, Team 32,
Ballpark 51, Game 24,293, GameTeam 48,586, TeamSeason 300,
PlayerSeasonBatting 15,243, PlayerSeasonPitching 8,491,
PlayerGameBatting 703,387, PlayerGamePitching 199,458, and Play 1,931,685.
The notebook calculates expected counts directly from the actual input files.

The derived summary is created separately after the core rebuild. The current
summary SQL and benchmark use `mlb_project`; align their destination before
using them against a differently named rebuild database.

### Recorded full CSV rebuild

The notebook completed a live full-data rebuild on November 22, 2026
(America/Los_Angeles). The saved report records `status: passed` and
`data_committed: true` for `mlb_project_rebuild`.

- All 11 core tables passed CSV/database count comparisons, totaling
  2,955,796 rows from 14 processed CSV files.
- All 15 orphan counts were zero. Home/visitor roles, batting/pitching coverage,
  play coverage, player-to-team runs/hits, and the study game scope passed.
- The actual run used Python 3.11.16, pandas 3.0.5,
  mysql-connector-python 26.10.0, MySQL 8.0.46, and InnoDB.
- Total recorded runtime was 454.41 seconds, including loading and validation.

See [full_rebuild_report.json](rebuild/results/full_rebuild_report.json)
for per-table counts, input/SQL hashes, live keys, and timestamps. The recorded
schema and validation SQL hashes match the current files at documentation review.

This evidence covers loading the supplied processed CSVs into MySQL. A full
raw-source transformation rerun remains pending. The current-schema small-sample
rebuild has also passed, as recorded below. The derived summary uses its own notebook and
experiment evidence.


## Current-schema sample rebuild

Open `rebuild/sample_rebuild_test.ipynb` and run the cells in order. It uses
this project's configuration, portable schema, processed CSVs, and integration
validation SQL. Review `TARGET_DATABASE`, then enable the final execution
through `ENABLE_REBUILD=True` in the settings cell. The default target is
`mlb_project_test`, which must be empty before a fresh run.

The sample consists of the first ten 2025 regular games ordered by game_date
and game_id. It includes all related game-team, player-game, and Play records,
all referenced players and ballparks, the selected players' 2025 season records,
and the teams referenced by those records with their 2025 TeamSeason records.
This rule preserves the full selected-player season stints across teams.

The live test completed successfully using the current eleven-table schema.
The current recorded run recreated `mlb_project_test` using the latest schema.
The older test database was dropped with user approval before this run.
The separately validated `mlb_project_test_v1` remains available from the
preceding run.

| Table | Sample rows |
|---|---:|
| Player | 260 |
| Team | 24 |
| Ballpark | 9 |
| Game | 10 |
| GameTeam | 20 |
| TeamSeason | 24 |
| PlayerSeasonBatting | 293 |
| PlayerSeasonPitching | 119 |
| PlayerGameBatting | 302 |
| PlayerGamePitching | 96 |
| Play | 791 |
| Total | 1,948 |

Every column in every sample table matched the source-derived sample.
All 15 orphan checks returned zero. Game roles, batting/pitching/play coverage,
player-to-team runs/hits, and the sample scope passed. The current
PlayerGamePitching primary key is `(game_id, player_id)`.

See [sample_rebuild_report.json](rebuild/results/sample_rebuild_report.json)
for the actual selected game IDs, source and SQL hashes, environment versions,
live keys, per-table content checks, validation results, and commit status.
The previous 1,909-row sample used different season-record selection. Its
counts should be kept separate from this current 1,948-row sample.

The notebook rejects an existing populated target. A completed test does not
need to be rerun. To perform another fresh test, review a new empty target
before enabling execution. The report at the configured output path is
replaced on each execution.


## Schema and summary experiment documentation

- [Schema and data grain](docs/schema.md) describes the 11 core tables and
  derived summary, primary keys, foreign keys, and design decisions.
- [Key-level ERD](docs/erd.mmd) represents the declared foreign-key relationships.
- [Summary experiment report](summary_table/EXPERIMENT_REPORT.md) explains
  equivalence, measured latency, execution plans, build cost, storage, and refresh.
- [Summary notebook](summary_table/summary_table.ipynb) creates and validates the
  summary and runs the benchmark. It targets `mlb_project` and uses `MLB_DB_*`
  connection overrides. Review its target separately from the rebuild settings.

The saved benchmark describes the recorded run in `mlb_project`. Full-data
reconstruction evidence targets `mlb_project_rebuild`, and the current sample
evidence targets `mlb_project_test`. Each result file identifies its own run.

Saved reports retain original byte-level file fingerprints. Git checkout
settings can change LF/CRLF line endings and therefore byte hashes while
preserving SQL or CSV text content. Regenerate evidence on the receiving
machine when exact local file fingerprints are needed.
