USE mlb_project;

-- GameTeam.csv: one home and one visiting record per complete game.
-- The unique key enforces at most one of each; verify exactly two after loading.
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