USE mlb_project;

-- Create game-level pitching statistics table.
CREATE TABLE IF NOT EXISTS PlayerGamePitching (
    game_id VARCHAR(20) NOT NULL,
    player_id VARCHAR(20) NOT NULL,
    team_id VARCHAR(10) NOT NULL,

    is_starter TINYINT UNSIGNED NOT NULL,
    outs_recorded SMALLINT UNSIGNED NOT NULL,
    hits_allowed SMALLINT UNSIGNED NOT NULL,
    runs_allowed SMALLINT UNSIGNED NOT NULL,
    earned_runs SMALLINT UNSIGNED NOT NULL,
    home_runs_allowed SMALLINT UNSIGNED NOT NULL,
    walks SMALLINT UNSIGNED NOT NULL,
    strikeouts SMALLINT UNSIGNED NOT NULL,

    PRIMARY KEY (game_id, player_id),

    CONSTRAINT fk_pitching_player
        FOREIGN KEY (player_id)
        REFERENCES Player(player_id),

    CONSTRAINT fk_pitching_gameteam
        FOREIGN KEY (game_id, team_id)
        REFERENCES GameTeam(game_id, team_id),

    CONSTRAINT ck_pitching_starter
        CHECK (is_starter IN (0, 1)),

    CONSTRAINT ck_pitching_earned_runs
        CHECK (earned_runs <= runs_allowed),

    CONSTRAINT ck_pitching_home_runs
        CHECK (home_runs_allowed <= hits_allowed)

) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_0900_ai_ci;

-- SHOW CREATE TABLE PlayerGamePitching;


USE mlb_project;

-- The count should equal the combined row count of both CSV files.
SELECT COUNT(*) AS pitching_rows
FROM PlayerGamePitching;

-- Count imported pitching records by season.
SELECT g.season_year, COUNT(*) AS pitching_rows
FROM PlayerGamePitching AS p
JOIN Game AS g ON p.game_id = g.game_id
GROUP BY g.season_year
ORDER BY g.season_year;

-- Find records without a matching Player or GameTeam.
-- Expected result: 0 rows.
SELECT p.game_id, p.player_id, p.team_id
FROM PlayerGamePitching AS p
LEFT JOIN Player AS player
    ON p.player_id = player.player_id
LEFT JOIN GameTeam AS gt
    ON p.game_id = gt.game_id
   AND p.team_id = gt.team_id
WHERE player.player_id IS NULL
   OR gt.game_id IS NULL;