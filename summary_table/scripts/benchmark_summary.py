"""Measure equivalent queries, summary construction, and InnoDB space estimates."""
import argparse
import os
import csv
import json
import platform
import statistics
import sys
import time
import uuid
from datetime import datetime, timezone
from decimal import Decimal
from getpass import getpass
from pathlib import Path

STATS = 'plate_appearances at_bats runs hits doubles triples home_runs walks strikeouts hit_by_pitch sacrifice_flies'.split()
COLUMNS = ['player_id', 'season_year', 'games', *STATS]
SUMMARY = 'PlayerSeasonBattingSummary'
SCOPE = "(g.season_year BETWEEN 2006 AND 2010 OR g.season_year BETWEEN 2021 AND 2025) AND g.game_type='regular'"
AGGREGATE = ("SELECT b.player_id, g.season_year, COUNT(DISTINCT b.game_id) AS games, "
             + ', '.join(f'SUM(b.`{c}`) AS `{c}`' for c in STATS)
             + f' FROM PlayerGameBatting b JOIN Game g ON b.game_id=g.game_id WHERE {SCOPE}'
             + ' GROUP BY b.player_id, g.season_year')


def execute(cursor, sql, params=()):
    started = time.perf_counter_ns()
    cursor.execute(sql, params)
    rows = cursor.fetchall() if cursor.with_rows else []
    return rows, (time.perf_counter_ns() - started) / 1_000_000


def csv_file(path, rows):
    if rows:
        with path.open('w', newline='', encoding='utf-8') as stream:
            writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
            writer.writeheader()
            writer.writerows(rows)


def run(project, output, password, repetitions=7, warmups=2, builds=3):
    import mysql.connector
    output.mkdir(parents=True, exist_ok=True)
    options = dict(host=os.getenv('MLB_DB_HOST', '127.0.0.1'),
                   port=int(os.getenv('MLB_DB_PORT', '3306')),
                   user=os.getenv('MLB_DB_USER', 'root'))
    options.update(database='mlb_project', password=password, autocommit=False, charset='utf8mb4')
    connection = mysql.connector.connect(**options)
    options.pop('password', None)
    owned_tables = set()
    report = {'completed_at_utc': None, 'methods': {
        'repetitions_per_variant': repetitions, 'warmup_rounds': warmups,
        'order': 'Alternating raw/summary order each repetition',
        'timing': 'Client wall time: execute plus fetchall, milliseconds; connection excluded',
        'cache': 'Warm repeated runs; no buffer-pool or OS cache flush; first observed timings are not cold-cache timings',
        'source_data': 'Fixed scope 2006-2010 and 2021-2025 regular games',
        'build': 'Fresh ordinary scratch tables with same columns, indexes and player FK; CREATE plus INSERT SELECT and COMMIT; analyze/validation/drop excluded',
        'space': 'InnoDB allocated clustered and secondary index estimates, not exact filesystem bytes; source tables are retained',
    }}
    try:
        with connection.cursor() as cursor:
            cursor.execute('SELECT DATABASE(), VERSION(), @@innodb_buffer_pool_size, @@innodb_page_size')
            db, version, buffer_size, page_size = cursor.fetchone()
            if db != 'mlb_project':
                raise ValueError('Unexpected database')
            report['environment'] = {'database': db, 'mysql': version, 'python': platform.python_version(),
                                     'connector': mysql.connector.__version__, 'platform': platform.platform(),
                                     'buffer_pool_bytes': buffer_size, 'page_size_bytes': page_size}
            cursor.execute(f'SELECT COUNT(*), COUNT(DISTINCT b.game_id), COUNT(DISTINCT b.player_id,g.season_year) FROM PlayerGameBatting b JOIN Game g ON b.game_id=g.game_id WHERE {SCOPE}')
            report['source_counts'] = dict(zip(['batting_rows','games','player_seasons'], cursor.fetchone()))
            if report['source_counts'] != {'batting_rows':703387,'games':24293,'player_seasons':13710}:
                raise ValueError('Source scope changed')

            full_raw = AGGREGATE + ' ORDER BY player_id, season_year'
            full_summary = 'SELECT ' + ', '.join(f'`{c}`' for c in COLUMNS) + f' FROM `{SUMMARY}` ORDER BY player_id, season_year'
            expected_full, first_raw = execute(cursor, full_raw)
            actual_full, first_summary = execute(cursor, full_summary)
            if expected_full != actual_full or len(actual_full) != 13710:
                raise ValueError('Full summary equivalence failed')
            report['full_equivalence'] = {'rows':len(actual_full), 'all_14_columns_equal':True}
            cursor.execute(f'SELECT player_id FROM `{SUMMARY}` GROUP BY player_id ORDER BY SUM(at_bats) DESC, player_id LIMIT 1')
            player = cursor.fetchone()[0]
            workloads = {
                'all_player_seasons': (full_raw, full_summary, ()),
                'season_2025_hr_leaders': (
                    "SELECT b.player_id, g.season_year, SUM(b.at_bats) AS at_bats, SUM(b.hits) AS hits, SUM(b.home_runs) AS home_runs, ROUND(SUM(b.hits)/NULLIF(SUM(b.at_bats),0),4) AS batting_average FROM PlayerGameBatting b JOIN Game g ON b.game_id=g.game_id WHERE g.season_year=2025 AND g.game_type='regular' GROUP BY b.player_id,g.season_year HAVING SUM(b.at_bats)>=300 ORDER BY home_runs DESC,hits DESC,b.player_id LIMIT 20",
                    f'SELECT player_id, season_year, at_bats, hits, home_runs, ROUND(hits/NULLIF(at_bats,0),4) AS batting_average FROM `{SUMMARY}` WHERE season_year=2025 AND at_bats>=300 ORDER BY home_runs DESC, hits DESC, player_id LIMIT 20', ()),
                'one_player_history': (
                    AGGREGATE.replace('WHERE '+SCOPE, 'WHERE b.player_id=%s AND '+SCOPE) + ' ORDER BY season_year',
                    f'SELECT '+', '.join(f'`{c}`' for c in COLUMNS)+f' FROM `{SUMMARY}` WHERE player_id=%s ORDER BY season_year', (player,)),
            }
            report['player_history_parameter'] = player
            queries = {}
            runs = []
            summaries = []
            plans = {}
            for name, (raw_sql, summary_sql, params) in workloads.items():
                queries[name] = {'raw':raw_sql,'summary':summary_sql,'params':list(params)}
                reference, initial_raw = execute(cursor, raw_sql, params)
                candidate, initial_summary = execute(cursor, summary_sql, params)
                if reference != candidate:
                    raise ValueError(f'Workload outputs differ: {name}')
                for _ in range(warmups):
                    execute(cursor,raw_sql,params)
                    execute(cursor,summary_sql,params)
                values = {'raw':[], 'summary':[]}
                for trial in range(repetitions):
                    order = ['raw','summary'] if trial % 2 == 0 else ['summary','raw']
                    for position, variant in enumerate(order):
                        rows, elapsed = execute(cursor, raw_sql if variant=='raw' else summary_sql, params)
                        if rows != reference:
                            raise ValueError(f'Output changed during measurement: {name}')
                        values[variant].append(elapsed)
                        runs.append({'workload':name,'trial':trial+1,'position':position+1,
                                     'variant':variant,'elapsed_ms':elapsed,'returned_rows':len(rows)})
                raw_median = statistics.median(values['raw'])
                summary_median = statistics.median(values['summary'])
                summaries.append({'workload':name,'returned_rows':len(reference),
                    'raw_median_ms':raw_median,'raw_min_ms':min(values['raw']),'raw_max_ms':max(values['raw']),
                    'summary_median_ms':summary_median,'summary_min_ms':min(values['summary']),'summary_max_ms':max(values['summary']),
                    'speedup':raw_median/summary_median,
                    'first_observed_raw_ms':first_raw if name=='all_player_seasons' else initial_raw,
                    'first_observed_summary_ms':first_summary if name=='all_player_seasons' else initial_summary})
                plans[name] = {}
                for variant, sql in [('raw',raw_sql),('summary',summary_sql)]:
                    cursor.execute('EXPLAIN ANALYZE '+sql, params)
                    plans[name][variant] = '\n'.join(str(row[0]) for row in cursor.fetchall())
                print('Measured:',name,json.dumps(summaries[-1]),flush=True)
            report['queries'] = summaries
            (output/'workloads.json').write_text(json.dumps(queries,indent=2),encoding='utf-8')
            (output/'explain_analyze.json').write_text(json.dumps(plans,indent=2),encoding='utf-8')
            csv_file(output/'query_runs.csv', runs)
            csv_file(output/'query_summary.csv', summaries)

            cursor.execute(f'SHOW CREATE TABLE `{SUMMARY}`')
            original_ddl = cursor.fetchone()[1]
            report['summary_create_sql'] = original_ddl
            build_runs = []
            cursor.execute('SET SESSION information_schema_stats_expiry=0')
            for trial in range(builds):
                token = uuid.uuid4().hex[:12]
                scratch = 'dsci551_summary_bench_'+token
                ddl = original_ddl.replace('CREATE TABLE `'+SUMMARY.lower()+'`', 'CREATE TABLE `'+scratch+'`',1)
                ddl = ddl.replace('CREATE TABLE `'+SUMMARY+'`', 'CREATE TABLE `'+scratch+'`',1)
                if not ddl.startswith('CREATE TABLE `'+scratch+'`'):
                    raise ValueError('Could not safely rename scratch table')
                import re
                ddl = re.sub(r'CONSTRAINT `[^`]+`', 'CONSTRAINT `fk_bench_'+token+'`', ddl)
                create_started = time.perf_counter()
                cursor.execute(ddl)
                create_ms = (time.perf_counter()-create_started)*1000
                owned_tables.add(scratch)
                insert_sql = 'INSERT INTO `'+scratch+'` ('+', '.join(f'`{c}`' for c in COLUMNS)+') '+AGGREGATE
                populate_started = time.perf_counter()
                cursor.execute(insert_sql)
                connection.commit()
                populate_ms = (time.perf_counter()-populate_started)*1000
                rows, _ = execute(cursor, full_summary.replace('`'+SUMMARY+'`','`'+scratch+'`'))
                if rows != expected_full:
                    raise ValueError('Scratch summary differs from source aggregation')
                cursor.execute('ANALYZE TABLE `'+scratch+'`')
                cursor.fetchall()
                cursor.execute('SELECT DATA_LENGTH, INDEX_LENGTH, DATA_FREE FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=%s',(scratch,))
                data_bytes, index_bytes, free_bytes = cursor.fetchone()
                build_runs.append({'trial':trial+1,'create_ms':create_ms,'populate_and_commit_ms':populate_ms,
                                   'total_build_ms':create_ms+populate_ms,'rows':len(rows),
                                   'data_bytes':int(data_bytes),'secondary_index_bytes':int(index_bytes),
                                   'allocated_data_and_index_bytes':int(data_bytes+index_bytes),'free_bytes':int(free_bytes)})
                cursor.execute('DROP TABLE `'+scratch+'`')
                owned_tables.remove(scratch)
                print('Build trial:',json.dumps(build_runs[-1]),flush=True)
            report['build_runs'] = build_runs
            report['build_median_ms'] = statistics.median(x['total_build_ms'] for x in build_runs)
            csv_file(output/'build_runs.csv',build_runs)

            storage = []
            indexes = {}
            for table in ['PlayerGameBatting','Game',SUMMARY]:
                cursor.execute('SELECT TABLE_NAME, DATA_LENGTH, INDEX_LENGTH, DATA_FREE, TABLE_ROWS FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND LOWER(TABLE_NAME)=LOWER(%s)',(table,))
                actual_name,data_bytes,index_bytes,free_bytes,estimated_rows = cursor.fetchone()
                cursor.execute('SELECT COUNT(*) FROM `'+table+'`')
                exact_rows = cursor.fetchone()[0]
                cursor.execute('SELECT FILE_SIZE,ALLOCATED_SIZE FROM information_schema.INNODB_TABLESPACES WHERE NAME=%s',('mlb_project/'+actual_name,))
                tablespace = cursor.fetchone()
                storage.append({'table':actual_name,'exact_rows':exact_rows,'estimated_rows':int(estimated_rows),
                                'data_bytes':int(data_bytes),'secondary_index_bytes':int(index_bytes),
                                'allocated_data_and_index_bytes':int(data_bytes+index_bytes),'free_bytes':int(free_bytes),
                                'tablespace_file_bytes':int(tablespace[0]) if tablespace else None,
                                'tablespace_allocated_bytes':int(tablespace[1]) if tablespace else None})
                cursor.execute('SHOW INDEX FROM `'+table+'`')
                columns = cursor.column_names
                indexes[table] = [dict(zip(columns,row)) for row in cursor.fetchall()]
            report['storage'] = storage
            report['indexes'] = indexes
            report['completed_at_utc'] = datetime.now(timezone.utc).isoformat()
            csv_file(output/'storage.csv',storage)
            # Validate that the production summary still has exactly the same rows.
            final_rows,_ = execute(cursor,full_summary)
            if final_rows != expected_full:
                raise ValueError('Production summary changed during the experiment')
            report['production_summary_unchanged'] = True
            report['scratch_tables_removed'] = not owned_tables
            (output/'benchmark_report.json').write_text(json.dumps(report,indent=2,default=str),encoding='utf-8')
            print('Benchmark completed:',output,flush=True)
        connection.rollback()
        return report
    finally:
        connection.rollback()
        if owned_tables:
            with connection.cursor() as cursor:
                for table in owned_tables:
                    if not table.startswith('dsci551_summary_bench_'):
                        raise ValueError('Unexpected cleanup table')
                    cursor.execute('DROP TABLE IF EXISTS `'+table+'`')
        connection.close()


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--project-root',type=Path)
    parser.add_argument('--output-dir',type=Path)
    args = parser.parse_args()
    project = args.project_root
    if project is None:
        here = Path(__file__).resolve().parent
        project = next((p for p in (here,*here.parents) if (p/'data'/'processed').is_dir() and (p/'sql').is_dir()),None)
    if project is None:
        raise SystemExit('Provide --project-root or place this script inside the project.')
    output = args.output_dir or project/'summary_table'/'results'
    password = getpass('MySQL password: ')
    try:
        run(project.resolve(),output.resolve(),password)
    finally:
        password = None
