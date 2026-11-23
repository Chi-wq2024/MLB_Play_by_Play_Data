-- Verified query: Q07_bullpen_by_game_length
-- Retrosheet sample excludes the three study-period tiebreakers.
-- Lahman season totals retain tiebreakers; see acceptance notes.

USE mlb_project;

SET @start_year = 2021;
SET @end_year = 2025;

WITH team_game_pitching AS (
    SELECT
        game_id,
        team_id,
        SUM(outs_recorded) AS total_outs,
        SUM(
            CASE WHEN is_starter = 0
                 THEN outs_recorded ELSE 0 END
        ) AS relief_outs,
        SUM(
            CASE WHEN is_starter = 0
                 THEN 1 ELSE 0 END
        ) AS relief_appearances
    FROM PlayerGamePitching
    GROUP BY game_id, team_id
),
classified AS (
    SELECT
        p.*,
        CASE
            WHEN g.actual_innings > g.scheduled_innings
                THEN 'Extra innings'
            ELSE 'Regulation length'
        END AS game_category
    FROM team_game_pitching AS p
    JOIN Game AS g ON p.game_id = g.game_id
    WHERE g.season_year BETWEEN @start_year AND @end_year
      AND g.actual_innings >= g.scheduled_innings
)
SELECT
    game_category,
    COUNT(*) AS team_games,
    ROUND(AVG(relief_outs), 2) AS avg_relief_outs,
    ROUND(
        AVG(relief_outs) / 3.0, 2
    ) AS avg_relief_innings_decimal,
    ROUND(
        AVG(relief_appearances), 2
    ) AS avg_relief_appearances,
    ROUND(
        100.0 * SUM(relief_outs)
        / NULLIF(SUM(total_outs), 0), 2
    ) AS relief_outs_percentage
FROM classified
GROUP BY game_category
ORDER BY game_category;
