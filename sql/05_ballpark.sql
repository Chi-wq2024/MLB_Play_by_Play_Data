USE mlb_project;

-- Ballpark.csv: reference names are not historical naming records.
CREATE TABLE IF NOT EXISTS Ballpark (
    ballpark_id VARCHAR(10) NOT NULL,
    ballpark_name VARCHAR(150) NOT NULL,
    city VARCHAR(100) NULL,
    state VARCHAR(50) NULL,
    country VARCHAR(50) NULL,
    PRIMARY KEY (ballpark_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;


USE mlb_project;

SELECT COUNT(*) AS ballpark_rows
FROM Ballpark;

SELECT *
FROM Ballpark
LIMIT 5;