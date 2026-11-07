USE mlb_project;

-- Store one batting record per player, season, and stint.
CREATE TABLE PlayerSeasonBatting (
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
    FOREIGN KEY (player_id) REFERENCES Player(player_id),
    FOREIGN KEY (team_id) REFERENCES Team(team_id)
) ENGINE = InnoDB;

-- Store pitching workload as outs rather than decimal innings.
CREATE TABLE PlayerSeasonPitching (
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
    FOREIGN KEY (player_id) REFERENCES Player(player_id),
    FOREIGN KEY (team_id) REFERENCES Team(team_id)
) ENGINE = InnoDB;

-- Check batting records by season.
SELECT season_year, COUNT(*) AS record_count
FROM PlayerSeasonBatting
GROUP BY season_year
ORDER BY season_year;

-- Check pitching records by season.
SELECT season_year, COUNT(*) AS record_count
FROM PlayerSeasonPitching
GROUP BY season_year
ORDER BY season_year;

-- Retrieve Chien-Ming Wang's pitching records.
SELECT
    p.first_name,
    p.last_name,
    s.season_year,
    s.stint,
    s.team_id,
    s.games,
    s.games_started,
    s.wins,
    s.losses,
    s.innings_outs
FROM PlayerSeasonPitching AS s
JOIN Player AS p
    ON p.player_id = s.player_id
WHERE s.player_id = 'wangch01'
ORDER BY s.season_year, s.stint;