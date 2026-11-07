USE mlb_project;

-- Remove the Player table and all its data.
DROP TABLE Player;

-- Recreate the complete Player structure.
CREATE TABLE Player (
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

-- Verify player counts and available ID mappings.
SELECT
    COUNT(*) AS total_players,
    COUNT(retro_player_id) AS mapped_players,
    SUM(retro_player_id IS NULL) AS players_without_mapping
FROM Player;

-- Verify a known player mapping.
SELECT *
FROM Player
WHERE player_id = 'wangch01';




