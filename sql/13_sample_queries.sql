-- 6.1 Show the 20 player-game records with the most home runs in 2025.
SELECT
    g.game_date,
    b.game_id,
    b.player_id,
    CONCAT_WS(' ', p.first_name, p.last_name) AS player_name,
    b.team_id,
    park.ballpark_name,
    b.at_bats,
    b.hits,
    b.home_runs
FROM PlayerGameBatting AS b
JOIN Player AS p ON b.player_id = p.player_id
JOIN Game AS g ON b.game_id = g.game_id
JOIN Ballpark AS park ON g.ballpark_id = park.ballpark_id
WHERE g.season_year = 2025
ORDER BY b.home_runs DESC, b.hits DESC, b.game_id, b.player_id
LIMIT 20;


-- 6.2 Show NYA-BOS games in 2025.
SELECT
    g.game_date,
    g.game_id,
    away.team_id AS away_team,
    away.runs AS away_runs,
    home.team_id AS home_team,
    home.runs AS home_runs
FROM Game AS g
JOIN GameTeam AS home
    ON g.game_id = home.game_id
   AND home.home_away = 'H'
JOIN GameTeam AS away
    ON g.game_id = away.game_id
   AND away.home_away = 'V'
WHERE g.season_year = 2025
  AND (
      (home.team_id = 'NYA' AND away.team_id = 'BOS')
      OR
      (home.team_id = 'BOS' AND away.team_id = 'NYA')
  )
ORDER BY g.game_date, g.game_id;


-- 6.3 Summarize batter-pitcher matchups with at least 10 plate appearances.
SELECT
    pl.batter_id,
    CONCAT_WS(' ', b.first_name, b.last_name) AS batter_name,
    pl.pitcher_id,
    CONCAT_WS(' ', p.first_name, p.last_name) AS pitcher_name,
    SUM(pl.is_plate_appearance) AS plate_appearances,
    SUM(pl.is_at_bat) AS at_bats,
    SUM(
        pl.is_single + pl.is_double + pl.is_triple + pl.is_home_run
    ) AS hits,
    SUM(pl.is_home_run) AS home_runs,
    SUM(pl.is_walk) AS walks,
    SUM(pl.is_strikeout) AS strikeouts,
    ROUND(
        SUM(
            pl.is_single + pl.is_double + pl.is_triple + pl.is_home_run
        ) / NULLIF(SUM(pl.is_at_bat), 0),
        3
    ) AS batting_average
FROM Play AS pl
JOIN Player AS b ON pl.batter_id = b.player_id
JOIN Player AS p ON pl.pitcher_id = p.player_id
JOIN Game AS g ON pl.game_id = g.game_id
WHERE g.season_year = 2025
GROUP BY
    pl.batter_id, b.first_name, b.last_name,
    pl.pitcher_id, p.first_name, p.last_name
HAVING SUM(pl.is_plate_appearance) >= 10
ORDER BY home_runs DESC, hits DESC, pl.batter_id, pl.pitcher_id
LIMIT 20;
