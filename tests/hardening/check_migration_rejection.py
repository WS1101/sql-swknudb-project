"""Inject invalid legacy data into a disposable clone and verify DDL rollback."""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import uuid
import psycopg
from psycopg import sql
from psycopg.conninfo import make_conninfo

ROOT=Path(__file__).resolve().parents[2]


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--template',required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
    assert a.template.startswith('hardening_');admin=os.environ['HARDENING_ADMIN_DSN'];db='hardening_rejection_'+uuid.uuid4().hex[:8]
    with psycopg.connect(admin,autocommit=True) as c:c.execute(sql.SQL('create database {} template {}').format(sql.Identifier(db),sql.Identifier(a.template)))
    dsn=make_conninfo(admin,dbname=db)
    with psycopg.connect(dsn) as c:
        c.execute('alter table public.program drop constraint ck_nonblank_program_name')
        c.execute("update public.program set program_name='   ' where program_id=(select min(program_id) from public.program)")
        c.execute("create or replace function public.fn_assert_admin(p_user_id text) returns void language plpgsql as $$begin raise exception 'migration_rollback_sentinel'; end$$")
        before=c.execute("select pg_get_functiondef('public.fn_assert_admin(text)'::regprocedure)").fetchone()[0]
    spec=importlib.util.spec_from_file_location('migration',ROOT/'migrations/apply_system_hardening.py');module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
    try:module.migrate(dsn)
    except psycopg.Error as exc:assert exc.sqlstate=='23514';state=exc.sqlstate
    else:raise AssertionError('Invalid existing data was accepted by migration')
    with psycopg.connect(dsn) as c:
        after=c.execute("select pg_get_functiondef('public.fn_assert_admin(text)'::regprocedure)").fetchone()[0]
        assert before==after,'Earlier function DDL was not rolled back'
        assert c.execute("select exists(select from public.program where program_name='   ')").fetchone()[0]
        assert not c.execute("select exists(select from pg_constraint where conrelid='public.program'::regclass and conname='ck_nonblank_program_name')").fetchone()[0]
    result={'database':db,'expected_sqlstate':state,'prior_function_definition_restored':True,'original_rows_preserved':True,
            'function_sha256':hashlib.sha256(after.encode()).hexdigest()}
    a.out.parent.mkdir(parents=True,exist_ok=True);a.out.write_text(json.dumps(result,indent=2),encoding='utf-8');print(json.dumps(result,indent=2))


if __name__=='__main__':main()
