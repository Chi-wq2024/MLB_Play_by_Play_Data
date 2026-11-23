"""Read-only Game Viewer for the DSCI 551 MLB project.

Place this file beside README.md and data/ in MLB_Play_by_Play_Data.
Run: .venv-mlb/bin/python -m streamlit run app_game_viewer.py --server.port 8502
Dependencies: streamlit, pandas, mysql-connector-python, pymongo.
"""

from datetime import date, datetime
from pathlib import Path

import mysql.connector
import pandas as pd
from pymongo import MongoClient
from pymongo.errors import PyMongoError
import streamlit as st


PROJECT_DIR = Path(__file__).resolve().parent
MANIFEST_PATH = PROJECT_DIR / "data" / "mongodb" / "game_sample_manifest.csv"


def normalize_dates(value):
    """Use the same date representation as mongodb_game_demo.ipynb."""
    if isinstance(value, (date, datetime)):
        return value.isoformat()
    if isinstance(value, dict):
        return {key: normalize_dates(item) for key, item in value.items()}
    if isinstance(value, list):
        return [normalize_dates(item) for item in value]
    return value


def validate_document(document, game_id):
    """Reject missing or incomplete sample documents before displaying them."""
    if document is None:
        raise ValueError(f"Game {game_id} was not found in the selected database.")
    if document.get("_id") != game_id:
        raise ValueError("The returned game ID does not match the selection.")
    if not {"game", "teams", "plays"}.issubset(document):
        raise ValueError("The game document is missing required sections.")
    teams = document["teams"]
    if len(teams) != 2 or {team["home_away"] for team in teams} != {"H", "V"}:
        raise ValueError("Expected one home team and one visiting team.")
    if not document["plays"]:
        raise ValueError("The selected sample has no play records.")
    events = [play["event_no"] for play in document["plays"]]
    if events != sorted(events) or len(events) != len(set(events)):
        raise ValueError("Play event numbers must be unique and in ascending order.")


def load_mysql_game(game_id, password, user="root"):
    """Read related MySQL rows in one snapshot and build the sample document."""
    connection = mysql.connector.connect(
        host="127.0.0.1",
        port=3306,
        user=user,
        password=password,
        database="mlb_project",
        connection_timeout=5,
    )
    cursor = None
    try:
        connection.start_transaction(consistent_snapshot=True, readonly=True)
        cursor = connection.cursor(dictionary=True)
        cursor.execute("""
            SELECT g.*, b.ballpark_name, b.city, b.state, b.country
            FROM Game AS g
            LEFT JOIN Ballpark AS b ON g.ballpark_id = b.ballpark_id
            WHERE g.game_id = %s
        """, (game_id,))
        game = cursor.fetchone()
        if game is None:
            raise ValueError(f"Game {game_id} was not found in MySQL.")

        cursor.execute("""
            SELECT gt.*, t.team_name
            FROM GameTeam AS gt
            JOIN Team AS t ON gt.team_id = t.team_id
            WHERE gt.game_id = %s
            ORDER BY gt.home_away, gt.team_id
        """, (game_id,))
        teams = cursor.fetchall()

        cursor.execute("""
            SELECT * FROM Play
            WHERE game_id = %s
            ORDER BY event_no
        """, (game_id,))
        document = normalize_dates({
            "_id": game_id,
            "game": game,
            "teams": teams,
            "plays": cursor.fetchall(),
        })
        validate_document(document, game_id)
        return document
    finally:
        try:
            if cursor is not None:
                cursor.close()
        finally:
            try:
                connection.rollback()
            finally:
                connection.close()


@st.cache_resource
def get_mongo_client():
    """Reuse the MongoDB client across Streamlit reruns."""
    return MongoClient(
        "mongodb://127.0.0.1:27017/",
        serverSelectionTimeoutMS=5000,
    )


def load_mongo_game(game_id):
    """Read the stored document without changing the MongoDB collection."""
    document = get_mongo_client()["mlb_project"]["games"].find_one({"_id": game_id})
    validate_document(document, game_id)
    return document


def compare_documents(mysql_document, mongo_document):
    """Compare values and list order, including every stored play field."""
    return [
        {"section": key, "matches": mysql_document.get(key) == mongo_document.get(key)}
        for key in ("_id", "game", "teams", "plays")
    ]


def render_game(document):
    """Display the same layout for either database source."""
    game = document["game"]
    teams = {team["home_away"]: team for team in document["teams"]}
    st.subheader(document["_id"])
    st.caption(
        f"Date: {game['game_date']} | "
        f"Ballpark: {game.get('ballpark_name') or 'Unknown'} | "
        f"Innings: {game.get('actual_innings')} "
        f"(scheduled: {game.get('scheduled_innings')})"
    )
    away_column, home_column = st.columns(2)
    for column, role, label in (
        (away_column, "V", "Away"),
        (home_column, "H", "Home"),
    ):
        team = teams[role]
        runs = team.get("runs")
        column.metric(
            f"{label}: {team.get('team_name', team['team_id'])} ({team['team_id']})",
            "Unknown" if runs is None else str(runs),
        )
    st.caption("Ballpark and team names are source reference labels.")
    st.write("Team records")
    st.dataframe(pd.DataFrame(document["teams"]), hide_index=True)
    st.write(f"Play records: {len(document['plays'])}")
    st.dataframe(pd.DataFrame(document["plays"]), hide_index=True)
    with st.expander("Game metadata"):
        st.json(game)


def main():
    st.set_page_config(page_title="MLB Game Viewer", page_icon="⚾", layout="wide")
    st.title("MLB Game Viewer")
    st.caption("Browse the fixed game sample and compare MySQL with MongoDB.")

    if not MANIFEST_PATH.is_file():
        st.error(f"Sample manifest not found: {MANIFEST_PATH}")
        st.info("Place this app in the project root beside README.md and data/.")
        return
    try:
        manifest = pd.read_csv(MANIFEST_PATH, dtype={"game_id": str})
        required = {"game_id", "game_date", "season_year", "game_category"}
        if manifest.empty or not required.issubset(manifest.columns):
            raise ValueError("The sample manifest is empty or missing required columns.")
        if manifest["game_id"].isna().any() or not manifest["game_id"].is_unique:
            raise ValueError("The sample manifest contains missing or duplicate game IDs.")
    except (ValueError, OSError) as error:
        st.error(str(error))
        return

    year = st.sidebar.selectbox("Season", sorted(manifest["season_year"].unique()))
    year_games = manifest[manifest["season_year"] == year]
    category = st.sidebar.selectbox("Game category", sorted(year_games["game_category"].unique()))
    candidates = year_games[year_games["game_category"] == category]
    labels = {
        row.game_id: f"{row.game_id} | {row.game_date}"
        for row in candidates.itertuples(index=False)
    }
    game_id = st.sidebar.selectbox("Game", list(labels), format_func=labels.get)
    mode = st.sidebar.radio("Source", ["MongoDB", "MySQL", "Compare both"])

    # Passwords are entered at runtime and are not written to project files.
    user, password = "root", ""
    if mode != "MongoDB":
        user = st.sidebar.text_input("MySQL user", value="root")
        password = st.sidebar.text_input("MySQL password", type="password")

    st.write(f"Fixed sample: **{len(manifest)} games**")
    st.caption("Each selection reads the database again when you click Load game.")
    if not st.sidebar.button("Load game", type="primary"):
        st.info("Choose a season, game category, game, and source, then click Load game.")
        return

    try:
        with st.spinner("Loading game..."):
            if mode == "MongoDB":
                render_game(load_mongo_game(game_id))
            elif mode == "MySQL":
                render_game(load_mysql_game(game_id, password, user))
            else:
                mysql_document = load_mysql_game(game_id, password, user)
                mongo_document = load_mongo_game(game_id)
                checks = compare_documents(mysql_document, mongo_document)
                if mysql_document == mongo_document:
                    st.success("Document comparison: PASSED (including play order)")
                else:
                    st.error("Document comparison: FAILED. Review the section checks below.")
                st.dataframe(pd.DataFrame(checks), hide_index=True)
                mysql_tab, mongo_tab = st.tabs(["MySQL", "MongoDB"])
                with mysql_tab:
                    render_game(mysql_document)
                with mongo_tab:
                    render_game(mongo_document)
    except (mysql.connector.Error, PyMongoError, ValueError, KeyError, TypeError) as error:
        st.error(f"Could not load the game: {error}")
        st.info("Check the selected database service, credentials, and sample data.")


if __name__ == "__main__":
    main()
