"""Verify an in-place upgrade from --baseline-source in its own new database."""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import uuid
import psycopg
from psycopg import sql
from psycopg.conninfo import make_conninfo,conninfo_to_dict

ROOT=Path(__file__).resolve().parents[2]


def digest(c):
    rows={}
    for ns,t in c.execute("select schemaname,tablename from pg_tables where schemaname in ('public','pbl3','pbl3_truth') order by 1,2"):
        value=c.execute(sql.SQL("select md5(coalesce(string_agg(md5((to_jsonb(t)-'singleton')::text),'' order by (to_jsonb(t)-'singleton')::text),'')) from {}.{} t").format(sql.Identifier(ns),sql.Identifier(t))).fetchone()[0]
        rows[ns+'.'+t]=value
    return rows


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--baseline-source',type=Path,required=True);p.add_argument('--out',type=Path,required=True)
    a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True);base=a.baseline_source.resolve()
    admin=os.environ['HARDENING_ADMIN_DSN'];db='hardening_migration_'+uuid.uuid4().hex[:8]
    with psycopg.connect(admin,autocommit=True) as c:c.execute(sql.SQL('create database {} template template0').format(sql.Identifier(db)))
    dsn=make_conninfo(admin,dbname=db);env=os.environ.copy();env['PGCLIENTENCODING']='UTF8';env['PYTHONIOENCODING']='utf-8'
    for k,v in conninfo_to_dict(dsn).items():
        if k in ['host','port','user','dbname','password']:env[{'dbname':'PGDATABASE','password':'PGPASSWORD'}.get(k,'PG'+k.upper())]=v
    for name in ['reset.sql','pbl3/reset_pbl3.sql']:
        r=subprocess.run(['psql','-X','-w','-v','ON_ERROR_STOP=1','-f',str(base/name)],cwd=base,env=env,capture_output=True,encoding='utf-8')
        (a.out/(name.replace('/','__')+'.txt')).write_text(r.stdout+'\n'+r.stderr,encoding='utf-8');r.check_returncode()
    # 기존 모델 이력을 채워 실제 데이터 보존을 검사한다.
    r=subprocess.run([sys.executable,str(base/'pbl3/p2/participation_model.py'),'--db',db,'--workdir',str(ROOT/'.local/migration-model')],cwd=base,env=env,capture_output=True,encoding='utf-8')
    (a.out/'old_model.txt').write_text(r.stdout+'\n'+r.stderr,encoding='utf-8');r.check_returncode()
    with psycopg.connect(dsn) as c:before=digest(c)
    spec=importlib.util.spec_from_file_location('migration',ROOT/'migrations/apply_system_hardening.py');module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
    module.migrate(dsn)
    with psycopg.connect(dsn) as c:
        assert not c.execute("select exists(select from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='pg_catalog' and p.proname like 'fn_%%')").fetchone()[0]
        after=digest(c);preserved=all(after.get(k)==v for k,v in before.items())
        assert preserved,[k for k,v in before.items() if after.get(k)!=v]
    module.migrate(dsn)
    with psycopg.connect(dsn) as c:assert after==digest(c)
    report={'database':db,'business_tables_preserved':len(before),'all_rows_preserved':preserved,
            'reapplication_rows_preserved':True,'before_sha':before,'after_sha':after}
    (a.out/'results.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print(json.dumps({k:v for k,v in report.items() if not k.endswith('_sha')},indent=2))
    env['HARDENING_DSN']=dsn
    subprocess.run([sys.executable,str(ROOT/'tests/hardening/run.py'),'--out',str(a.out/'audit')],cwd=ROOT,env=env,check=True)


if __name__=='__main__':main()
