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