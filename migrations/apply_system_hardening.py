"""Apply the source SQL atomically to an existing installation, without reset.

Uses HARDENING_DSN. No rows in public, pbl3 or pbl3_truth are removed. Derived
materialized views are rebuilt; existing model-run history is retained. Refit
the participation model after migration before exporting new recommendations.
"""
from __future__ import annotations

import argparse
import os
from pathlib import Path
import re

import psycopg
from psycopg import sql

ROOT=Path(__file__).resolve().parents[1]


def source(path):
    text=(ROOT/path).read_text(encoding='utf-8-sig')
    # 바깥 트랜잭션만 제거한다. PL/pgSQL BEGIN에는 세미콜론이 없다.
    lines=[]
    for line in text.splitlines():
        if line.lstrip().startswith('\\'):
            if not re.match(r'\s*\\(?:encoding|set)\b',line):
                raise ValueError(f'Unsupported psql directive in {path}: {line}')
            continue
        if re.fullmatch(r'\s*(?:BEGIN|COMMIT);\s*',line,re.I):continue
        lines.append(line)
    return '\n'.join(lines)


def migrate(dsn):
    with psycopg.connect(dsn,options='-c lock_timeout=10000 -c statement_timeout=120000') as c:
        c.execute('select pg_advisory_xact_lock(20261206,1)')
        # 함수 생성은 public에서 하고, DEFINER 실행 경로는 생성 후 별도로 고정한다.
        c.execute('set local search_path=public,pg_temp')
        pbl3=c.execute("select to_regclass('pbl3.generation_meta') is not null").fetchone()[0]
        for path in ['schema/07_survey_rules.sql','schema/08_procedures.sql','schema/09_analytics.sql',
                     'schema/10_integrity.sql','schema/11_access_control.sql']:
            c.execute(source(path))
        if pbl3:
            tables=['p2_model_run','p2_effect','p2_session_factor','p2_slot_forecast']
            for table in tables:
                c.execute(sql.SQL('create temp table {} on commit drop as select * from pbl3.{}').format(
                    sql.Identifier('saved_'+table),sql.Identifier(table)))
            for path in ['pbl3/12_pbl3_views.sql','pbl3/14_followup.sql','pbl3/15_pbl3_participation.sql',
                         'pbl3/16_pbl3_student_activity.sql','pbl3/17_pbl3_hardening.sql']:
                c.execute(source(path))
            for table in tables:
                c.execute(sql.SQL('insert into pbl3.{} overriding system value select * from {}').format(
                    sql.Identifier(table),sql.Identifier('saved_'+table)))
            c.execute("select setval(pg_get_serial_sequence('pbl3.p2_model_run','run_id'),coalesce(max(run_id),1),max(run_id) is not null) from pbl3.p2_model_run")
    print('Migration committed. Business rows and model history retained; refit before publishing forecasts.')


if __name__=='__main__':
    argparse.ArgumentParser(description=__doc__).parse_args()
    dsn=os.environ.get('HARDENING_DSN')
    if not dsn:raise SystemExit('Set HARDENING_DSN; never commit connection credentials.')
    migrate(dsn)
