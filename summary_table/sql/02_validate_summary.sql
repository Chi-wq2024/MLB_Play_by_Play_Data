-- All three problem_rows values must be 0. NULL values are compared using <=>.
USE mlb_project;

WITH expected AS (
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
GROUP BY b.player_id, g.season_year
)
SELECT 'missing_summary_rows' AS check_name, COUNT(*) AS problem_rows
FROM expected e LEFT JOIN `PlayerSeasonBattingSummary` s ON s.player_id = e.player_id AND s.season_year = e.season_year
WHERE s.player_id IS NULL
UNION ALL
SELECT 'extra_summary_rows', COUNT(*)
FROM `PlayerSeasonBattingSummary` s LEFT JOIN expected e ON s.player_id = e.player_id AND s.season_year = e.season_year
WHERE e.player_id IS NULL
UNION ALL
SELECT 'different_statistic_rows', COUNT(*)
FROM expected e JOIN `PlayerSeasonBattingSummary` s ON s.player_id = e.player_id AND s.season_year = e.season_year
WHERE NOT ((s.`games` <=> e.`games`) AND (s.`plate_appearances` <=> e.`plate_appearances`) AND (s.`at_bats` <=> e.`at_bats`) AND (s.`runs` <=> e.`runs`) AND (s.`hits` <=> e.`hits`) AND (s.`doubles` <=> e.`doubles`) AND (s.`triples` <=> e.`triples`) AND (s.`home_runs` <=> e.`home_runs`) AND (s.`walks` <=> e.`walks`) AND (s.`strikeouts` <=> e.`strikeouts`) AND (s.`hit_by_pitch` <=> e.`hit_by_pitch`) AND (s.`sacrifice_flies` <=> e.`sacrifice_flies`));

SELECT COUNT(*) AS summary_rows, COUNT(DISTINCT season_year) AS season_count FROM `PlayerSeasonBattingSummary`;
