-- Verified query: Q02_opponent_pitching
-- Bind named parameters with MySQL Connector/Python.
-- Retrosheet sample excludes the three study-period tiebreakers.
-- Lahman season totals retain tiebreakers; see acceptance notes.

SELECT
    opponent.team_id AS opponent_id,
    t.team_name AS opponent_name,
    COUNT(DISTINCT p.game_id) AS games,
    SUM(p.outs_recorded) AS pitching_outs,
    SUM(p.earned_runs) AS earned_runs,
    SUM(p.hits_allowed) AS hits_allowed,
    SUM(p.walks) AS walks,
    SUM(p.strikeouts) AS strikeouts,
    ROUND(
        27.0 * SUM(p.earned_runs)
        / NULLIF(SUM(p.outs_recorded), 0), 3
    ) AS era,
    ROUND(
        3.0 * (SUM(p.hits_allowed) + SUM(p.walks))
        / NULLIF(SUM(p.outs_recorded), 0), 3
    ) AS whip
FROM PlayerGamePitching AS p
JOIN Game AS g ON p.game_id = g.game_id
JOIN GameTeam AS opponent
    ON p.game_id = opponent.game_id
   AND p.team_id <> opponent.team_id
JOIN Team AS t ON opponent.team_id = t.team_id
WHERE p.player_id = %(player_id)s
  AND g.season_year BETWEEN %(start_year)s AND %(end_year)s
GROUP BY opponent.team_id, t.team_name
HAVING SUM(p.outs_recorded) >= %(min_pitching_outs)s
ORDER BY era ASC, whip ASC, pitching_outs DESC, opponent_id;
