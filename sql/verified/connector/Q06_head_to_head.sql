-- Verified query: Q06_head_to_head
-- Bind named parameters with MySQL Connector/Python.
-- Retrosheet sample excludes the three study-period tiebreakers.
-- Lahman season totals retain tiebreakers; see acceptance notes.

SELECT
    opponent.team_id AS opponent_id,
    t.team_name AS opponent_name,
    COUNT(*) AS games,
    SUM(
        CASE WHEN selected.runs > opponent.runs
             THEN 1 ELSE 0 END
    ) AS wins,
    SUM(
        CASE WHEN selected.runs < opponent.runs
             THEN 1 ELSE 0 END
    ) AS losses,
    SUM(
        CASE WHEN selected.runs = opponent.runs
             THEN 1 ELSE 0 END
    ) AS ties,
    ROUND(
        1.0 * SUM(
            CASE WHEN selected.runs > opponent.runs
                 THEN 1 ELSE 0 END
        )
        / NULLIF(SUM(
            CASE WHEN selected.runs <> opponent.runs
                 THEN 1 ELSE 0 END
        ), 0), 3
    ) AS winning_percentage,
    SUM(selected.runs) AS runs_scored,
    SUM(opponent.runs) AS runs_allowed,
    SUM(selected.runs) - SUM(opponent.runs) AS run_differential
FROM GameTeam AS selected
JOIN GameTeam AS opponent
    ON selected.game_id = opponent.game_id
   AND selected.team_id <> opponent.team_id
JOIN Game AS g ON selected.game_id = g.game_id
JOIN Team AS t ON opponent.team_id = t.team_id
WHERE selected.team_id = %(team_id)s
  AND g.season_year BETWEEN %(start_year)s AND %(end_year)s
  AND selected.runs IS NOT NULL
  AND opponent.runs IS NOT NULL
GROUP BY opponent.team_id, t.team_name
HAVING COUNT(*) >= %(min_games)s
ORDER BY winning_percentage DESC, games DESC, opponent_id;
