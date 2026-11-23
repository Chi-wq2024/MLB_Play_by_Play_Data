-- Select the intended database in Workbench before executing these checks.
SELECT COUNT(*) AS team_count
FROM Team;

SELECT *
FROM Team
WHERE team_id = 'ANA';

SELECT *
FROM PlayerSeasonBatting
LIMIT 10;
SHOW CREATE TABLE Team;

SELECT *
FROM Team
WHERE team_id IN ('ANA', 'LAA', 'FLO', 'MIA', 'ATH', 'OAK');

SELECT DISTINCT team_id
FROM PlayerSeasonBatting
ORDER BY team_id;
-- 1. Count records in all 11 core tables.
SELECT 'Player' AS table_name, COUNT(*) AS row_count FROM Player
UNION ALL
SELECT 'Team', COUNT(*) FROM Team
UNION ALL
SELECT 'Ballpark', COUNT(*) FROM Ballpark
UNION ALL
SELECT 'Game', COUNT(*) FROM Game
UNION ALL
SELECT 'GameTeam', COUNT(*) FROM GameTeam
UNION ALL
SELECT 'TeamSeason', COUNT(*) FROM TeamSeason
UNION ALL
SELECT 'PlayerSeasonBatting', COUNT(*) FROM PlayerSeasonBatting
UNION ALL
SELECT 'PlayerSeasonPitching', COUNT(*) FROM PlayerSeasonPitching
UNION ALL
SELECT 'PlayerGameBatting', COUNT(*) FROM PlayerGameBatting
UNION ALL
SELECT 'PlayerGamePitching', COUNT(*) FROM PlayerGamePitching
UNION ALL
SELECT 'Play', COUNT(*) FROM Play;

-- 2. Compare yearly coverage across season-level and game-level tables.
SELECT
    'Game' AS table_name,
    season_year,
    COUNT(*) AS row_count
FROM Game
GROUP BY season_year

UNION ALL

SELECT 'TeamSeason', season_year, COUNT(*)
FROM TeamSeason
GROUP BY season_year

UNION ALL

SELECT 'PlayerSeasonBatting', season_year, COUNT(*)
FROM PlayerSeasonBatting
GROUP BY season_year

UNION ALL

SELECT 'PlayerSeasonPitching', season_year, COUNT(*)
FROM PlayerSeasonPitching
GROUP BY season_year

UNION ALL

SELECT 'PlayerGameBatting', g.season_year, COUNT(*)
FROM PlayerGameBatting AS b
JOIN Game AS g ON b.game_id = g.game_id
GROUP BY g.season_year

UNION ALL

SELECT 'PlayerGamePitching', g.season_year, COUNT(*)
FROM PlayerGamePitching AS p
JOIN Game AS g ON p.game_id = g.game_id
GROUP BY g.season_year

UNION ALL

SELECT 'Play', g.season_year, COUNT(*)
FROM Play AS p
JOIN Game AS g ON p.game_id = g.game_id
GROUP BY g.season_year

ORDER BY table_name, season_year;


-- 3. Find orphan records across all declared parent-child relationships.
SELECT 'Game → Ballpark' AS check_name, COUNT(*) AS unmatched_rows
FROM Game AS c
LEFT JOIN Ballpark AS p ON c.ballpark_id = p.ballpark_id
WHERE p.ballpark_id IS NULL

UNION ALL

SELECT 'GameTeam → Game', COUNT(*)
FROM GameTeam AS c
LEFT JOIN Game AS p ON c.game_id = p.game_id
WHERE p.game_id IS NULL

UNION ALL

SELECT 'GameTeam → Team', COUNT(*)
FROM GameTeam AS c
LEFT JOIN Team AS p ON c.team_id = p.team_id
WHERE p.team_id IS NULL

UNION ALL

SELECT 'TeamSeason → Team', COUNT(*)
FROM TeamSeason AS c
LEFT JOIN Team AS p ON c.team_id = p.team_id
WHERE p.team_id IS NULL

UNION ALL

SELECT 'PlayerSeasonBatting → Player', COUNT(*)
FROM PlayerSeasonBatting AS c
LEFT JOIN Player AS p ON c.player_id = p.player_id
WHERE p.player_id IS NULL

UNION ALL

SELECT 'PlayerSeasonBatting → Team', COUNT(*)
FROM PlayerSeasonBatting AS c
LEFT JOIN Team AS p ON c.team_id = p.team_id
WHERE p.team_id IS NULL

UNION ALL

SELECT 'PlayerSeasonPitching → Player', COUNT(*)
FROM PlayerSeasonPitching AS c
LEFT JOIN Player AS p ON c.player_id = p.player_id
WHERE p.player_id IS NULL

UNION ALL

SELECT 'PlayerSeasonPitching → Team', COUNT(*)
FROM PlayerSeasonPitching AS c
LEFT JOIN Team AS p ON c.team_id = p.team_id
WHERE p.team_id IS NULL

UNION ALL

SELECT 'PlayerGameBatting → Player', COUNT(*)
FROM PlayerGameBatting AS c
LEFT JOIN Player AS p ON c.player_id = p.player_id
WHERE p.player_id IS NULL

UNION ALL

SELECT 'PlayerGameBatting → GameTeam', COUNT(*)
FROM PlayerGameBatting AS c
LEFT JOIN GameTeam AS p
    ON c.game_id = p.game_id AND c.team_id = p.team_id
WHERE p.game_id IS NULL

UNION ALL

SELECT 'PlayerGamePitching → Player', COUNT(*)
FROM PlayerGamePitching AS c
LEFT JOIN Player AS p ON c.player_id = p.player_id
WHERE p.player_id IS NULL

UNION ALL

SELECT 'PlayerGamePitching → GameTeam', COUNT(*)
FROM PlayerGamePitching AS c
LEFT JOIN GameTeam AS p
    ON c.game_id = p.game_id AND c.team_id = p.team_id
WHERE p.game_id IS NULL

UNION ALL

SELECT 'Play → Game', COUNT(*)
FROM Play AS c
LEFT JOIN Game AS p ON c.game_id = p.game_id
WHERE p.game_id IS NULL

UNION ALL

SELECT 'Play → batter', COUNT(*)
FROM Play AS c
LEFT JOIN Player AS p ON c.batter_id = p.player_id
WHERE p.player_id IS NULL

UNION ALL

SELECT 'Play → pitcher', COUNT(*)
FROM Play AS c
LEFT JOIN Player AS p ON c.pitcher_id = p.player_id
WHERE p.player_id IS NULL;


-- 4.1 Expected result: 0 rows.
SELECT
    g.game_id,
    COUNT(gt.team_id) AS team_count,
    SUM(CASE WHEN gt.home_away = 'H' THEN 1 ELSE 0 END) AS home_count,
    SUM(CASE WHEN gt.home_away = 'V' THEN 1 ELSE 0 END) AS visitor_count
FROM Game AS g
LEFT JOIN GameTeam AS gt ON g.game_id = gt.game_id
GROUP BY g.game_id
HAVING team_count <> 2
    OR home_count <> 1
    OR visitor_count <> 1;


-- 4.2 Find game-team combinations without batting or pitching records.
-- Investigate every returned row.
SELECT
    gt.game_id,
    gt.team_id,
    NOT EXISTS (
        SELECT 1
        FROM PlayerGameBatting AS b
        WHERE b.game_id = gt.game_id
          AND b.team_id = gt.team_id
    ) AS missing_batting,
    NOT EXISTS (
        SELECT 1
        FROM PlayerGamePitching AS p
        WHERE p.game_id = gt.game_id
          AND p.team_id = gt.team_id
    ) AS missing_pitching
FROM GameTeam AS gt
WHERE NOT EXISTS (
    SELECT 1
    FROM PlayerGameBatting AS b
    WHERE b.game_id = gt.game_id
      AND b.team_id = gt.team_id
)
OR NOT EXISTS (
    SELECT 1
    FROM PlayerGamePitching AS p
    WHERE p.game_id = gt.game_id
      AND p.team_id = gt.team_id
);


-- 4.3 Find games without play-by-play records.
SELECT g.game_id, g.game_date, g.season_year
FROM Game AS g
WHERE NOT EXISTS (
    SELECT 1
    FROM Play AS p
    WHERE p.game_id = g.game_id
)
ORDER BY g.game_date;


-- 5. Aggregate player statistics before joining to team totals.
WITH batting_totals AS (
    SELECT
        game_id,
        team_id,
        SUM(runs) AS player_runs,
        SUM(hits) AS player_hits
    FROM PlayerGameBatting
    GROUP BY game_id, team_id
)
SELECT
    gt.game_id,
    gt.team_id,
    gt.runs AS team_runs,
    b.player_runs,
    gt.hits AS team_hits,
    b.player_hits
FROM GameTeam AS gt
JOIN batting_totals AS b
    ON gt.game_id = b.game_id
   AND gt.team_id = b.team_id
WHERE (gt.runs IS NOT NULL AND gt.runs <> b.player_runs)
   OR (gt.hits IS NOT NULL AND gt.hits <> b.player_hits);
