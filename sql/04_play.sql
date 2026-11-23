USE mlb_project;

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

-- SHOW CREATE TABLE IF NOT EXISTS Play;

USE mlb_project;

-- The count should equal the combined row count of both CSV files.
SELECT COUNT(*) AS play_rows
FROM Play;

-- Count imported plays by season.
SELECT
    g.season_year,
    COUNT(*) AS play_rows,
    COUNT(DISTINCT p.game_id) AS games_with_plays
FROM Play AS p
JOIN Game AS g ON p.game_id = g.game_id
GROUP BY g.season_year
ORDER BY g.season_year;

-- Count records without a matching Game, batter, or pitcher.
-- Expected result: 0 for every check.
SELECT
    'Missing Game' AS check_name,
    COUNT(*) AS unmatched_rows
FROM Play AS p
LEFT JOIN Game AS g ON p.game_id = g.game_id
WHERE g.game_id IS NULL

UNION ALL

SELECT 'Missing batter', COUNT(*)
FROM Play AS p
LEFT JOIN Player AS b ON p.batter_id = b.player_id
WHERE b.player_id IS NULL

UNION ALL

SELECT 'Missing pitcher', COUNT(*)
FROM Play AS p
LEFT JOIN Player AS pitcher ON p.pitcher_id = pitcher.player_id
WHERE pitcher.player_id IS NULL;