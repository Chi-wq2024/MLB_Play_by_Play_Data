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

MySQL loading and integration validation are complete.
The full core query workload, MongoDB component, and application
interface remain to be completed or verified.