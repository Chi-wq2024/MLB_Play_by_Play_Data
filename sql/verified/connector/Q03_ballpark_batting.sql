-- Verified query: Q03_ballpark_batting
-- Bind named parameters with MySQL Connector/Python.
-- Retrosheet sample excludes the three study-period tiebreakers.
-- Lahman season totals retain tiebreakers; see acceptance notes.

SELECT
    park.ballpark_id,
    park.ballpark_name,
    COUNT(DISTINCT b.game_id) AS games,
    SUM(b.plate_appearances) AS plate_appearances,
    SUM(b.at_bats) AS at_bats,
    SUM(b.hits) AS hits,
    SUM(b.home_runs) AS home_runs,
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
JOIN Ballpark AS park ON g.ballpark_id = park.ballpark_id
WHERE b.player_id = %(player_id)s
  AND g.season_year BETWEEN %(start_year)s AND %(end_year)s
GROUP BY park.ballpark_id, park.ballpark_name
HAVING SUM(b.plate_appearances) >= %(min_pa)s
ORDER BY
    batting_average DESC,
    plate_appearances DESC,
    park.ballpark_id;
