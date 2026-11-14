USE mlb_project;

-- Team.csv: 32 source team codes representing 30 franchises.
CREATE TABLE IF NOT EXISTS Team (
    team_id VARCHAR(10) NOT NULL,
    team_name VARCHAR(100) NOT NULL,
    franchise_id VARCHAR(10) NULL,
    PRIMARY KEY (team_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 
COLLATE=utf8mb4_0900_ai_ci;