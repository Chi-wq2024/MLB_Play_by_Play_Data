-- Verified query: Q05_team_season
-- Retrosheet sample excludes the three study-period tiebreakers.
-- Lahman season totals retain tiebreakers; see acceptance notes.

USE mlb_project;

SET @team_id = 'NYA';
SET @start_year = 2021;
SET @end_year = 2025;

SELECT
    ts.team_id,
    ts.team_name,
    ts.season_year,
    ts.games,
    ts.wins,
    ts.losses,
    ROUND(
        1.0 * ts.wins
        / NULLIF(ts.wins + ts.losses, 0), 3
    ) AS winning_percentage,
    ts.runs_scored,
    ts.runs_allowed,
    CAST(ts.runs_scored AS SIGNED)
        - CAST(ts.runs_allowed AS SIGNED) AS run_differential,
    ROUND(
        1.0 * ts.runs_scored / NULLIF(ts.games, 0), 3
    ) AS runs_scored_per_game,
    ROUND(
        1.0 * ts.runs_allowed / NULLIF(ts.games, 0), 3
    ) AS runs_allowed_per_game
FROM TeamSeason AS ts
WHERE ts.team_id = @team_id
  AND ts.season_year BETWEEN @start_year AND @end_year
ORDER BY ts.season_year;
