USE mlb_project;

-- Set parameters for this query.
SET @player_id = 'wangch01';
SET @start_year = 2006;
SET @end_year = 2010;

-- Q1A: Summarize a player's pitching performance over a selected period.
WITH totals AS (
    SELECT
        player_id,
        SUM(games) AS games,
        SUM(games_started) AS games_started,
        SUM(wins) AS wins,
        SUM(losses) AS losses,
        SUM(innings_outs) AS pitching_outs,
        SUM(earned_runs) AS earned_runs,
        SUM(hits_allowed) AS hits_allowed,
        SUM(walks) AS walks,
        SUM(strikeouts) AS strikeouts
    FROM PlayerSeasonPitching
    WHERE player_id = @player_id
      AND season_year BETWEEN @start_year AND @end_year
    GROUP BY player_id
)
SELECT
    t.player_id,
    CONCAT_WS(' ', p.first_name, p.last_name) AS player_name,
    t.games,
    t.games_started,
    t.wins,
    t.losses,
    t.pitching_outs,
    CONCAT(t.pitching_outs DIV 3, '.', MOD(t.pitching_outs, 3)) AS innings_pitched,
    t.earned_runs,
    t.walks,
    t.strikeouts,
    ROUND(27.0 * t.earned_runs / NULLIF(t.pitching_outs, 0), 3) AS era,
    ROUND(3.0 * (t.hits_allowed + t.walks) / NULLIF(t.pitching_outs, 0), 3) AS whip
FROM totals AS t
JOIN Player AS p ON t.player_id = p.player_id;



-- Q1B: Summarize a player's batting performance over a selected period.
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
    ROUND(1.0 * SUM(b.hits) / NULLIF(SUM(b.at_bats), 0), 3) AS batting_average
FROM PlayerSeasonBatting AS b
JOIN Player AS p ON b.player_id = p.player_id
WHERE b.player_id = @player_id
  AND b.season_year BETWEEN @start_year AND @end_year
GROUP BY b.player_id, p.first_name, p.last_name;
