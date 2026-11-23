# Database schema and data grain

## Scope and schema version

The current `mlb_project` schema contains 11 core tables and the derived
`PlayerSeasonBattingSummary` table. It has 12 primary keys and 16 foreign-key
constraints. Composite foreign keys count as one constraint.

This document describes the project SQL and the live keys inspected on
November 22, 2026. In this version, `PlayerGamePitching` has 11 columns and
the primary key `(game_id, player_id)`.

The game-level study scope is regular-season games from 2006-2010 and
2021-2025. The `Player` reference table retains all players in the selected
source release. Lahman season totals and Retrosheet game totals have separate
source scopes. Qualification tiebreaker games included in season totals can
require reconciliation when comparing those sources.

SQL files are located in `../sql/`. Summary creation and validation SQL files
are located in `../summary_table/sql/`. The key-level ERD is `erd.mmd`.

## Table grain and primary keys

Grain describes what one row represents. Every field listed in a composite
primary key participates in identifying that row.

| Table | One row represents | Primary key | Observed rows |
|---|---|---|---:|
| `Player` | One player identified by the canonical player ID, with an optional Retrosheet ID mapping. | `player_id` | 24,270 |
| `Team` | One team code. Several codes may belong to the same franchise. | `team_id` | 32 |
| `Ballpark` | One ballpark code and its reference attributes. | `ballpark_id` | 51 |
| `Game` | One game. | `game_id` | 24,293 |
| `GameTeam` | One team's participation and totals in one game. | `game_id, team_id` | 48,586 |
| `TeamSeason` | One team code in one season. | `team_id, season_year` | 300 |
| `PlayerSeasonBatting` | One player's batting statistics for one season and stint, with the associated team recorded. | `player_id, season_year, stint` | 15,243 |
| `PlayerSeasonPitching` | One player's pitching statistics for one season and stint, with the associated team recorded. | `player_id, season_year, stint` | 8,491 |
| `PlayerGameBatting` | One player's batting statistics for one team in one game. | `game_id, player_id, team_id` | 703,387 |
| `PlayerGamePitching` | One pitcher's statistics in one game, with the associated team recorded. | `game_id, player_id` | 199,458 |
| `Play` | One ordered source event in one game. An event may be a non-plate-appearance record. | `game_id, event_no` | 1,931,685 |
| `PlayerSeasonBattingSummary` | One player's game-derived batting totals for one season, combining all teams in the study scope. | `player_id, season_year` | 13,710 |

Observed counts come from the completed rebuild and summary validation. They
are a snapshot for this dataset version.

## Foreign-key relationships

For composite references, columns are paired in the displayed order.

| Child table | Foreign-key columns | Parent table | Referenced columns |
|---|---|---|---|
| `Game` | `ballpark_id` | `Ballpark` | `ballpark_id` |
| `GameTeam` | `game_id` | `Game` | `game_id` |
| `GameTeam` | `team_id` | `Team` | `team_id` |
| `TeamSeason` | `team_id` | `Team` | `team_id` |
| `PlayerSeasonBatting` | `player_id` | `Player` | `player_id` |
| `PlayerSeasonBatting` | `team_id` | `Team` | `team_id` |
| `PlayerSeasonPitching` | `player_id` | `Player` | `player_id` |
| `PlayerSeasonPitching` | `team_id` | `Team` | `team_id` |
| `PlayerGameBatting` | `player_id` | `Player` | `player_id` |
| `PlayerGameBatting` | `game_id, team_id` | `GameTeam` | `game_id, team_id` |
| `PlayerGamePitching` | `player_id` | `Player` | `player_id` |
| `PlayerGamePitching` | `game_id, team_id` | `GameTeam` | `game_id, team_id` |
| `Play` | `game_id` | `Game` | `game_id` |
| `Play` | `batter_id` | `Player` | `player_id` |
| `Play` | `pitcher_id` | `Player` | `player_id` |
| `PlayerSeasonBattingSummary` | `player_id` | `Player` | `player_id` |

Every child reference above is mandatory because the participating foreign-key
columns are non-nullable. A parent may have zero or many child rows.

## Important design decisions

- `Player.player_id` is the canonical player identifier used by dependent tables.
  `retro_player_id` is an optional unique mapping to Retrosheet. Multiple missing
  mappings are allowed by the nullable unique constraint.
- `Team.team_id` identifies a team code. `franchise_id` groups related codes
  and has no declared foreign key in this schema. Historical season names are
  recorded in `TeamSeason.team_name`.
- `GameTeam` connects games and teams. Its unique key `(game_id, home_away)`
  allows at most one row per home/visitor role. A separate validation query
  checks that each game has exactly one `H` row and one `V` row.
- The composite GameTeam references ensure that game-level batting and pitching
  rows refer to a team participating in that game. They do not independently
  validate that a named player actually appeared in the source game.
- `PlayerGamePitching.team_id` is a foreign-key column outside its primary key.
  The primary key permits at most one row per pitcher and game.
- Season-level `stint` distinguishes multiple source records for a player within
  a season. The associated `team_id` is stored as an attribute and foreign key.
- `Game.actual_innings` is the highest inning reached. `scheduled_innings`
  records the planned game length. Compare the two when classifying shortened
  and extra-inning games.
- Pitching workload uses integer outs in `innings_outs` or `outs_recorded`.
  Three outs equal one inning.
- `Play.event_no` defines event order within a game. Use `is_plate_appearance`
  when counting plate appearances. Preserve valid non-play source records,
  including the seven imported NP records with `outs_before = 3`.
- Ballpark names are reference labels and can differ from the name used during
  a historical game.

## Summary derivation and refresh

The derivation follows these steps:

1. Join `PlayerGameBatting` to `Game` on `game_id`.
2. Filter to the two study periods and regular-season games.
3. Group by `player_id` and `season_year`, combining all teams and stints.
4. Count distinct `game_id` values as `games`.
5. Sum `plate_appearances`, `at_bats`, `runs`, `hits`, `doubles`, `triples`,
   `home_runs`, `walks`, `strikeouts`, `hit_by_pitch`, and `sacrifice_flies`.

The summary has 14 columns. Its only declared foreign key references `Player`.
The derivation from Game and PlayerGameBatting is data lineage. Those sources
do not have direct foreign-key edges to the summary in the ERD.

The summary is a stored snapshot. Source inserts, updates, and deletes require
an explicit refresh followed by equivalence validation. SQL SUM preserves NULL
semantics. The separate Lahman `PlayerSeasonBatting` table retains its original
season-level source statistics.

Correctness checks compare missing rows, extra rows, and all aggregated values
using NULL-safe equality. The current run returned zero differences in all
three checks and covered 13,710 player-season rows across 10 seasons.

## Verification references

- `../sql/12_integration_validation.sql` checks core counts, relationships,
  game roles, coverage, and game-team batting totals.
- `../summary_table/sql/02_validate_summary.sql` checks summary equivalence
  and reports summary row and season counts.
- `../summary_table/results/benchmark_report.json` records the measured
  experiment and environment.
- `../summary_table/results/explain_analyze.json` records execution plans.

The ERD lists primary keys and foreign keys. Remaining attributes and full
data types are defined in the corresponding CREATE TABLE statements.
