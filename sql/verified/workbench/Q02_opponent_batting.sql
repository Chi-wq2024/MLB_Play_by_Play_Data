-- Verified query: Q02_opponent_batting
-- Retrosheet sample excludes the three study-period tiebreakers.
-- Lahman season totals retain tiebreakers; see acceptance notes.

USE mlb_project;

SET @player_id = 'judgeaa01';
SET @start_year = 2021;
SET @end_year = 2025;
SET @min_pa = 20;

SELECT
    opponent.team_id AS opponent_id,
    t.team_name AS opponent_name,
    COUNT(DISTINCT b.game_id) AS games,
    SUM(b.plate_appearances) AS plate_appearances,
    SUM(b.at_bats) AS at_bats,
    SUM(b.hits) AS hits,
    SUM(b.home_runs) AS home_runs,
    SUM(b.walks) AS walks,
    SUM(b.strikeouts) AS strikeouts,
    ROUND(
        1.0 * SUM(b.hits)
        / NULLIF(SUM(b.at_bats), 0), 3
    ) AS batting_average,
    ROUND(
        100.0 * SUM(b.home_runs)
        / NULLIF(SUM(b.plate_appearances), 0), 2
    ) AS home_runs_per_100_pa
FROM PlayerGameBatting AS b
JOIN Game AS g ON b.game_id = g.game_id
JOIN GameTeam AS opponent
    ON b.game_id = opponent.game_id
   AND b.team_id <> opponent.team_id
JOIN Team AS t ON opponent.team_id = t.team_id
WHERE b.player_id = @player_id
  AND g.season_year BETWEEN @start_year AND @end_year
GROUP BY opponent.team_id, t.team_name
HAVING SUM(b.plate_appearances) >= @min_pa
ORDER BY
    batting_average DESC,
    plate_appearances DESC,
    opponent_id;
