"""Check source locations or processed headers without loading tables or full CSVs."""
import argparse
import csv
import json
from pathlib import Path
import sys

from project_config import PROJECT_ROOT, PROCESSED_DIR, source_file, play_sources

RAW_HEADERS = {
    "people": {"playerID", "retroID", "nameFirst", "nameLast"},
    "allplayers": {"id", "season", "first", "last"},
    "batting_lahman": {"playerID", "yearID", "teamID", "stint", "AB", "H"},
    "pitching_lahman": {"playerID", "yearID", "teamID", "stint", "IPouts"},
    "teams": {"teamID", "yearID", "franchID", "teamIDretro", "name"},
    "gameinfo": {"gid", "date", "season", "gametype", "site", "hometeam", "visteam", "innings"},
    "teamstats": {"gid", "team", "stattype", "inn1", "inn28"},
    "batting_retro": {"gid", "id", "team", "date", "gametype", "b_pa", "b_ab"},
    "pitching_retro": {"gid", "id", "team", "date", "gametype", "p_ipouts", "p_gs"},
    "parks": {"parkkey", "parkname", "city", "state", "country"},
}

PROCESSED_HEADERS = {
    "Player.csv": {"player_id", "retro_player_id"},
    "TeamCodeMapping.csv": {"lahman_team_id", "retro_team_id", "franchise_id"},
    "Team.csv": {"team_id", "team_name", "franchise_id"},
    "Ballpark.csv": {"ballpark_id", "ballpark_name", "city", "state", "country"},
    "Game.csv": {"game_id", "game_date", "season_year", "ballpark_id", "scheduled_innings", "actual_innings"},
    "GameTeam.csv": {"game_id", "team_id", "home_away", "runs", "hits", "errors"},
    "TeamSeason.csv": {"team_id", "season_year", "team_name", "wins", "losses"},
    "PlayerSeasonBatting.csv": {"player_id", "team_id", "season_year", "stint", "at_bats"},
    "PlayerSeasonPitching.csv": {"player_id", "team_id", "season_year", "stint", "innings_outs"},
}
for period in ("2006_2010", "2021_2025"):
    PROCESSED_HEADERS[f"Play_{period}.csv"] = {"game_id", "event_no", "batter_id", "pitcher_id", "is_home_run"}
    PROCESSED_HEADERS[f"PlayerGameBatting_{period}.csv"] = {"game_id", "player_id", "team_id", "plate_appearances"}
    PROCESSED_HEADERS[f"PlayerGamePitching_{period}.csv"] = {"game_id", "player_id", "team_id", "is_starter", "outs_recorded"}


def inspect(path, required):
    with Path(path).open(encoding="utf-8-sig", newline="") as handle:
        header = next(csv.reader(handle), [])
    missing = required - set(header)
    if missing:
        raise ValueError(f"Missing columns {sorted(missing)} in {path}")


def check(mode):
    results = []
    if mode == "raw":
        jobs = [(name, lambda name=name: source_file(name), columns)
                for name, columns in RAW_HEADERS.items()]
    else:
        jobs = [(name, lambda name=name: PROCESSED_DIR/name, columns)
                for name, columns in PROCESSED_HEADERS.items()]
    for name, resolve, columns in jobs:
        try:
            path = resolve()
            inspect(path, columns)
            results.append({"name": name, "ok": True, "path": str(path)})
        except (OSError, ValueError, KeyError) as error:
            results.append({"name": name, "ok": False, "error": str(error)})
    if mode == "raw":
        try:
            paths = play_sources()
            for path in paths:
                inspect(path, {"gid", "pn", "date", "gametype", "batter", "pitcher", "pa", "ab"})
            results.append({"name": "plays", "ok": True, "paths": list(map(str, paths))})
        except (OSError, ValueError, KeyError) as error:
            results.append({"name": "plays", "ok": False, "error": str(error)})
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mode", choices=["raw", "processed"], default="raw")
    parser.add_argument("--json", type=Path, help="Optional output report path")
    args = parser.parse_args()
    results = check(args.mode)
    print("Project:", PROJECT_ROOT)
    for item in results:
        print(("OK   " if item["ok"] else "FAIL ") + item["name"])
        print("     " + item.get("path", item.get("error", str(item.get("paths", "")))))
    passed = all(item["ok"] for item in results)
    print("All checks passed:", passed)
    print("This checks file presence and selected headers, not row-level data correctness.")
    if args.json:
        args.json.write_text(json.dumps(results, indent=2, ensure_ascii=False)+"\n", encoding="utf-8")
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
