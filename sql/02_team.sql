USE mlb_project;

-- Store team identifiers for the selected comparison seasons.
CREATE TABLE Team (
    team_id VARCHAR(20) NOT NULL,
    retro_team_id VARCHAR(20) NOT NULL,
    franchise_id VARCHAR(20) NOT NULL,

    PRIMARY KEY (team_id),
    CONSTRAINT uq_team_retro_id UNIQUE (retro_team_id)
);


-- Show franchises represented by multiple team codes.
SELECT
    franchise_id,
    GROUP_CONCAT(team_id ORDER BY team_id) AS team_codes,
    COUNT(*) AS team_code_count
FROM Team
GROUP BY franchise_id
HAVING COUNT(*) > 1;