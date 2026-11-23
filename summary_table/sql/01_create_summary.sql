-- Derived table for the full study scope; run after the 11 base tables are loaded.
-- Run CREATE only if the table is absent, and INSERT only when it is empty.
-- This table is a snapshot. It does not refresh automatically.
USE mlb_project;

CREATE TABLE `PlayerSeasonBattingSummary` (
    player_id VARCHAR(20) NOT NULL,
    season_year SMALLINT UNSIGNED NOT NULL,
    games SMALLINT UNSIGNED NOT NULL,
    `plate_appearances` INT UNSIGNED NULL,
    `at_bats` INT UNSIGNED NULL,
    `runs` INT UNSIGNED NULL,
    `hits` INT UNSIGNED NULL,
    `doubles` INT UNSIGNED NULL,
    `triples` INT UNSIGNED NULL,
    `home_runs` INT UNSIGNED NULL,
    `walks` INT UNSIGNED NULL,
    `strikeouts` INT UNSIGNED NULL,
    `hit_by_pitch` INT UNSIGNED NULL,
    `sacrifice_flies` INT UNSIGNED NULL,
    PRIMARY KEY (player_id, season_year),
    CONSTRAINT fk_batting_summary_player FOREIGN KEY (player_id) REFERENCES Player (player_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

START TRANSACTION;
INSERT INTO `PlayerSeasonBattingSummary` (`player_id`, `season_year`, `games`, `plate_appearances`, `at_bats`, `runs`, `hits`, `doubles`, `triples`, `home_runs`, `walks`, `strikeouts`, `hit_by_pitch`, `sacrifice_flies`)
SELECT b.player_id, g.season_year,
       COUNT(DISTINCT b.game_id) AS games,
       SUM(b.`plate_appearances`) AS `plate_appearances`,
       SUM(b.`at_bats`) AS `at_bats`,
       SUM(b.`runs`) AS `runs`,
       SUM(b.`hits`) AS `hits`,
       SUM(b.`doubles`) AS `doubles`,
       SUM(b.`triples`) AS `triples`,
       SUM(b.`home_runs`) AS `home_runs`,
       SUM(b.`walks`) AS `walks`,
       SUM(b.`strikeouts`) AS `strikeouts`,
       SUM(b.`hit_by_pitch`) AS `hit_by_pitch`,
       SUM(b.`sacrifice_flies`) AS `sacrifice_flies`
FROM `PlayerGameBatting` b
JOIN `Game` g ON g.game_id = b.game_id
WHERE (g.season_year BETWEEN 2006 AND 2010 OR g.season_year BETWEEN 2021 AND 2025) AND g.game_type = 'regular'
GROUP BY b.player_id, g.season_year;
COMMIT;
