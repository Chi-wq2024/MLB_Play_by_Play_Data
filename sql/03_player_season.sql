USE mlb_project;

-- One batting record per player, season, and stint.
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


-- Pitching workload is stored as outs.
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