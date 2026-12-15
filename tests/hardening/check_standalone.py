"""Build pbl3 in an empty database under UTC and compare derived feature hashes."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import subprocess
import uuid
import psycopg
from psycopg import sql
from psycopg.conninfo import conninfo_to_dict,make_conninfo

ROOT=Path(__file__).resolve().parents[2]


def features(c):
    return c.execute("select count(*),md5(string_agg(md5(to_jsonb(c)::text),'' order by session_id,student_no)) from pbl3.mv_candidate c").fetchone()


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--reference',required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args();assert a.reference.startswith('hardening_')
    admin=os.environ['HARDENING_ADMIN_DSN'];db='hardening_standalone_'+uuid.uuid4().hex[:8]
    with psycopg.connect(admin,autocommit=True) as c:c.execute(sql.SQL('create database {} template template0').format(sql.Identifier(db)))
    dsn=make_conninfo(admin,dbname=db);env=os.environ.copy();env.update(PGCLIENTENCODING='UTF8',PGTZ='UTC')
    for k,v in conninfo_to_dict(dsn).items():
        if k in ['host','port','user','dbname','password']:env[{'dbname':'PGDATABASE','password':'PGPASSWORD'}.get(k,'PG'+k.upper())]=v
    r=subprocess.run(['psql','-X','-w','-v','ON_ERROR_STOP=1','-f',str(ROOT/'pbl3/reset_pbl3.sql')],cwd=ROOT,env=env,capture_output=True,encoding='utf-8');r.check_returncode()
    with psycopg.connect(dsn) as c:
        assert c.execute("select count(*) from pg_tables where schemaname='public'").fetchone()[0]==0
        actual=features(c)
    with psycopg.connect(make_conninfo(admin,dbname=a.reference)) as c:expected=features(c)
    assert actual==expected,'UTC and reference time zones produce different candidate features'
    result={'standalone_without_public_tables':True,'timezone':'UTC','candidate_rows':actual[0],
            'feature_hash_matches_reference':True,'candidate_hash':actual[1],'database':db}
    a.out.parent.mkdir(parents=True,exist_ok=True);a.out.write_text(json.dumps(result,indent=2),encoding='utf-8');a.out.with_suffix('.txt').write_text(r.stdout+'\n'+r.stderr,encoding='utf-8');print(json.dumps(result,indent=2))


if __name__=='__main__':main()
