-- Verified query: Q04_matchup_ranking
-- Retrosheet sample excludes the three study-period tiebreakers.
-- Lahman season totals retain tiebreakers; see acceptance notes.

USE mlb_project;

SET @start_year = 2021;
SET @end_year = 2025;
SET @min_matchup_pa = 10;

WITH matchups AS (
    SELECT
        pl.batter_id,
        pl.pitcher_id,
        SUM(pl.is_plate_appearance) AS plate_appearances,
        SUM(pl.is_at_bat) AS at_bats,
        SUM(
            pl.is_single + pl.is_double
            + pl.is_triple + pl.is_home_run
        ) AS hits,
        SUM(pl.is_home_run) AS home_runs,
        SUM(pl.is_walk) AS walks,
        SUM(pl.is_strikeout) AS strikeouts
    FROM Play AS pl
    JOIN Game AS g ON pl.game_id = g.game_id
    WHERE g.season_year BETWEEN @start_year AND @end_year
    GROUP BY pl.batter_id, pl.pitcher_id
    HAVING SUM(pl.is_plate_appearance) >= @min_matchup_pa
)
SELECT
    m.batter_id,
    CONCAT_WS(' ', b.first_name, b.last_name) AS batter_name,
    m.pitcher_id,
    CONCAT_WS(' ', p.first_name, p.last_name) AS pitcher_name,
    m.plate_appearances,
    m.at_bats,
    m.hits,
    m.home_runs,
    m.walks,
    m.strikeouts,
    ROUND(
        1.0 * m.hits / NULLIF(m.at_bats, 0), 3
    ) AS batting_average
FROM matchups AS m
JOIN Player AS b ON m.batter_id = b.player_id
JOIN Player AS p ON m.pitcher_id = p.player_id
ORDER BY
    m.plate_appearances DESC,
    m.batter_id,
    m.pitcher_id
LIMIT 20;
