"""Shared file locations and runtime database settings for the ETL notebooks."""
from getpass import getpass
import json
import os
from pathlib import Path

PROJECT_ROOT = Path(os.environ.get("MLB_PROJECT_ROOT", Path(__file__).resolve().parent)).expanduser().resolve()
RAW_DIR = PROJECT_ROOT / "Raw data"
PROCESSED_DIR = PROJECT_ROOT / "data" / "processed"
INTERMEDIATE_DIR = PROJECT_ROOT / "data" / "intermediate"
MONGODB_DIR = PROJECT_ROOT / "data" / "mongodb"
STUDY_YEARS = [*range(2006, 2011), *range(2021, 2026)]
STUDY_YEAR_STRINGS = [str(year) for year in STUDY_YEARS]
PERIODS = [(2006, 2010), (2021, 2025)]
GAME_TYPE = "regular"

MYSQL_HOST = os.environ.get("MLB_MYSQL_HOST", "127.0.0.1")
MYSQL_PORT = int(os.environ.get("MLB_MYSQL_PORT", "3306"))
MYSQL_USER = os.environ.get("MLB_MYSQL_USER", "root")
MYSQL_DATABASE = os.environ.get("MLB_MYSQL_DATABASE", "mlb_project")
MONGO_URI = os.environ.get("MLB_MONGO_URI", "mongodb://127.0.0.1:27017/")
MONGO_DATABASE = os.environ.get("MLB_MONGO_DATABASE", "mlb_project")
MONGO_COLLECTION = "games"


def _settings():
    path = PROJECT_ROOT / "project_paths.json"
    return json.loads(path.read_text(encoding="utf-8"))


def _normalized_name(name):
    for dash in "‐‑‒–—−":
        name = name.replace(dash, "-")
    return name.casefold()


def _resolve_source(value, key):
    path = Path(value).expanduser()
    if not path.is_absolute():
        path = PROJECT_ROOT / path
    if path.is_file():
        return path.resolve()
    # Accommodate a single case/dash variant of the same basename.
    # Never substitute another data source or select among ambiguous copies.
    matches = sorted(p for p in RAW_DIR.rglob("*")
                     if p.is_file() and _normalized_name(p.name) == _normalized_name(path.name))
    if len(matches) == 1:
        print(f"Resolved {key}: {matches[0]}")
        return matches[0].resolve()
    if len(matches) > 1:
        raise FileNotFoundError(f"Ambiguous source {key}; set its exact path in project_paths.json: {matches}")
    raise FileNotFoundError(
        f"Missing source '{key}': {path}. Obtain the original source or set its real path "
        "in project_paths.json. Processed CSVs are not substituted for missing raw sources."
    )


def source_file(key):
    value = _settings()[key]
    if not isinstance(value, str):
        raise ValueError(f"{key} must name one source file.")
    return _resolve_source(value, key)


def play_sources():
    values = _settings()["plays"]
    if isinstance(values, str):
        values = [values]
    if not values:
        raise ValueError("Configure at least one Play input.")
    paths = [_resolve_source(value, "plays") for value in values]
    if len(paths) != len(set(paths)):
        raise ValueError("Duplicate Play input paths; each source must be read once.")
    # Prevent accidentally combining the full plays.csv with yearly copies.
    if len(paths) > 1 and any(_normalized_name(p.name) == "plays.csv" for p in paths):
        raise ValueError("Use yearly files OR the consolidated plays.csv, not both.")
    return paths


def connect_mysql(*, autocommit=False, **options):
    import mysql.connector
    password = os.environ.get("MLB_MYSQL_PASSWORD")
    if password is None:
        password = getpass(f"MySQL password for {MYSQL_USER}@{MYSQL_HOST}/{MYSQL_DATABASE}: ")
    return mysql.connector.connect(
        host=MYSQL_HOST, port=MYSQL_PORT, user=MYSQL_USER, password=password,
        database=MYSQL_DATABASE, charset="utf8mb4", autocommit=autocommit,
        **options,
    )
