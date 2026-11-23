-- Verified query: Q01B_player_batting
-- Retrosheet sample excludes the three study-period tiebreakers.
-- Lahman season totals retain tiebreakers; see acceptance notes.

USE mlb_project;

SET @player_id = 'judgeaa01';
SET @start_year = 2021;
SET @end_year = 2025;

SELECT
    b.player_id,
    CONCAT_WS(' ', p.first_name, p.last_name) AS player_name,
    SUM(b.games) AS games,
    SUM(b.at_bats) AS at_bats,
    SUM(b.hits) AS hits,
    SUM(b.home_runs) AS home_runs,
    SUM(b.walks) AS walks,
    SUM(b.strikeouts) AS strikeouts,
    SUM(b.stolen_bases) AS stolen_bases,
    ROUND(
        1.0 * SUM(b.hits) / NULLIF(SUM(b.at_bats), 0), 3
    ) AS batting_average
FROM PlayerSeasonBatting AS b
JOIN Player AS p ON b.player_id = p.player_id
WHERE b.player_id = @player_id
  AND b.season_year BETWEEN @start_year AND @end_year
GROUP BY b.player_id, p.first_name, p.last_name;
