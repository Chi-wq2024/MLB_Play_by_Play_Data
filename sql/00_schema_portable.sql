-- Creation-only schema. Select an empty database explicitly before running.
-- No existing table is dropped; IF NOT EXISTS does not migrate an old schema.

-- 01_player.sql
CREATE TABLE IF NOT EXISTS Player (
    player_id VARCHAR(20) NOT NULL,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    birth_date DATE,
    bats VARCHAR(10),
    throws VARCHAR(10),
    retro_player_id VARCHAR(20) NULL,

    PRIMARY KEY (player_id),
    CONSTRAINT uq_player_retro_id UNIQUE (retro_player_id)
);

-- 08_team.sql
CREATE TABLE IF NOT EXISTS Team (
    team_id VARCHAR(10) NOT NULL,
    team_name VARCHAR(100) NOT NULL,
    franchise_id VARCHAR(10) NULL,
    PRIMARY KEY (team_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 
COLLATE=utf8mb4_0900_ai_ci;

-- 05_ballpark.sql
CREATE TABLE IF NOT EXISTS Ballpark (
    ballpark_id VARCHAR(10) NOT NULL,
    ballpark_name VARCHAR(150) NOT NULL,
    city VARCHAR(100) NULL,
    state VARCHAR(50) NULL,
    country VARCHAR(50) NULL,
    PRIMARY KEY (ballpark_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 06_game.sql
CREATE TABLE IF NOT EXISTS Game (
    game_id VARCHAR(20) NOT NULL,
    game_date DATE NOT NULL,
    season_year SMALLINT UNSIGNED NOT NULL,
    ballpark_id VARCHAR(10) NOT NULL,
    day_night VARCHAR(10) NULL,
    game_type VARCHAR(20) NOT NULL,
    scheduled_innings TINYINT UNSIGNED NOT NULL,
    actual_innings TINYINT UNSIGNED NULL,
    attendance INT UNSIGNED NULL,
    PRIMARY KEY (game_id),
    CONSTRAINT fk_game_ballpark FOREIGN KEY (ballpark_id)
        REFERENCES Ballpark (ballpark_id),
    CONSTRAINT ck_game_scheduled_innings CHECK (scheduled_innings > 0),
    CONSTRAINT ck_game_actual_innings CHECK (actual_innings > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 07_gameteam.sql
CREATE TABLE IF NOT EXISTS GameTeam (
    game_id VARCHAR(20) NOT NULL,
    team_id VARCHAR(10) NOT NULL,
    home_away CHAR(1) NOT NULL,
    runs SMALLINT UNSIGNED NULL,
    hits SMALLINT UNSIGNED NULL,
    errors SMALLINT UNSIGNED NULL,
    PRIMARY KEY (game_id, team_id),
    UNIQUE KEY uq_gameteam_role (game_id, home_away),
    CONSTRAINT fk_gameteam_game FOREIGN KEY (game_id)
        REFERENCES Game (game_id),
    CONSTRAINT fk_gameteam_team FOREIGN KEY (team_id)
        REFERENCES Team (team_id),
    CONSTRAINT ck_gameteam_role CHECK (home_away IN ('H', 'V'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 09_teamseason.sql
CREATE TABLE IF NOT EXISTS TeamSeason (
    team_id VARCHAR(10) NOT NULL,
    season_year SMALLINT UNSIGNED NOT NULL,
    team_name VARCHAR(100) NOT NULL,
    league_id VARCHAR(10) NOT NULL,
    division_id VARCHAR(10) NULL,
    games SMALLINT UNSIGNED NOT NULL,
    wins SMALLINT UNSIGNED NOT NULL,
    losses SMALLINT UNSIGNED NOT NULL,
    `rank` SMALLINT UNSIGNED NULL,
    runs_scored SMALLINT UNSIGNED NULL,
    runs_allowed SMALLINT UNSIGNED NULL,
    at_bats INT UNSIGNED NULL,
    hits SMALLINT UNSIGNED NULL,
    home_runs SMALLINT UNSIGNED NULL,
    walks SMALLINT UNSIGNED NULL,
    strikeouts SMALLINT UNSIGNED NULL,
    stolen_bases SMALLINT UNSIGNED NULL,
    caught_stealing SMALLINT UNSIGNED NULL,
    hit_by_pitch SMALLINT UNSIGNED NULL,
    sacrifice_flies SMALLINT UNSIGNED NULL,
    PRIMARY KEY (team_id, season_year),
    CONSTRAINT fk_teamseason_team FOREIGN KEY (team_id)
        REFERENCES Team (team_id),
    CONSTRAINT ck_teamseason_record CHECK (wins + losses <= games)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 03_player_season.sql
CREATE TABLE IF NOT EXISTS PlayerSeasonBatting (
    player_id VARCHAR(20) NOT NULL,
    season_year SMALLINT NOT NULL,
    stint SMALLINT NOT NULL,
    team_id VARCHAR(20) NOT NULL,
    games INT,
    at_bats INT,
    runs INT,
    hits INT,
    doubles INT,
    triples INT,
    home_runs INT,
    walks INT,
    strikeouts INT,
    stolen_bases INT,
    caught_stealing INT,
    hit_by_pitch INT,
    sacrifice_hits INT,
    sacrifice_flies INT,

    PRIMARY KEY (player_id, season_year, stint),

    FOREIGN KEY (player_id)
        REFERENCES Player(player_id),

    FOREIGN KEY (team_id)
        REFERENCES Team(team_id)
) ENGINE = InnoDB;

-- 03_player_season.sql
CREATE TABLE IF NOT EXISTS PlayerSeasonPitching (
    player_id VARCHAR(20) NOT NULL,
    season_year SMALLINT NOT NULL,
    stint SMALLINT NOT NULL,
    team_id VARCHAR(20) NOT NULL,
    games INT,
    games_started INT,
    wins INT,
    losses INT,
    innings_outs INT,
    hits_allowed INT,
    runs_allowed INT,
    earned_runs INT,
    home_runs_allowed INT,
    walks INT,
    strikeouts INT,

    PRIMARY KEY (player_id, season_year, stint),

    FOREIGN KEY (player_id)
        REFERENCES Player(player_id),

    FOREIGN KEY (team_id)
        REFERENCES Team(team_id)
) ENGINE = InnoDB;

-- 10_PlayerGameBatting.sql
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

-- 11_PlayerGamePitching.sql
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

-- 04_play.sql
CREATE TABLE IF NOT EXISTS Play (
    game_id VARCHAR(20) NOT NULL,
    event_no SMALLINT UNSIGNED NOT NULL,
    inning TINYINT UNSIGNED NOT NULL,
    half_inning TINYINT NOT NULL,
    batter_id VARCHAR(20) NOT NULL,
    pitcher_id VARCHAR(20) NOT NULL,
    event_type VARCHAR(255),
    is_plate_appearance BOOLEAN NOT NULL,
    is_at_bat BOOLEAN NOT NULL,
    outs_before TINYINT UNSIGNED NOT NULL,
    runs_scored TINYINT UNSIGNED NOT NULL,
    is_single BOOLEAN NOT NULL,
    is_double BOOLEAN NOT NULL,
    is_triple BOOLEAN NOT NULL,
    is_home_run BOOLEAN NOT NULL,
    is_walk BOOLEAN NOT NULL,
    is_strikeout BOOLEAN NOT NULL,

    PRIMARY KEY (game_id, event_no),

    FOREIGN KEY (game_id)
        REFERENCES Game(game_id),

    FOREIGN KEY (batter_id)
        REFERENCES Player(player_id),

    FOREIGN KEY (pitcher_id)
        REFERENCES Player(player_id),

    CHECK (half_inning IN (0, 1)),
    CHECK (is_plate_appearance IN (0, 1)),
    CHECK (is_at_bat IN (0, 1)),

    CONSTRAINT ck_play_inning
        CHECK (inning >= 1),

    CONSTRAINT ck_play_single
        CHECK (is_single IN (0, 1)),

    CONSTRAINT ck_play_double
        CHECK (is_double IN (0, 1)),

    CONSTRAINT ck_play_triple
        CHECK (is_triple IN (0, 1)),

    CONSTRAINT ck_play_home_run
        CHECK (is_home_run IN (0, 1)),

    CONSTRAINT ck_play_walk
        CHECK (is_walk IN (0, 1)),

    CONSTRAINT ck_play_strikeout
        CHECK (is_strikeout IN (0, 1))
);
