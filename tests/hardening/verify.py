"""Build and verify a new disposable database. Uses HARDENING_ADMIN_DSN.

The caller supplies a dedicated PostgreSQL test cluster with local test-login
authentication (e.g. the isolated postgres service in CI). Never uses an
existing application database. Does not push, merge or publish anything.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import uuid

import psycopg
from psycopg import sql
from psycopg.conninfo import conninfo_to_dict,make_conninfo

ROOT=Path(__file__).resolve().parents[2]


def fingerprint(c,schemas):
    values={}
    for ns,table in c.execute("select schemaname,tablename from pg_tables where schemaname=any(%s) order by 1,2",(schemas,)):
        q=sql.SQL("select md5(coalesce(string_agg(md5(to_jsonb(t)::text),'' order by to_jsonb(t)::text),'')) from {}.{} t").format(sql.Identifier(ns),sql.Identifier(table))
        values[ns+'.'+table]=c.execute(q).fetchone()[0]
    return values


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--out',type=Path,required=True)
    ap.add_argument('--source-root',type=Path,default=ROOT)
    a=ap.parse_args();source=a.source_root.resolve();out=a.out.resolve();out.mkdir(parents=True,exist_ok=True)
    admin=os.environ.get('HARDENING_ADMIN_DSN')
    if not admin:raise SystemExit('Set HARDENING_ADMIN_DSN for a dedicated PostgreSQL test cluster.')
    db='hardening_'+uuid.uuid4().hex[:12]
    with psycopg.connect(admin,autocommit=True) as c:
        c.execute(sql.SQL("CREATE DATABASE {} ENCODING 'UTF8' TEMPLATE template0").format(sql.Identifier(db)))
    dsn=make_conninfo(admin,dbname=db)
    env=os.environ.copy();env.update(PGCLIENTENCODING='UTF8',PYTHONIOENCODING='utf-8',HARDENING_DSN=dsn,SURVEY_DATABASE_URL=dsn)
    for key,value in conninfo_to_dict(dsn).items():
        if key in ('host','port','user','dbname','password'):env[{'dbname':'PGDATABASE','password':'PGPASSWORD'}.get(key,'PG'+key.upper())]=value
    runs=[]
    def command(name,cmd,cwd=source,check=True,expected_failure=False):
        t=time.perf_counter();r=subprocess.run(cmd,cwd=cwd,env=env,capture_output=True,encoding='utf-8')
        log=r.stdout+'\n'+r.stderr;(out/(name+'.txt')).write_text(log,encoding='utf-8')
        expected_message='SQL test assertions failed' if expected_failure is True else expected_failure
        failed=(r.returncode==0 or expected_message not in log) if expected_failure else bool(r.returncode or re.search(r'NOTICE:\s+FAIL\b|\|\s*FAIL\s*\|',log))
        row={'name':name,'exit_code':r.returncode,'failed_assertions':failed,'seconds':time.perf_counter()-t,
             'table_pass':len(re.findall(r'\|\s*PASS\s*\|',log)), 'notice_pass':len(re.findall(r'NOTICE:\s+PASS\b',log))}
        runs.append(row);print(name,'FAIL' if failed else 'PASS',f"{row['seconds']:.3f}s",flush=True)
        if failed and check:raise RuntimeError(log[-2500:])
        return not failed
    def psql(name,path):return command(name,['psql','-X','-w','-v','ON_ERROR_STOP=1','-f',str(source/path)])
    status=0
    try:
        psql('reset','reset.sql');psql('legacy_tests','04_tests.sql');psql('queries','03_queries.sql')
        if (source/'schema/11_access_control.sql').exists():
            gate=ROOT/'.local'/('gate_'+db+'.sql');gate.parent.mkdir(parents=True,exist_ok=True)
            gate.write_text("\\set ON_ERROR_STOP on\nBEGIN;\n\\ir '"+(source/'tests/_helpers.sql').as_posix()+"'\nSELECT pg_temp.t_check('forced failure',false);\n\\ir '"+(source/'tests/_report.sql').as_posix()+"'\nROLLBACK;\n",encoding='utf-8')
            command('assertion_exit_gate',['psql','-X','-w','-f',str(gate)],expected_failure=True)
        for f in sorted((source/'demo').glob('D*.sql')):psql('demo_'+f.stem,f.relative_to(source))
        with psycopg.connect(dsn) as c:before=fingerprint(c,['public'])
        psql('reset_pbl3','pbl3/reset_pbl3.sql')
        with psycopg.connect(dsn) as c:
            public_ok=before==fingerprint(c,['public']);p3_before=fingerprint(c,['pbl3','pbl3_truth'])
        if (source/'schema/11_access_control.sql').exists():
            for name,path,message in [('public_production_guard','reset.sql','Reset guard rejected execution'),('pbl3_production_guard','pbl3/reset_pbl3.sql','PBL3 reset guard rejected execution')]:
                command(name,['psql','-X','-w','-v','ON_ERROR_STOP=1','-v','seed_environment=production','-f',str(source/path)],expected_failure=message)
            with psycopg.connect(dsn) as c:
                assert before==fingerprint(c,['public']) and p3_before==fingerprint(c,['pbl3','pbl3_truth'])
        if (source/'schema/11_access_control.sql').exists():
            command('reset_public_independence',['psql','-X','-w','-v','ON_ERROR_STOP=1','-c','SET search_path=pbl3,public','-f',str(source/'reset.sql')])
        else:psql('reset_public_independence','reset.sql')
        with psycopg.connect(dsn) as c:p3_ok=p3_before==fingerprint(c,['pbl3','pbl3_truth'])
        (out/'schema_independence.json').write_text(json.dumps({'public_preserved_by_pbl3_reset':public_ok,'pbl3_and_truth_preserved_by_public_reset':p3_ok},indent=2),encoding='utf-8')
        assert public_ok and p3_ok,'Independent schemas were changed by the other reset'
        scratch=ROOT/'.local'/db;scratch.mkdir(parents=True,exist_ok=True)
        command('participation_model',[sys.executable,str(source/'pbl3/p2/participation_model.py'),'--db',db,'--workdir',str(scratch/'model')])
        if (source/'schema/11_access_control.sql').exists():
            command('model_repeatability',[sys.executable,str(ROOT/'tests/hardening/repeat_model.py'),'--workdir',str(scratch/'model'),'--out',str(out)])
        if (source/'analysis/model.py').exists():
            command('satisfaction_model',[sys.executable,'-m','analysis.model','--source','pbl3','--asof','2026-11-23','--output',str(out/'satisfaction_model.json')])
            command('static_snapshot_validation',[sys.executable,str(ROOT/'tests/hardening/check_static_snapshot.py'),'--model',str(out/'satisfaction_model.json'),'--out',str(out/'static_snapshot_validation.json')])
        # Export into a scratch document root; never overwrite a teammate's JSON.
        export_root=scratch/'exports';(export_root/'docs/data').mkdir(parents=True,exist_ok=True)
        for name,path in [('budget','pbl3/export_budget_json.sql'),('students','pbl3/export_students_json.sql'),('schedule','pbl3/p2/export_schedule_json.sql')]:
            command('export_'+name,['psql','-X','-w','-Atq','-v','ON_ERROR_STOP=1','-f',str(source/path)],cwd=export_root)
        command('frontend',['node',str(ROOT/'tests/hardening/frontend.mjs'),'--source-root',str(source),'--data-root',str(export_root/'docs/data')],check=False)
        if (source/'pbl4/reset_pbl4.sql').exists():
            command('web_integration',[sys.executable,str(ROOT/'tests/hardening/check_web_integration.py'),
                                      '--source-root',str(source),'--out',str(out/'web')])
        ok=command('hardening',[sys.executable,str(ROOT/'tests/hardening/run.py'),'--out',str(out),'--source-root',str(source)],check=False)
        command('source_inventory',[sys.executable,str(ROOT/'tests/hardening/source_inventory.py'),'--out',str(out),'--source-root',str(source)])
        status=0 if ok and not any(r['failed_assertions'] for r in runs) else 1
    finally:
        (out/'runs.json').write_text(json.dumps({'database':db,'runs':runs},ensure_ascii=False,indent=2),encoding='utf-8')
    return status


if __name__=='__main__':sys.exit(main())
