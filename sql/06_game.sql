USE mlb_project;

-- Game.csv: nine columns, including actual_innings.
-- actual_innings is the highest inning reached, not fully completed innings.
-- It may be lower than scheduled_innings for shortened games.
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

USE mlb_project;

SELECT COUNT(*) AS game_rows
FROM Game;

SELECT season_year, COUNT(*) AS game_count
FROM Game
GROUP BY season_year
ORDER BY season_year;

SELECT *
FROM Game
ORDER BY game_date, game_id
LIMIT 10;