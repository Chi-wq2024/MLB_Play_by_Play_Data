"""Fixture integration tests. No live MySQL or MongoDB is contacted."""
import ast
from contextlib import redirect_stdout
import csv
import importlib
import io
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import types
import unittest
from unittest.mock import patch

import pandas as pd

PACKAGE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PACKAGE))


def write_csv(path, rows):
    path.parent.mkdir(parents=True, exist_ok=True)
    pd.DataFrame(rows).to_csv(path, index=False)


def fixture_tree(root):
    shutil.copy(PACKAGE/'project_paths.json', root/'project_paths.json')
    shutil.copy(PACKAGE/'project_config.py', root/'project_config.py')
    raw=root/'Raw data'
    years=[*range(2006,2011),*range(2021,2026)]
    people=[dict(playerID=f'p{i}',retroID=f'r{i}',nameFirst=f'Player{i}',nameLast='Fixture',
                 bats='R',throws='R',birthYear=1980,birthMonth=1,birthDay=1) for i in [1,2]]
    write_csv(raw/'plays/People.csv',people)
    write_csv(raw/'plays/allplayers-Retrosheet.csv',
              [dict(id=f'r{i}',first=f'Player{i}',last='Fixture',season=y) for y in years for i in [1,2]])
    team_rows=[]; games=[]; stats=[]; batting=[]; pitching=[]; season_b=[]; season_p=[]
    for year in years:
        plays=[]
        for k,innings in [(1,9),(2,10)]:
            gid=f'AAA{year}040{k}0';date=int(f'{year}040{k}')
            games.append(dict(gid=gid,date=date,season=year,gametype='regular',site='P01',
                              hometeam='AAA',visteam='BBB',daynight='day',innings=9,
                              attendance=100,hruns=0,vruns=0))
            plays.append(dict(gid=gid,pn=1,date=date,gametype='regular',pbp='value',inning=1,
                              top_bot=0,batter='r1',pitcher='r2',event='K',pa=1,ab=1,
                              outs_pre=0,runs=0,single=0,double=0,triple=0,hr=0,walk=0,k=1))
            for i,team,role in [(1,'AAA','H'),(2,'BBB','V')]:
                stats.append(dict(gid=gid,team=team,stattype='value',vishome=role,b_r=0,b_h=0,d_e=0,
                                  **{f'inn{n}': '0' if n<=innings else '' for n in range(1,29)}))
                batting.append(dict(gid=gid,id=f'r{i}',team=team,b_lp=1,b_seq=1,stattype='value',
                                    b_pa=1,b_ab=1,b_r=0,b_h=0,b_d=0,b_t=0,b_hr=0,b_w=0,
                                    b_k=1,b_hbp=0,b_sf=0,date=date,gametype='regular'))
                pr=dict(gid=gid,id=f'r{i}',team=team,p_seq=1,p_gs=1,p_ipouts=innings*3,
                        date=date,gametype='regular',stattype='value')
                pr.update({field:0 for field in ['p_noout','p_bfp','p_h','p_d','p_t','p_hr','p_r','p_er',
                                                'p_w','p_iw','p_k','p_hbp','p_wp','p_bk','p_sh','p_sf','p_sb','p_cs','p_pb']})
                pitching.append(pr)
        write_csv(raw/f'plays/{year}plays.csv',plays)
        for i,team in [(1,'AAA'),(2,'BBB')]:
            team_rows.append(dict(teamID=team,yearID=year,franchID=team,teamIDretro=team,name=f'Team {team}',
                                  lgID='AL',divID='E',G=2,W=1,L=1,Rank=1,R=0,RA=0,AB=2,H=0,HR=0,
                                  BB=0,SO=2,SB=0,CS=0,HBP=0,SF=0))
            b=dict(playerID=f'p{i}',yearID=year,stint=1,teamID=team,G=2,AB=2,R=0,H=0,
                   HR=0,BB=0,SO=2,SB=0,CS=0,HBP=0,SH=0,SF=0)
            b.update({'2B':0,'3B':0});season_b.append(b)
            season_p.append(dict(playerID=f'p{i}',yearID=year,stint=1,teamID=team,G=2,GS=2,W=1,L=1,
                                 IPouts=57,H=0,R=0,ER=0,HR=0,BB=0,SO=0))
    write_csv(raw/'Teams.csv',team_rows)
    write_csv(raw/'Batting-lahman.csv',season_b)
    write_csv(raw/'Pitching-lahman.csv',season_p)
    write_csv(raw/'gameinfo/gameinfo.csv',games)
    write_csv(raw/'teamstats/teamstats.csv',stats)
    write_csv(raw/'batting-Retrosheet.csv',batting)
    write_csv(raw/'pitching-Retrosheet.csv',pitching)
    write_csv(raw/'Parks.csv',[dict(parkkey='P01',parkname='Fixture Park',city='City',state='CA',country='USA')])


class PortableChecks(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.root=Path(self.temp.name)
        fixture_tree(self.root)
        self.original_cwd=Path.cwd()
        os.chdir(self.root)
        self.env=patch.dict(os.environ,{'MLB_PROJECT_ROOT':str(self.root)})
        self.env.start()
        for name in ['project_config','etl_support','preflight_check']:
            sys.modules.pop(name,None)
        self.config=importlib.import_module('project_config')

    def tearDown(self):
        self.env.stop()
        os.chdir(self.original_cwd)
        self.temp.cleanup()

    def test_source_resolution_and_missing_parks(self):
        self.assertTrue(self.config.source_file('parks').is_file())
        self.config.source_file('parks').unlink()
        with self.assertRaisesRegex(FileNotFoundError,"Missing source 'parks'"):
            self.config.source_file('parks')
        pre=importlib.import_module('preflight_check')
        results=pre.check('raw')
        self.assertEqual([r['name'] for r in results if not r['ok']],['parks'])

    def test_same_filename_case_dash_variation(self):
        path=self.config.source_file('batting_retro')
        path.rename(path.with_name('Batting–Retrosheet.csv'))
        with redirect_stdout(io.StringIO()):
            self.assertEqual(self.config.source_file('batting_retro').name,'Batting–Retrosheet.csv')

    def test_duplicate_and_mixed_play_inputs_rejected(self):
        settings=json.loads((self.root/'project_paths.json').read_text())
        settings['plays']=['Raw data/plays/2006plays.csv']*2
        (self.root/'project_paths.json').write_text(json.dumps(settings))
        with self.assertRaisesRegex(ValueError,'Duplicate'):
            self.config.play_sources()
        shutil.copy(self.root/'Raw data/plays/2006plays.csv',self.root/'Raw data/plays.csv')
        settings['plays']=['Raw data/plays/2006plays.csv','Raw data/plays.csv']
        (self.root/'project_paths.json').write_text(json.dumps(settings))
        with self.assertRaisesRegex(ValueError,'not both'):
            self.config.play_sources()

    def test_failed_filter_preserves_previous_intermediate(self):
        helper=importlib.import_module('etl_support')
        output=self.root/'data/intermediate/test'
        output.mkdir(parents=True)
        old=output/'test_2006_2010.csv';old.write_text('previous successful output\n')
        with self.assertRaisesRegex(ValueError,'Missing eligible'):
            helper.filter_period_csvs([self.root/'Raw data/plays/2006plays.csv'],output,[(2006,2010)],
                selected_columns=['gid','date','gametype'],string_columns=['gid','date','gametype'],prefix='test')
        self.assertEqual(old.read_text(),'previous successful output\n')

    def test_all_notebooks_compile_and_no_personal_paths(self):
        for p in PACKAGE.glob('*.ipynb'):
            nb=json.loads(p.read_text())
            for i,c in enumerate(nb['cells']):
                if c['cell_type']!='code':continue
                s=''.join(c['source'])
                ast.parse(s,filename=f'{p.name}:cell{i}')
                self.assertNotIn('C:\\Users',s)
                self.assertNotIn('Path.home()',s)
                self.assertNotIn('../data',s)
                self.assertFalse(c['outputs'])
                self.assertIsNone(c['execution_count'])

    def test_eleven_notebooks_generate_compatible_csvs(self):
        mysql=types.ModuleType('mysql'); connector=types.ModuleType('mysql.connector')
        def forbidden(*args,**kwargs):
            raise AssertionError('Default ETL run attempted a MySQL write/connection')
        connector.connect=forbidden; mysql.connector=connector
        order=['01_player_mapping.ipynb','02_team_mapping.ipynb','08_team_etl.ipynb',
               '03_player_season.ipynb','05_ballpark_etl.ipynb','06_game_etl.ipynb',
               '07_gameteam_etl.ipynb','09_teamseason_etl.ipynb','04_play_etl.ipynb',
               '10_game_batting.ipynb','11_game_pitching_etl.ipynb']
        import IPython.display
        with patch.dict(sys.modules,{'mysql':mysql,'mysql.connector':connector}), \
             patch.object(IPython.display,'display',lambda *a,**k: None), \
             redirect_stdout(io.StringIO()):
            for name in order:
                ns={'__name__':'__main__','display':lambda *a,**k: None}
                nb=json.loads((PACKAGE/name).read_text())
                for i,c in enumerate(nb['cells']):
                    if c['cell_type']=='code':
                        try:
                            exec(compile(''.join(c['source']),f'{name}:cell{i}','exec'),ns)
                        except Exception as error:
                            raise AssertionError(f'{name}:cell{i}: {error}') from error
        pre=importlib.import_module('preflight_check')
        self.assertTrue(all(r['ok'] for r in pre.check('processed')))
        self.assertEqual(len(pd.read_csv(self.root/'data/processed/Game.csv')),20)
        for period in ['2006_2010','2021_2025']:
            self.assertEqual(len(pd.read_csv(self.root/f'data/processed/Play_{period}.csv')),10)
            self.assertEqual(len(pd.read_csv(self.root/f'data/processed/PlayerGameBatting_{period}.csv')),20)
            self.assertEqual(len(pd.read_csv(self.root/f'data/processed/PlayerGamePitching_{period}.csv')),20)

    def test_schema_parent_order_and_no_destructive_statement(self):
        text=(PACKAGE/'sql/00_schema_portable.sql').read_text()
        import re
        names=re.findall(r'CREATE TABLE IF NOT EXISTS (\w+)',text)
        self.assertEqual(len(names),11)
        for parent,child in [('Player','Play'),('Team','GameTeam'),('Ballpark','Game'),
                             ('Game','GameTeam'),('GameTeam','PlayerGameBatting'),('Team','PlayerSeasonBatting')]:
            self.assertLess(names.index(parent),names.index(child))
        stripped=re.sub(r'--[^\n]*','',text)
        self.assertIsNone(re.search(r'\b(DROP|TRUNCATE|DELETE|USE)\b',stripped,re.I))

    def test_mongo_manifest_reuse_and_hundred_game_comparison(self):
        sample=[]
        game_docs={}
        for year in self.config.STUDY_YEARS:
            for category,actual in [('Extra innings',10),('Regulation length',9)]:
                for index in range(1,6):
                    gid=f'AAA{year}04{index:02}{1 if actual==10 else 0}'
                    sample.append(dict(game_id=gid,game_date=f'{year}-04-{index:02}',season_year=year,
                                       game_category=category))
                    game_docs[gid]=dict(game_id=gid,game_date=f'{year}-04-{index:02}',season_year=year,
                                        actual_innings=actual,scheduled_innings=9,ballpark_id='P01',
                                        ballpark_name='Fixture Park',city='City',state='CA',country='USA')
        class Cursor:
            def execute(self,sql,params=None):
                normalized=' '.join(sql.split())
                if 'WITH classified AS' in normalized:
                    self.rows=sample
                    calls.append('selection')
                elif 'WHERE EXISTS' in normalized:
                    self.rows=[{'game_id':sample[0]['game_id']}]
                elif 'FROM Game AS g' in normalized:
                    self.rows=[game_docs[params[0]]]
                elif 'FROM GameTeam AS gt' in normalized:
                    self.rows=[dict(game_id=params[0],team_id='AAA',home_away='H',team_name='Alpha',runs=0),
                               dict(game_id=params[0],team_id='BBB',home_away='V',team_name='Beta',runs=0)]
                elif 'FROM Play' in normalized:
                    self.rows=[dict(game_id=params[0],event_no=1),dict(game_id=params[0],event_no=2)]
                else:
                    raise AssertionError(normalized)
            def fetchone(self):return self.rows[0] if self.rows else None
            def fetchall(self):return self.rows
            def close(self):pass
        class Connection:
            def cursor(self,**kwargs):return Cursor()
            def is_connected(self):return True
            def start_transaction(self,**kwargs):
                if kwargs!=dict(consistent_snapshot=True,readonly=True):raise AssertionError(kwargs)
            def rollback(self):pass
        class Collection:
            def __init__(self):self.docs={}
            def replace_one(self,key,doc,**kwargs):
                import copy
                self.docs[key['_id']]=copy.deepcopy(doc)
            def find_one(self,key):return self.docs.get(key['_id'])
            def count_documents(self,key):
                return sum(i in self.docs for i in key['_id']['$in']) if key else len(self.docs)
        collection=Collection()
        class Client:
            admin=types.SimpleNamespace(command=lambda *a: {'ok':1})
            def __getitem__(self,name):return self
        client=Client()
        # The DB object is a dict so the collection lookup yields the shared fixture.
        client_db={self.config.MONGO_COLLECTION:collection}
        class MongoClient:
            admin=client.admin
            def __init__(self,*a,**k):pass
            def __getitem__(self,name):return client_db
        pymongo=types.ModuleType('pymongo');pymongo.MongoClient=MongoClient
        mysql=types.ModuleType('mysql');connector=types.ModuleType('mysql.connector')
        connector.connect=lambda **kwargs:Connection();mysql.connector=connector
        calls=[]
        nb=json.loads((PACKAGE/'mongodb_game_demo.ipynb').read_text())
        import IPython.display
        with patch.dict(sys.modules,{'mysql':mysql,'mysql.connector':connector,'pymongo':pymongo}), \
             patch.dict(os.environ,{'MLB_MYSQL_PASSWORD':'fixture'}), \
             patch.object(IPython.display,'display',lambda *a,**k:None), \
             redirect_stdout(io.StringIO()):
            ns={'display':lambda *a,**k:None}
            for i,c in enumerate(nb['cells']):
                if c['cell_type']!='code':continue
                exec(compile(''.join(c['source']),f'mongo:cell{i}','exec'),ns)
                if i==1:ns['WRITE_TO_MONGODB']=True
            self.assertEqual(int(ns['summary']['passed_games'].iloc[0]),100)
            self.assertEqual(int(ns['summary']['failed_games'].iloc[0]),0)
            self.assertEqual(len(collection.docs),100)
            self.assertEqual(calls.count('selection'),1)
            # Existing manifest reuse does not select a different sample.
            exec(''.join(nb['cells'][6]['source']),ns)
            self.assertEqual(calls.count('selection'),1)
            self.assertTrue((self.root/'data/mongodb/game_sample_manifest.csv').is_file())


if __name__=='__main__':
    unittest.main(verbosity=2)
