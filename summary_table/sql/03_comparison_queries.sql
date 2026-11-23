-- Equivalent workloads used by benchmark_summary.py.
USE mlb_project;

-- all_player_seasons / raw
SELECT b.player_id, g.season_year, COUNT(DISTINCT b.game_id) AS games, SUM(b.`plate_appearances`) AS `plate_appearances`, SUM(b.`at_bats`) AS `at_bats`, SUM(b.`runs`) AS `runs`, SUM(b.`hits`) AS `hits`, SUM(b.`doubles`) AS `doubles`, SUM(b.`triples`) AS `triples`, SUM(b.`home_runs`) AS `home_runs`, SUM(b.`walks`) AS `walks`, SUM(b.`strikeouts`) AS `strikeouts`, SUM(b.`hit_by_pitch`) AS `hit_by_pitch`, SUM(b.`sacrifice_flies`) AS `sacrifice_flies` FROM PlayerGameBatting b JOIN Game g ON b.game_id=g.game_id WHERE (g.season_year BETWEEN 2006 AND 2010 OR g.season_year BETWEEN 2021 AND 2025) AND g.game_type='regular' GROUP BY b.player_id, g.season_year ORDER BY player_id, season_year;

-- all_player_seasons / summary
SELECT `player_id`, `season_year`, `games`, `plate_appearances`, `at_bats`, `runs`, `hits`, `doubles`, `triples`, `home_runs`, `walks`, `strikeouts`, `hit_by_pitch`, `sacrifice_flies` FROM `PlayerSeasonBattingSummary` ORDER BY player_id, season_year;

-- season_2025_hr_leaders / raw
SELECT b.player_id, g.season_year, SUM(b.at_bats) AS at_bats, SUM(b.hits) AS hits, SUM(b.home_runs) AS home_runs, ROUND(SUM(b.hits)/NULLIF(SUM(b.at_bats),0),4) AS batting_average FROM PlayerGameBatting b JOIN Game g ON b.game_id=g.game_id WHERE g.season_year=2025 AND g.game_type='regular' GROUP BY b.player_id,g.season_year HAVING SUM(b.at_bats)>=300 ORDER BY home_runs DESC,hits DESC,b.player_id LIMIT 20;

-- season_2025_hr_leaders / summary
SELECT player_id, season_year, at_bats, hits, home_runs, ROUND(hits/NULLIF(at_bats,0),4) AS batting_average FROM `PlayerSeasonBattingSummary` WHERE season_year=2025 AND at_bats>=300 ORDER BY home_runs DESC, hits DESC, player_id LIMIT 20;

-- one_player_history / raw
SELECT b.player_id, g.season_year, COUNT(DISTINCT b.game_id) AS games, SUM(b.`plate_appearances`) AS `plate_appearances`, SUM(b.`at_bats`) AS `at_bats`, SUM(b.`runs`) AS `runs`, SUM(b.`hits`) AS `hits`, SUM(b.`doubles`) AS `doubles`, SUM(b.`triples`) AS `triples`, SUM(b.`home_runs`) AS `home_runs`, SUM(b.`walks`) AS `walks`, SUM(b.`strikeouts`) AS `strikeouts`, SUM(b.`hit_by_pitch`) AS `hit_by_pitch`, SUM(b.`sacrifice_flies`) AS `sacrifice_flies` FROM PlayerGameBatting b JOIN Game g ON b.game_id=g.game_id WHERE b.player_id='cabremi01' AND (g.season_year BETWEEN 2006 AND 2010 OR g.season_year BETWEEN 2021 AND 2025) AND g.game_type='regular' GROUP BY b.player_id, g.season_year ORDER BY season_year;

-- one_player_history / summary
SELECT `player_id`, `season_year`, `games`, `plate_appearances`, `at_bats`, `runs`, `hits`, `doubles`, `triples`, `home_runs`, `walks`, `strikeouts`, `hit_by_pitch`, `sacrifice_flies` FROM `PlayerSeasonBattingSummary` WHERE player_id='cabremi01' ORDER BY season_year;
