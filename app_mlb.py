"""DSCI 551 MLB Analytics: nine topics (twelve SQL variants) and Game Viewer.

Place app_mlb.py and project_config.py in the project root, and place the
supplied query files under sql/verified/connector/. Each analysis reads the
verified SQL directly. Keep app_game_viewer.py and the MongoDB sample manifest
in their existing locations. No table creation, loading, or index changes occur.
Run: .venv-mlb/bin/python -m streamlit run app_mlb.py --server.port 8502
Dependencies: streamlit, pandas, mysql-connector-python, pymongo.
"""

from decimal import Decimal
from time import perf_counter
import re

import mysql.connector
import pandas as pd
import streamlit as st

from project_config import PROJECT_ROOT

VERIFIED_DIR = PROJECT_ROOT / "sql" / "verified"
YEARS = [2006, 2007, 2008, 2009, 2010, 2021, 2022, 2023, 2024, 2025]

QUERIES = {'Q1P': {'title': 'Player pitching by period',
         'question': 'How did a selected pitcher perform over the selected seasons?',
         'notes': 'Season totals from PlayerSeasonPitching. Innings use baseball notation: .1 and '
                  '.2 mean one and two outs. ERA = 27 × ER / outs; WHIP = 3 × (H + BB) / outs.',
         'source': 'Q01A_player_pitching.sql',
         'defaults': {'player_id': 'wangch01', 'start_year': 2006, 'end_year': 2010}},
 'Q1B': {'title': 'Player batting by period',
         'question': 'How did a selected batter perform over the selected seasons?',
         'notes': 'Season totals from PlayerSeasonBatting. Batting average = hits / at-bats. '
                  'Summed games are the source season/stint totals.',
         'source': 'Q01B_player_batting.sql',
         'defaults': {'player_id': 'judgeaa01', 'start_year': 2021, 'end_year': 2025}},
 'Q2': {'title': 'Pitcher vs. opposing teams',
        'question': 'Against which opposing teams did the selected pitcher perform best?',
        'notes': 'Game-level pitching records. Minimum pitching outs applies separately to each '
                 'opponent; 30 outs = 10 innings.',
        'source': 'Q02_opponent_pitching.sql',
        'defaults': {'player_id': 'wangch01',
                     'start_year': 2006,
                     'end_year': 2010,
                     'min_pitching_outs': 30}},
 'Q2B': {'title': 'Batter vs. opposing teams',
         'question': 'How did the selected batter perform against each opposing team?',
         'notes': 'Game-level batting records grouped by opposing team code. Games use '
                  'COUNT(DISTINCT game_id). The minimum PA applies to each opponent. AVG = total '
                  'hits / total at-bats; HR per 100 PA = 100 × HR / PA. Records for both teams in '
                  'one game are retained when applicable.',
         'source': 'Q02_opponent_batting.sql',
         'defaults': {'player_id': 'judgeaa01',
                      'start_year': 2021,
                      'end_year': 2025,
                      'min_pa': 20}},
 'Q3': {'title': 'Batter by ballpark',
        'question': 'How did the selected batter perform across ballparks?',
        'notes': 'Game-level batting records. The minimum plate-appearance threshold applies '
                 'separately to each ballpark. HR per 100 PA = 100 × HR / PA.',
        'source': 'Q03_ballpark_batting.sql',
        'defaults': {'player_id': 'judgeaa01', 'start_year': 2021, 'end_year': 2025, 'min_pa': 20}},
 'Q3P': {'title': 'Pitcher by ballpark',
         'question': 'How did the selected pitcher perform across ballparks?',
         'notes': 'Game-level pitching records grouped by ballpark. The minimum pitching outs '
                  'applies to each ballpark. ERA = 27 × total earned runs / total outs; WHIP = 3 × '
                  '(total hits allowed + total walks) / total outs. The comparison is descriptive '
                  'and does not establish a causal ballpark effect.',
         'source': 'Q03_ballpark_pitching.sql',
         'defaults': {'player_id': 'wangch01',
                      'start_year': 2006,
                      'end_year': 2010,
                      'min_pitching_outs': 30}},
 'Q4': {'title': 'Top batter–pitcher matchups',
        'question': 'Which batter–pitcher pairs faced each other most frequently?',
        'notes': 'Top 20 pairs by plate appearances after applying the minimum PA per pair. '
                 'Outcomes are aggregated from the stored Play indicator fields.',
        'source': 'Q04_matchup_ranking.sql',
        'defaults': {'start_year': 2021, 'end_year': 2025, 'min_matchup_pa': 10}},
 'Q5': {'title': 'Team performance by season',
        'question': 'How did the selected team perform across seasons?',
        'notes': 'Season totals from TeamSeason. Winning percentage = wins / (wins + losses), '
                 'excluding ties. Run differential = runs scored − runs allowed.',
        'source': 'Q05_team_season.sql',
        'defaults': {'team_id': 'NYA', 'start_year': 2021, 'end_year': 2025}},
 'Q6': {'title': 'Team head-to-head results',
        'question': 'Against which opposing teams did the selected team perform best?',
        'notes': 'GameTeam self-join: one selected-team record and one opponent record per game. '
                 'Games with missing scores are excluded. Winning percentage excludes ties.',
        'source': 'Q06_head_to_head.sql',
        'defaults': {'team_id': 'NYA', 'start_year': 2021, 'end_year': 2025, 'min_games': 5}},
 'Q7': {'title': 'Bullpen usage: extra innings',
        'question': 'Do teams use relief pitchers more heavily in extra-inning games?',
        'notes': 'One team-game is one team’s pitching staff in one game. Relief appearances count '
                 'is_starter = 0, including zero-out appearances. Average relief innings are '
                 'decimal outs / 3. Extra innings means actual > scheduled innings; shortened '
                 'games and unknown inning counts are excluded. Relief share = 100 × relief outs / '
                 'all recorded outs. This verified query reports team-games, not a separate game '
                 'count. Average relief outs, innings, appearances and relief percentage are '
                 'rounded to two decimals. This descriptive comparison does not establish '
                 'causation.',
        'source': 'Q07_bullpen_by_game_length.sql',
        'defaults': {'start_year': 2021, 'end_year': 2025}},
 'Q8': {'title': 'Offensive trends across periods',
        'question': 'How did offensive rates differ between 2006–2010 and 2021–2025?',
        'notes': 'The study periods are fixed. HR per 100 PA and K per 100 PA use plate '
                 'appearances; batting average uses at-bats. Stolen-base success = 100 × SB / (SB '
                 '+ CS). The Retrosheet sample excludes three tiebreakers in 2007, 2008 and 2009; '
                 'the saved acceptance checks found zero SB and CS for all six team records, so no '
                 'deduction from Lahman SB/CS totals is required for this sample.',
        'source': 'Q08_offensive_trends.sql',
        'defaults': {}},
 'Q9': {'title': 'Yearly starter / reliever usage',
        'question': 'How did the share of pitching outs recorded by relievers change by season?',
        'notes': 'The two periods are fixed by the supplied SQL: 2006–2010 and 2021–2025. Relief '
                 'share = 100 × relief outs / all recorded pitching outs. Intervening seasons are '
                 'outside this query.',
        'source': 'Q09_pitching_roles.sql',
        'defaults': {}}}


def parameterized_sql(qid):
    """Read the verified Connector/Python query without substituting values."""
    path = VERIFIED_DIR / "connector" / QUERIES[qid]["source"]
    sql = path.read_text(encoding="utf-8-sig")
    required = set(re.findall(r"%\((\w+)\)s", sql))
    if required != set(QUERIES[qid]["defaults"]):
        raise ValueError(f"Parameter definitions do not match the verified SQL: {path.name}")
    return sql


def validate_parameters(qid, values):
    required = set(QUERIES[qid]["defaults"])
    if set(values) != required:
        raise ValueError("The query parameters do not match the selected analysis.")
    clean = {}
    for name, value in values.items():
        if name in ("player_id", "team_id"):
            value = str(value).strip()
            if not value or len(value) > 64:
                raise ValueError("Enter a player/team ID between 1 and 64 characters.")
        else:
            if isinstance(value, bool) or not isinstance(value, int):
                raise ValueError(f"{name} must be an integer.")
            if name.endswith("year") and value not in YEARS:
                raise ValueError("Select one of the available project seasons.")
            if name.startswith("min_") and value < 1:
                raise ValueError("Minimum sample thresholds must be at least 1.")
        clean[name] = value
    if "start_year" in clean and clean["start_year"] > clean["end_year"]:
        raise ValueError("Start season must not be later than end season.")
    return clean



def workbench_sql(qid, values, sql_text=None):
    """Export this completed run using MySQL session variables."""
    values = validate_parameters(qid, values)
    sql_text = parameterized_sql(qid) if sql_text is None else sql_text
    query = re.sub(r"%\((\w+)\)s", r"@\1", sql_text)
    statements = ["USE mlb_project;", ""]
    for name, value in values.items():
        literal = (f"CONVERT(X'{value.encode('utf-8').hex()}' USING utf8mb4)"
                   if isinstance(value, str) else str(value))
        statements.append(f"SET @{name} = {literal};")
    statements.extend(["", f"-- {qid}: {QUERIES[qid]['title']}", query])
    return "\n".join(statements) + "\n"


def query_database(qid, values, user, password, sql_text=None):
    """Read one consistent database snapshot and close every connection."""
    values = validate_parameters(qid, values)
    sql_text = parameterized_sql(qid) if sql_text is None else sql_text
    connection = mysql.connector.connect(
        host="127.0.0.1", port=3306, database="mlb_project",
        user=user.strip() or "root", password=password, connection_timeout=5,
    )
    cursor = None
    try:
        connection.start_transaction(consistent_snapshot=True, readonly=True)
        cursor = connection.cursor(dictionary=True)
        started = perf_counter()
        cursor.execute(sql_text, values)
        rows = cursor.fetchall()
        elapsed = perf_counter() - started
        frame = pd.DataFrame(rows, columns=cursor.column_names)
        for name in frame.columns:
            if frame[name].map(lambda v: isinstance(v, Decimal)).any():
                frame[name] = frame[name].map(
                    lambda v: float(v) if isinstance(v, Decimal) else v
                )
        return frame, elapsed
    finally:
        try:
            if cursor is not None:
                cursor.close()
        finally:
            try:
                connection.rollback()
            finally:
                connection.close()


def draw_charts(qid, frame):
    """Plot database results; retain full query output in the table and CSV."""
    if qid == "Q2":
        st.write("ERA by opponent")
        st.bar_chart(frame.set_index("opponent_id")[["era"]])
    elif qid == "Q2B":
        st.write("Batting average by opponent")
        st.bar_chart(frame.set_index("opponent_id")[["batting_average"]])
    elif qid == "Q3":
        st.write("Batting average by ballpark")
        st.bar_chart(frame.set_index("ballpark_id")[["batting_average"]])
    elif qid == "Q3P":
        st.write("ERA by ballpark")
        st.bar_chart(frame.set_index("ballpark_id")[["era"]])
    elif qid == "Q4":
        chart = frame.assign(
            matchup=frame["batter_id"].astype(str) + " vs " + frame["pitcher_id"].astype(str)
        )
        st.write("Plate appearances for the top 20 matchup pairs")
        st.bar_chart(chart.set_index("matchup")[["plate_appearances"]])
    elif qid == "Q5":
        chart = frame.assign(season=frame["season_year"].astype(str)).set_index("season")
        st.write("Winning percentage by season")
        st.bar_chart(chart[["winning_percentage"]])
        st.write("Run differential by season")
        st.bar_chart(chart[["run_differential"]])
    elif qid == "Q6":
        st.write("Winning percentage by opponent (ties excluded)")
        st.bar_chart(frame.set_index("opponent_id")[["winning_percentage"]])
    elif qid == "Q7":
        st.metric("Team-games", f"{int(frame['team_games'].sum()):,}")
        chart = frame.set_index("game_category")
        left, right = st.columns(2)
        with left:
            st.write("Average relief innings per team-game (decimal)")
            st.bar_chart(chart[["avg_relief_innings_decimal"]])
        with right:
            st.write("Average relief appearances per team-game")
            st.bar_chart(chart[["avg_relief_appearances"]])
        st.write("Relief share of recorded pitching outs (%)")
        st.bar_chart(chart[["relief_outs_percentage"]])
    elif qid == "Q8":
        chart = frame.set_index("period")
        st.write("Home runs and strikeouts per 100 plate appearances")
        st.bar_chart(chart[["home_runs_per_100_pa", "strikeouts_per_100_pa"]])
        st.write("Batting average (hits / at-bats)")
        st.bar_chart(chart[["batting_average"]])
    elif qid == "Q9":
        chart = frame.assign(season=frame["season_year"].astype(str)).set_index("season")
        st.write("Relief share of recorded pitching outs by season (%)")
        st.bar_chart(chart[["relief_outs_percentage"]])


def render_query(qid):
    spec = QUERIES[qid]
    try:
        current_sql = parameterized_sql(qid)
    except (OSError, ValueError) as error:
        st.error(f"Could not load the verified query: {error}")
        return
    st.subheader(spec["title"])
    st.write(spec["question"])
    if qid in ("Q8", "Q9"):
        st.caption("Study periods: 2006–2010 and 2021–2025 (fixed by this query).")
    else:
        st.caption("Project seasons: 2006–2010 and 2021–2025. Results are read from MySQL.")
    if qid == "Q8":
        st.info(
            "Batting rates and game counts use Retrosheet game tables; stolen-base totals "
            "use Lahman season batting. The saved acceptance checks found zero SB and CS "
            "in the three excluded tiebreakers, so those games require no SB/CS deduction "
            "for this sample. The original source scopes remain different."
        )
    values = {}
    with st.form(f"form_{qid}"):
        defaults = spec["defaults"]
        for name, label in (("player_id", "Player ID"), ("team_id", "Team ID")):
            if name in defaults:
                values[name] = st.text_input(
                    label, value=defaults[name], key=f"{qid}_{name}",
                    help="Use the canonical database ID, as in your Workbench SQL.",
                )
        if "start_year" in defaults:
            first, second = st.columns(2)
            values["start_year"] = int(first.selectbox(
                "Start season", YEARS, index=YEARS.index(defaults["start_year"]),
                key=f"{qid}_start_year",
            ))
            values["end_year"] = int(second.selectbox(
                "End season", YEARS, index=YEARS.index(defaults["end_year"]),
                key=f"{qid}_end_year",
            ))
        labels = {
            "min_pitching_outs": ("Minimum pitching outs per ballpark (30 outs = 10 innings)"
                                  if qid == "Q3P" else
                                  "Minimum pitching outs per opponent (30 outs = 10 innings)"),
            "min_pa": ("Minimum plate appearances per opponent" if qid == "Q2B" else
                       "Minimum plate appearances per ballpark"),
            "min_matchup_pa": "Minimum plate appearances per batter–pitcher pair",
            "min_games": "Minimum games per opponent",
        }
        for name, label in labels.items():
            if name in defaults:
                values[name] = int(st.number_input(
                    label, min_value=1, value=defaults[name], step=1, key=f"{qid}_{name}",
                ))
        user = st.text_input("MySQL user", value="root", key=f"{qid}_user")
        password = st.text_input("MySQL password", type="password", key=f"{qid}_password")
        submitted = st.form_submit_button("Run analysis", type="primary")

    result_key = f"analysis_result_{qid}"
    previous = st.session_state.get(result_key)
    if previous is not None and previous.get("sql") != current_sql:
        st.session_state.pop(result_key, None)
        st.info("The query definition changed. Run the analysis again to refresh the result.")
    if submitted:
        st.session_state.pop(result_key, None)
        try:
            clean = validate_parameters(qid, values)
            with st.spinner("Querying MySQL..."):
                frame, elapsed = query_database(qid, clean, user, password, sql_text=current_sql)
            st.session_state[result_key] = {
                "values": clean, "frame": frame, "elapsed": elapsed, "sql": current_sql,
            }
        except (mysql.connector.Error, ValueError) as error:
            st.error(f"Analysis failed: {error}")
            return

    with st.expander("Metric definitions and data scope"):
        st.write(spec["notes"])

    result = st.session_state.get(result_key)
    if result is None:
        st.info("Choose the query parameters, enter your MySQL credentials, and click Run analysis.")
        return
    frame, used = result["frame"], result["values"]
    st.subheader("Results from the last completed run")
    if used:
        st.write("Parameters: " + ", ".join(f"{k} = {v}" for k, v in used.items()))
    else:
        st.write("Parameters: fixed study periods, 2006–2010 and 2021–2025.")
    if values != used:
        st.info("The current inputs differ from this result. Click Run analysis to apply them.")
    st.caption(
        f"Returned rows: {len(frame):,} | Query + fetch: {result['elapsed']:.3f} s "
        "(one run, excluding connection setup; not a controlled benchmark)."
    )
    if frame.empty:
        st.warning("No records match these parameters. Check the ID, years and sample threshold.")
    else:
        st.dataframe(frame, hide_index=True)
        draw_charts(qid, frame)

    exported_sql = workbench_sql(qid, used, sql_text=result["sql"])
    with st.expander("SQL for this completed run"):
        st.code(exported_sql, language="sql")
    st.download_button(
        "Download results CSV", frame.to_csv(index=False).encode("utf-8"),
        file_name=f"{qid.lower()}_results.csv", mime="text/csv", key=f"{qid}_csv",
    )
    st.download_button(
        "Download Workbench SQL", exported_sql, file_name=f"{qid.lower()}_executed.sql",
        mime="text/plain", key=f"{qid}_sql",
    )


def render_player():
    st.title("Player Analysis")
    choices = ["Q1P", "Q1B", "Q2", "Q2B", "Q3", "Q3P", "Q4"]
    qid = st.selectbox(
        "Analysis", choices, format_func=lambda q: f"{q}: {QUERIES[q]['title']}",
        key="player_analysis_choice",
    )
    render_query(qid)


def render_team():
    st.title("Team Analysis")
    qid = st.selectbox(
        "Analysis", ["Q5", "Q6", "Q7"], index=2,
        format_func=lambda q: f"{q}: {QUERIES[q]['title']}", key="team_analysis_choice",
    )
    render_query(qid)


def render_history():
    st.title("Historical Comparison")
    qid = st.selectbox(
        "Analysis", ["Q8", "Q9"], format_func=lambda q: f"{q}: {QUERIES[q]['title']}",
        key="history_analysis_choice",
    )
    render_query(qid)


def render_viewer():
    # Load the existing, independently verified viewer only when it is requested.
    import app_game_viewer
    app_game_viewer.main()


def main():
    st.set_page_config(page_title="MLB Analytics", page_icon="⚾", layout="wide")
    page = st.navigation([
        st.Page(render_player, title="Player Analysis", default=True),
        st.Page(render_team, title="Team Analysis", url_path="team-analysis"),
        st.Page(render_history, title="Historical Comparison", url_path="historical-comparison"),
        st.Page(render_viewer, title="Game Viewer", url_path="game-viewer"),
    ])
    page.run()


if __name__ == "__main__":
    main()
