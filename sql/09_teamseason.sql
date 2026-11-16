USE mlb_project;

-- TeamSeason.csv: one record per source team code and season.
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


USE mlb_project;

-- The total row count should match the CSV file.
SELECT COUNT(*) AS teamseason_rows
FROM TeamSeason;

-- Count team records by season.
SELECT season_year, COUNT(*) AS team_count
FROM TeamSeason
GROUP BY season_year
ORDER BY season_year;

-- Find records without a matching Team.
-- Expected result: 0 rows.
SELECT ts.team_id, ts.season_year
FROM TeamSeason AS ts
LEFT JOIN Team AS t ON ts.team_id = t.team_id
WHERE t.team_id IS NULL;