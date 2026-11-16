USE mlb_project;

-- Inspect the existing Player table definition.
SHOW CREATE TABLE Player;

-- Create game-level batting statistics table.
CREATE TABLE IF NOT EXISTS PlayerGameBatting (
    game_id VARCHAR(20) NOT NULL,
    player_id VARCHAR(20) NOT NULL,
    team_id VARCHAR(10) NOT NULL,

    plate_appearances SMALLINT UNSIGNED NOT NULL,
    at_bats SMALLINT UNSIGNED NOT NULL,
    runs SMALLINT UNSIGNED NOT NULL,
    hits SMALLINT UNSIGNED NOT NULL,
    doubles SMALLINT UNSIGNED NOT NULL,
    triples SMALLINT UNSIGNED NOT NULL,
    home_runs SMALLINT UNSIGNED NOT NULL,
    walks SMALLINT UNSIGNED NOT NULL,
    strikeouts SMALLINT UNSIGNED NOT NULL,
    hit_by_pitch SMALLINT UNSIGNED NOT NULL,
    sacrifice_flies SMALLINT UNSIGNED NOT NULL,

    PRIMARY KEY (game_id, player_id, team_id),

    CONSTRAINT fk_batting_player
        FOREIGN KEY (player_id)
        REFERENCES Player(player_id),

    CONSTRAINT fk_batting_gameteam
        FOREIGN KEY (game_id, team_id)
        REFERENCES GameTeam(game_id, team_id),

    CONSTRAINT ck_batting_hits
        CHECK (hits <= at_bats),

    CONSTRAINT ck_batting_extra_base_hits
        CHECK (doubles + triples + home_runs <= hits)

) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_0900_ai_ci;

-- SHOW CREATE TABLE PlayerGameBatting;


USE mlb_project;

-- The count should equal the combined row count of both CSV files.
SELECT COUNT(*) AS batting_rows
FROM PlayerGameBatting;

-- Count imported batting records by season.
SELECT g.season_year, COUNT(*) AS batting_rows
FROM PlayerGameBatting AS b
JOIN Game AS g ON b.game_id = g.game_id
GROUP BY g.season_year
ORDER BY g.season_year;

-- Find records without a matching Player or GameTeam.
-- Expected result: 0 rows.
SELECT b.game_id, b.player_id, b.team_id
FROM PlayerGameBatting AS b
LEFT JOIN Player AS p
    ON b.player_id = p.player_id
LEFT JOIN GameTeam AS gt
    ON b.game_id = gt.game_id
   AND b.team_id = gt.team_id
WHERE p.player_id IS NULL
   OR gt.game_id IS NULL;
