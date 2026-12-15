"""Verify a committed sentinel and business row hashes across a local PG restart.

Only accepts a hardening_* database whose actual data_directory matches the
explicit --pgdata. This is a normal restart test, not a power-loss simulation.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import subprocess
import uuid
import psycopg
from psycopg import sql


def fingerprint(c):
    values={}
    for ns,t in c.execute("select schemaname,tablename from pg_tables where schemaname in ('public','pbl3','pbl3_truth') order by 1,2"):
        q=sql.SQL("select md5(coalesce(string_agg(md5(to_jsonb(t)::text),'' order by to_jsonb(t)::text),'')) from {}.{} t").format(sql.Identifier(ns),sql.Identifier(t))
        values[ns+'.'+t]=c.execute(q).fetchone()[0]
    return values


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--pgdata',type=Path,required=True);p.add_argument('--pgctl',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
    dsn=os.environ['HARDENING_DSN'];token=uuid.uuid4()
    with psycopg.connect(dsn) as c:
        assert c.execute('select current_database()').fetchone()[0].startswith('hardening_')
        actual=Path(c.execute('show data_directory').fetchone()[0]).resolve()
        assert actual==a.pgdata.resolve(),'Refusing to restart a different PostgreSQL cluster'
        settings={x:c.execute(sql.SQL('show {}').format(sql.Identifier(x))).fetchone()[0] for x in ['fsync','synchronous_commit','full_page_writes']}
        assert all(v=='on' for v in settings.values()),settings
        start_before=c.execute('select pg_postmaster_start_time()').fetchone()[0]
        c.execute('create schema if not exists hardening_probe')
        c.execute('create table if not exists hardening_probe.commit_sentinel(id uuid primary key)')
        c.execute('insert into hardening_probe.commit_sentinel values(%s)',(token,))
    with psycopg.connect(dsn) as c:
        assert c.execute('select exists(select from hardening_probe.commit_sentinel where id=%s)',(token,)).fetchone()[0]
        before=fingerprint(c)
    # 서버의 상속 파이프가 communicate를 붙잡지 않도록 재시작 출력도 파일로 보낸다.
    r=subprocess.run([str(a.pgctl),'-D',str(actual),'-l',str(actual.parent/'restart.log'),'-w','restart','-m','fast'],stdout=subprocess.DEVNULL,stderr=subprocess.STDOUT,timeout=40)
    r.check_returncode()
    with psycopg.connect(dsn) as c:
        start_after=c.execute('select pg_postmaster_start_time()').fetchone()[0]
        assert start_after!=start_before
        assert c.execute('select exists(select from hardening_probe.commit_sentinel where id=%s)',(token,)).fetchone()[0]
        after=fingerprint(c);assert before==after
    result={'independent_connection_sees_commit':True,'normal_restart_preserves_commit':True,
            'business_tables_preserved':len(before),'business_row_hashes_equal':before==after,
            'settings':settings,'start_before':start_before.isoformat(),'start_after':start_after.isoformat(),
            'scope':'normal restart of explicitly matched test cluster; power loss and failover not tested'}
    a.out.parent.mkdir(parents=True,exist_ok=True);a.out.write_text(json.dumps(result,indent=2),encoding='utf-8');print(json.dumps(result,indent=2))


if __name__=='__main__':main()
