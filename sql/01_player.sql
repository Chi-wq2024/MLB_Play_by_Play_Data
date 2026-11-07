USE mlb_project;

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
