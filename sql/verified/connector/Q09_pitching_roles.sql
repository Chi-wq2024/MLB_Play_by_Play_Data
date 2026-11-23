-- Verified query: Q09_pitching_roles
-- Bind named parameters with MySQL Connector/Python.
-- Retrosheet sample excludes the three study-period tiebreakers.
-- Lahman season totals retain tiebreakers; see acceptance notes.

SELECT
    g.season_year,
    SUM(
        CASE WHEN p.is_starter = 1
             THEN p.outs_recorded ELSE 0 END
    ) AS starter_outs,
    SUM(
        CASE WHEN p.is_starter = 0
             THEN p.outs_recorded ELSE 0 END
    ) AS relief_outs,
    SUM(p.outs_recorded) AS total_outs,
    ROUND(
        100.0 * SUM(
            CASE WHEN p.is_starter = 0
                 THEN p.outs_recorded ELSE 0 END
        )
        / NULLIF(SUM(p.outs_recorded), 0), 2
    ) AS relief_outs_percentage
FROM PlayerGamePitching AS p
JOIN Game AS g ON p.game_id = g.game_id
WHERE g.season_year BETWEEN 2006 AND 2010
   OR g.season_year BETWEEN 2021 AND 2025
GROUP BY g.season_year
ORDER BY g.season_year;
