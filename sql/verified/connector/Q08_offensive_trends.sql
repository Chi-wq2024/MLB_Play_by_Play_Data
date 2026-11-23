-- Verified query: Q08_offensive_trends
-- Bind named parameters with MySQL Connector/Python.
-- Retrosheet sample excludes the three study-period tiebreakers.
-- Lahman season totals retain tiebreakers; see acceptance notes.

WITH batting_by_period AS (
    SELECT
        CASE
            WHEN g.season_year BETWEEN 2006 AND 2010
                THEN '2006-2010'
            ELSE '2021-2025'
        END AS period,
        SUM(b.plate_appearances) AS plate_appearances,
        SUM(b.at_bats) AS at_bats,
        SUM(b.hits) AS hits,
        SUM(b.home_runs) AS home_runs,
        SUM(b.strikeouts) AS strikeouts
    FROM PlayerGameBatting AS b
    JOIN Game AS g ON b.game_id = g.game_id
    WHERE g.season_year BETWEEN 2006 AND 2010
       OR g.season_year BETWEEN 2021 AND 2025
    GROUP BY period
),
steals_by_period AS (
    -- The three excluded tiebreakers contributed 0 SB and 0 CS.
    -- No numerical deduction from Lahman totals is required.
    SELECT
        CASE
            WHEN season_year BETWEEN 2006 AND 2010
                THEN '2006-2010'
            ELSE '2021-2025'
        END AS period,
        SUM(stolen_bases) AS stolen_bases,
        SUM(caught_stealing) AS caught_stealing
    FROM PlayerSeasonBatting
    WHERE season_year BETWEEN 2006 AND 2010
       OR season_year BETWEEN 2021 AND 2025
    GROUP BY period
),
games_by_period AS (
    SELECT
        CASE
            WHEN season_year BETWEEN 2006 AND 2010
                THEN '2006-2010'
            ELSE '2021-2025'
        END AS period,
        COUNT(*) AS games
    FROM Game
    WHERE season_year BETWEEN 2006 AND 2010
       OR season_year BETWEEN 2021 AND 2025
    GROUP BY period
)
SELECT
    b.period,
    g.games,
    b.plate_appearances,
    ROUND(
        100.0 * b.home_runs
        / NULLIF(b.plate_appearances, 0), 2
    ) AS home_runs_per_100_pa,
    ROUND(
        100.0 * b.strikeouts
        / NULLIF(b.plate_appearances, 0), 2
    ) AS strikeouts_per_100_pa,
    ROUND(
        1.0 * b.hits / NULLIF(b.at_bats, 0), 3
    ) AS batting_average,
    s.stolen_bases,
    ROUND(
        1.0 * s.stolen_bases / NULLIF(g.games, 0), 3
    ) AS stolen_bases_per_game,
    ROUND(
        100.0 * s.stolen_bases
        / NULLIF(s.stolen_bases + s.caught_stealing, 0), 2
    ) AS stolen_base_success_percentage
FROM batting_by_period AS b
JOIN steals_by_period AS s ON b.period = s.period
JOIN games_by_period AS g ON b.period = g.period
ORDER BY b.period;
