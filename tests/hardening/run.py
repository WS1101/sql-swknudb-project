"""Real PostgreSQL audit. Mutates only a disposable database named hardening_*.

HARDENING_DSN is a libpq connection string; credentials are never included in reports.
Run from the repository root, before and after applying fixes, against fresh seed data.
"""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from decimal import Decimal
from datetime import timedelta,time as day_time
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import statistics
import subprocess
import sys
import threading
import time
import uuid
from zoneinfo import ZoneInfo

import psycopg
from psycopg import sql
from psycopg.conninfo import conninfo_to_dict, make_conninfo

ROOT = Path(__file__).resolve().parents[2]
SCHEMAS = ('public', 'pbl3', 'pbl3_truth')
ADMIN = '90000001'


class Audit:
    def __init__(self, dsn: str, out: Path, source_root=ROOT):
        self.dsn, self.out, self.results = dsn, out, []
        self.source_root=source_root
        self.roles={}
        self.out.mkdir(parents=True, exist_ok=True)
        with self.connect() as c:
            db, self.version = c.execute('select current_database(),version()').fetchone()
            if not db.startswith('hardening_'):
                raise SystemExit('Only a disposable hardening_* database is accepted.')

    def connect(self, user=None, autocommit=False):
        return psycopg.connect(make_conninfo(self.dsn, **({'user': self.roles.get(user,user)} if user else {})),
                               autocommit=autocommit, connect_timeout=5,
                               options='-c statement_timeout=20000 -c lock_timeout=10000')

    def check(self, name, fn, category='integrity'):
        start = time.perf_counter()
        try:
            detail = fn()
            if detail is False:
                raise AssertionError('condition was false')
            passed = True
        except Exception as exc:
            passed, detail = False, f'{type(exc).__name__}: {exc}'
        self.results.append(dict(name=name, category=category, passed=passed,
                                 milliseconds=round((time.perf_counter()-start)*1000, 3), detail=detail))

    def probe(self, name, fn, category='integrity', user=None):
        def run():
            with self.connect(user=user) as c:
                try:
                    c.execute('BEGIN')
                    return fn(c)
                finally:
                    c.rollback()
        self.check(name, run, category)

    @staticmethod
    def reject(c, query, params=None, states=('23514',)):
        try:
            with c.transaction():
                c.execute(query, params)
                c.execute('SET CONSTRAINTS ALL IMMEDIATE')
        except psycopg.Error as exc:
            assert exc.sqlstate in states, f'expected {states}, got {exc.sqlstate}: {exc}'
            return {'sqlstate': exc.sqlstate, 'constraint': exc.diag.constraint_name}
        raise AssertionError('invalid operation was accepted')

    def catalog(self):
        with self.connect() as c:
            tables = c.execute("""select n.nspname,c.relname,c.oid from pg_class c
                join pg_namespace n on n.oid=c.relnamespace
                where n.nspname=any(%s) and c.relkind='r' order by 1,2""", (list(SCHEMAS),)).fetchall()
            inventory = []
            for schema, table, oid in tables:
                constraints = c.execute('select conname,contype,pg_get_constraintdef(oid) from pg_constraint where conrelid=%s order by conname', (oid,)).fetchall()
                count = c.execute(sql.SQL('select count(*) from {}.{}').format(sql.Identifier(schema),sql.Identifier(table))).fetchone()[0]
                inventory.append(dict(schema=schema,table=table,rows=count,constraints=constraints))
                self.check(f'PK:{schema}.{table}',lambda cs=constraints: any(x[1]=='p' for x in cs))
                nullable=c.execute("select exists(select from pg_constraint k join pg_attribute a on a.attrelid=k.conrelid and a.attnum=any(k.conkey) where k.conrelid=%s and k.contype='p' and not a.attnotnull)",(oid,)).fetchone()[0]
                self.check(f'PK-not-null:{schema}.{table}',lambda n=nullable:not n)
            self.inventory = inventory
            fks = c.execute("""select n.nspname,t.relname,k.conname,k.conkey,k.confrelid,
                    k.confkey,k.conrelid from pg_constraint k join pg_class t on t.oid=k.conrelid
                    join pg_namespace n on n.oid=t.relnamespace
                    where k.contype='f' and n.nspname=any(%s) order by 1,2,3""",(list(SCHEMAS),)).fetchall()
            missing = []
            for ns,table,name,keys,parent,refs,oid in fks:
                cols = [c.execute('select attname from pg_attribute where attrelid=%s and attnum=%s',(oid,k)).fetchone()[0] for k in keys]
                pcols = [c.execute('select attname from pg_attribute where attrelid=%s and attnum=%s',(parent,k)).fetchone()[0] for k in refs]
                pns,pt = c.execute('select n.nspname,c.relname from pg_class c join pg_namespace n on n.oid=c.relnamespace where c.oid=%s',(parent,)).fetchone()
                conditions=sql.SQL(' AND ').join(sql.SQL('a.{}=b.{}').format(sql.Identifier(x),sql.Identifier(y)) for x,y in zip(cols,pcols))
                notnull=sql.SQL(' AND ').join(sql.SQL('a.{} IS NOT NULL').format(sql.Identifier(x)) for x in cols)
                q=sql.SQL('select count(*) from {}.{} a where {} and not exists(select from {}.{} b where {})').format(sql.Identifier(ns),sql.Identifier(table),notnull,sql.Identifier(pns),sql.Identifier(pt),conditions)
                n=c.execute(q).fetchone()[0]
                self.check('orphan:'+name,lambda n=n:n==0)
                covered=c.execute("""select exists(select from pg_index i where i.indrelid=%s
                    and i.indisvalid and i.indpred is null and i.indexprs is null
                    and ((i.indnkeyatts >= %s and (i.indkey::smallint[])[0:%s] @> %s::smallint[])
                      or (i.indisunique and %s::smallint[] @> (i.indkey::smallint[])[0:i.indnkeyatts-1])))""",
                    (oid,len(keys),len(keys)-1,keys,keys)).fetchone()[0]
                self.check('FK-index:'+name,lambda ok=covered:ok,'performance')
                if not covered:missing.append(dict(schema=ns,table=table,constraint=name,columns=cols))
            (self.out/'catalog.json').write_text(json.dumps({'tables':inventory,'missing_fk_indexes':missing},ensure_ascii=False,indent=2),encoding='utf-8')
            # A rolled back sequence increment is permitted; a future identity collision is not.
            for ns,table,oid in tables:
                for col, in c.execute("select attname from pg_attribute where attrelid=%s and attidentity<>''",(oid,)):
                    seq=c.execute('select pg_get_serial_sequence(%s,%s)',(f'{ns}.{table}',col)).fetchone()[0]
                    val,called=c.execute(sql.SQL('select last_value,is_called from {}').format(sql.Identifier(*seq.split('.')))).fetchone()
                    maximum=c.execute(sql.SQL('select max({}) from {}.{}').format(sql.Identifier(col),sql.Identifier(ns),sql.Identifier(table))).fetchone()[0]
                    self.check(f'identity:{ns}.{table}.{col}',lambda v=val,used=called,m=maximum:m is None or v+int(used)>m)

    def metrics(self):
        queries={
          'student_features':'select * from analytics.v_student_features',
          'satisfaction':'select * from analytics.v_satisfaction_summary',
          'program_cost':'select * from pbl3.v_program_cost',
          'session_overview':'select * from pbl3.v_session_overview',
          'quality':'select * from pbl3.fn_survey_quality()'}
        data={}
        with self.connect(autocommit=True) as c:
            c.execute('ANALYZE')
            for name,q in queries.items():
                times=[]
                for i in range(21):
                    t=time.perf_counter();rows=c.execute(q).fetchall();elapsed=(time.perf_counter()-t)*1000
                    if i:times.append(elapsed)
                data[name]={'rows':len(rows),'samples_ms':times,'median_ms':statistics.median(times),
                    'p95_ms':statistics.quantiles(times,n=100,method='inclusive')[94],
                    'plan':c.execute('EXPLAIN (ANALYZE,BUFFERS,FORMAT JSON) '+q).fetchone()[0]}
            stats={}
            for name,q in {
                'score_distribution':"select q.category_code,d.score,count(*) from pbl3.survey_response_detail d join pbl3.survey_question q using(question_id) join pbl3.survey_response r using(response_id) where r.is_completed and q.question_type='SCALE' group by 1,2 order by 1,2",
                'participation':"select class_conflict,count(*),count(*) filter(where registered),count(*) filter(where attended) from pbl3.mv_candidate where session_status='COMPLETED' group by 1 order by 1",
                'cost':"select program_name,approved_cost,unique_attendees,satisfied_attendees,cost_per_satisfied from pbl3.v_program_cost order by program_id",
                'budget':"select bp.project_year,sum(ib.initial_amount),sum(ib.expenditure_limit),sum(coalesce(e.used,0)) from public.initial_budget ib join public.budget_project bp using(project_id) left join (select project_id,budget_item_id,sum(amount) used from public.expenditure where status='APPROVED' group by 1,2)e using(project_id,budget_item_id) group by 1 order by 1",
                'model':"select model_name,n_train,n_test,test_auc,test_session_mae,test_session_mape,note from pbl3.p2_model_run order by run_id desc limit 1",
            }.items():
                stats[name]=c.execute(q).fetchall()
        (self.out/'performance.json').write_text(json.dumps(data,ensure_ascii=False,indent=2,default=str),encoding='utf-8')
        (self.out/'statistics.json').write_text(json.dumps(stats,ensure_ascii=False,indent=2,default=str),encoding='utf-8')
        with self.connect(autocommit=True) as c:
            c.execute("set statement_timeout='5s'");times=[];state='completed'
            for _ in range(5):
                t=time.perf_counter()
                try:c.execute("select count(*) from pbl3.fn_survey_followup('2026-11-23 23:59:59+09')").fetchone()
                except psycopg.Error as exc:
                    state=exc.sqlstate;times.append(time.perf_counter()-t);break
                times.append(time.perf_counter()-t)
            (self.out/'followup_performance.json').write_text(json.dumps({'seconds':statistics.median(times),'samples_seconds':times,'sqlstate':state,'timeout_seconds':5},indent=2),encoding='utf-8')
            self.check('performance:followup_completes_within_timeout',lambda:state=='completed','performance')

    def mutations(self):
        p='P0001'; ck='23514'
        cases=[
          ('public.completed_reopen',"update public.survey_response set is_completed=false where response_id=(select min(response_id) from public.survey_response where is_completed)",(ck,p)),
          ('public.completed_student_swap',"update public.survey_response set student_no='20230002' where response_id=(select min(response_id) from public.survey_response where is_completed)",(ck,p)),
          ('public.completed_survey_swap',"update public.survey_response set survey_id=(select max(survey_id) from public.survey) where response_id=(select min(response_id) from public.survey_response where is_completed)",(ck,p)),
          ('public.question_parent_swap',"update public.survey_question set survey_id=(select max(survey_id) from public.survey),display_order=99 where question_id=(select min(question_id) from public.survey_question)",(ck,p)),
          ('public.request_blank',"select public.fn_create_student_info_change_request('20230002','phone_number',E'\\t\\n')",(ck,p)),
          ('public.request_oversize',"select public.fn_create_student_info_change_request('20230002','phone_number',repeat('1',21))",(ck,p)),
          ('public.request_invalid_bool',"select public.fn_create_student_info_change_request('20230002','sms_opt_in','bad')",(ck,p)),
          ('pbl3.scale_null_bypass',"update pbl3.survey_question set scale_max=null where question_id=(select min(question_id) from pbl3.survey_question where question_type='SCALE')",(ck,p)),
          ('pbl3.negative_mileage',"update pbl3.mileage_criteria set participation_mileage=-1 where program_id=(select min(program_id) from pbl3.mileage_criteria)",(ck,p)),
          ('pbl3.wrong_survey_program',"update pbl3.survey set program_id=(select max(program_id) from pbl3.program) where survey_id=(select min(survey_id) from pbl3.survey)",(ck,'23503',p)),
          ('pbl3.wrong_expenditure_program',"update pbl3.expenditure set program_id=(select max(program_id) from pbl3.program) where expenditure_id=(select min(expenditure_id) from pbl3.expenditure where session_id is not null)",(ck,'23503',p)),
          ('pbl3.cross_survey_detail',"update pbl3.survey_response_detail set question_id=(select max(question_id) from pbl3.survey_question where question_type='SCALE') where (response_id,question_id)=(select d.response_id,d.question_id from pbl3.survey_response_detail d join pbl3.survey_response r using(response_id) where not r.is_completed order by d.response_id,d.question_id limit 1)",(ck,'23503',p)),
          ('pbl3.scheduled_participant',"insert into pbl3.program_participant select s.session_id,st.student_no,'REGISTERED',(s.session_date-1+time '09:00') at time zone 'Asia/Seoul',null from pbl3.program_session s cross join pbl3.student st where s.session_status='SCHEDULED' and st.enrollment_status='ENROLLED' and pbl3.fn_grade_at(st.admission_date,st.admission_type,s.session_date) is not null limit 1",(ck,p)),
          ('pbl3.before_admission_participant',"insert into pbl3.program_participant select s.session_id,st.student_no,'REGISTERED',(s.session_date-1+time '09:00') at time zone 'Asia/Seoul',null from pbl3.program_session s cross join pbl3.student st where s.session_status='COMPLETED' and s.session_date<st.admission_date limit 1",(ck,p)),
          ('pbl3.nonattendee_response',"insert into pbl3.survey_response(survey_id,student_no,grade_at_response,dept_code_at_response,responded_at,is_completed) select v.survey_id,st.student_no,pbl3.fn_grade_at(st.admission_date,st.admission_type,s.session_date),st.dept_code,(s.session_date+s.end_time) at time zone 'Asia/Seoul'+interval '1 hour',false from pbl3.survey v join pbl3.program_session s using(session_id) cross join pbl3.student st where pbl3.fn_grade_at(st.admission_date,st.admission_type,s.session_date) is not null and not exists(select from pbl3.program_participant pp where pp.session_id=s.session_id and pp.student_no=st.student_no) limit 1",(ck,p)),
          ('pbl3.question_parent_swap',"update pbl3.survey_question set survey_id=(select max(survey_id) from pbl3.survey),display_order=99 where question_id=(select min(question_id) from pbl3.survey_question)",(ck,p)),
          ('public.question_type_with_responses',"update public.survey_question set question_type='TEXT',scale_max=null where question_id=(select min(question_id) from public.survey_question where question_type='SCALE')",(ck,p)),
          ('public.detail_move_from_completed',"update public.survey_response_detail d set response_id=(select min(r.response_id) from public.survey_response r where not r.is_completed and r.survey_id=(select survey_id from public.survey_response where response_id=d.response_id) and not exists(select from public.survey_response_detail x where x.response_id=r.response_id and x.question_id=d.question_id)) where (d.response_id,d.question_id)=(select x.response_id,x.question_id from public.survey_response_detail x join public.survey_response r using(response_id) join public.survey_question q using(question_id) where r.is_completed and q.question_type='TEXT' and exists(select from public.survey_response r2 where not r2.is_completed and r2.survey_id=r.survey_id and not exists(select from public.survey_response_detail x2 where x2.response_id=r2.response_id and x2.question_id=x.question_id)) order by x.response_id limit 1)",(ck,p)),
          ('pbl3.completed_detail_delete',"delete from pbl3.survey_response_detail where response_id=(select min(response_id) from pbl3.survey_response where is_completed)",(ck,p)),
          ('pbl3.completed_reopen',"update pbl3.survey_response set is_completed=false where response_id=(select min(response_id) from pbl3.survey_response where is_completed)",(ck,p)),
          ('pbl3.completed_insert_incomplete',"insert into pbl3.survey_response(survey_id,student_no,grade_at_response,dept_code_at_response,responded_at,is_completed) select s.survey_id,pp.student_no,st.grade,st.dept_code,'2026-11-22 23:00+09',true from pbl3.survey s join pbl3.program_participant pp using(session_id) join pbl3.student st using(student_no) where pp.attendance_status='ATTENDED' and st.grade is not null and not exists(select from pbl3.survey_response r where r.survey_id=s.survey_id and r.student_no=pp.student_no) limit 1",(ck,p)),
          ('pbl3.attendance_before_registration',"update pbl3.program_participant set attended_at=registered_at-interval '1 hour' where (session_id,student_no)=(select session_id,student_no from pbl3.program_participant where attendance_status='ATTENDED' limit 1)",(ck,p)),
          ('pbl3.parent_to_scheduled',"update pbl3.program_session set session_status='SCHEDULED' where session_id=(select min(session_id) from pbl3.program_participant)",(ck,p)),
          ('pbl3.capacity_reduction',"update pbl3.program set capacity=1 where program_id=(select min(program_id) from pbl3.program)",(ck,p)),
          ('public.negative_mileage',"update public.student set cumulative_mileage=-1 where student_no='20230002'",(ck,)),
          ('public.topcit_negative',"update public.topcit_score set total_score=-1 where score_id=(select min(score_id) from public.topcit_score)",(ck,)),
          ('public.topcit_overflow',"update public.topcit_score set total_score=1001 where score_id=(select min(score_id) from public.topcit_score)",(ck,)),
          ('public.zero_expenditure',"update public.expenditure set amount=0 where expenditure_id=(select min(expenditure_id) from public.expenditure)",(ck,)),
          ('public.amount_overflow',"update public.expenditure set amount=9223372036854775808 where expenditure_id=(select min(expenditure_id) from public.expenditure)",('22003',)),
          ('public.log_update',"update public.change_log set reason='tamper' where log_id=(select min(log_id) from public.change_log)",(p,'42501')),
          ('public.log_delete',"delete from public.change_log where log_id=(select min(log_id) from public.change_log)",(p,'42501')),
        ]
        for name,q,states in cases:
            self.probe(name,lambda c,q=q,s=states:self.reject(c,q,states=s))
        with self.connect() as c:
            # Every required text field is exercised against real existing rows.
            cols=c.execute("""select table_schema,table_name,column_name from information_schema.columns
                where table_schema in ('public','pbl3') and data_type in ('character varying','text')
                and is_nullable='NO' and table_name in (select tablename from pg_tables)
                and table_name not like 'p2_%%' order by 1,2,3""").fetchall()
        for ns,t,col in cols:
            def blank(c,ns=ns,t=t,col=col):
                n=c.execute(sql.SQL('select count(*) from {}.{}').format(sql.Identifier(ns),sql.Identifier(t))).fetchone()[0]
                if not n:return 'empty table; catalog only'
                q=sql.SQL('update {}.{} set {}=E\'\\t\\n\' where ctid=(select ctid from {}.{} limit 1)').format(*map(sql.Identifier,[ns,t,col,ns,t]))
                return self.reject(c,q,states=('23514','P0001','23503','23505'))
            self.probe(f'blank:{ns}.{t}.{col}',blank)

    def business(self):
        checks={
          'mileage_cache':"select not exists(select from public.student s where cumulative_mileage<>(select coalesce(sum(requested_mileage),0) from public.mileage_application a where a.student_no=s.student_no and a.status='APPROVED'))",
          'budget_limit':"select not exists(select from public.initial_budget b where expenditure_limit<(select coalesce(sum(amount),0) from public.expenditure e where e.project_id=b.project_id and e.budget_item_id=b.budget_item_id and e.status='APPROVED'))",
          'no_join_inflation_students':"select (select count(*) from analytics.v_student_features)=(select count(*) from public.student)",
          'no_join_inflation_sessions':"select (select count(*) from pbl3.v_session_overview)=(select count(*) from pbl3.program_session)",
          'no_join_inflation_cost':"select (select sum(approved_cost) from pbl3.v_program_cost)=(select sum(amount) from pbl3.expenditure where status='APPROVED')",
          'latest_completed':"select (select count(*) from analytics.v_survey_response_final)=(select count(distinct(survey_id,student_no)) from public.survey_response where is_completed)",
          'weighted_mean':"select (select sum(score_sum)::numeric/sum(score_count) from analytics.v_satisfaction_summary)=(select avg(d.score) from public.survey_response_detail d join public.survey_question q using(question_id) where q.question_type='SCALE' and response_id in (select response_id from analytics.v_survey_response_final))",
          'p3_survey_program':"select not exists(select from pbl3.survey s join pbl3.program_session ps using(session_id) where s.program_id<>ps.program_id)",
          'p3_exp_program':"select not exists(select from pbl3.expenditure e join pbl3.program_session ps using(session_id) where e.program_id<>ps.program_id)",
          'p3_attendee_response':"select not exists(select from pbl3.survey_response r join pbl3.survey s using(survey_id) where not exists(select from pbl3.program_participant p where p.session_id=s.session_id and p.student_no=r.student_no and p.attendance_status='ATTENDED'))",
          'p3_detail_survey':"select not exists(select from pbl3.survey_response_detail d join pbl3.survey_response r using(response_id) join pbl3.survey_question q using(question_id) where r.survey_id<>q.survey_id)",
          'truth_attendee_coverage':"select not exists(select from pbl3.program_participant p where p.attendance_status='ATTENDED' and not exists(select from pbl3_truth.attendee_satisfaction t where t.session_id=p.session_id and t.student_no=p.student_no))",
          'scheduled_has_no_results':"select not exists(select from pbl3.mv_candidate where session_status='SCHEDULED' and (registered is not null or attended is not null))",
          'feature_response_time_cutoff':"""select not exists(select from pbl3.mv_candidate c
            join pbl3.program_session cur on cur.session_id=c.session_id
            join pbl3.program_session prev on prev.program_id=cur.program_id and prev.session_no=cur.session_no-1
            join pbl3.survey sv on sv.session_id=prev.session_id
            join pbl3.survey_response r on r.survey_id=sv.survey_id and r.student_no=c.student_no and r.is_completed
            where r.responded_at >= (cur.session_date+cur.start_time) at time zone 'Asia/Seoul'
              and c.prev_own_content is not null)""",
        }
        for name,q in checks.items():self.probe('business:'+name,lambda c,q=q:bool(c.execute(q).fetchone()[0]))
        def atomic(c):
            app,student,mil=c.execute("select application_id,student_no,requested_mileage from public.mileage_application where status='PENDING' order by application_id limit 1").fetchone()
            before=c.execute('select cumulative_mileage from public.student where student_no=%s',(student,)).fetchone()[0]
            logs=c.execute('select count(*) from public.change_log').fetchone()[0]
            c.execute("create function pg_temp.fail_log() returns trigger language plpgsql as $$begin raise exception 'injected log failure' using errcode='23514'; end$$")
            c.execute('create trigger fail_log before insert on public.change_log for each row execute function pg_temp.fail_log()')
            self.reject(c,'select public.fn_approve_mileage_application(%s,%s)',(app,ADMIN))
            assert c.execute('select status from public.mileage_application where application_id=%s',(app,)).fetchone()[0]=='PENDING'
            assert c.execute('select cumulative_mileage from public.student where student_no=%s',(student,)).fetchone()[0]==before
            assert c.execute('select count(*) from public.change_log').fetchone()[0]==logs
            return 'injected failure restored application, aggregate and log'
        self.probe('ACID:log_failure_atomicity',atomic,'transaction')
        def rollback(c):
            app,student=c.execute("select application_id,student_no from public.mileage_application where status='PENDING' order by application_id limit 1").fetchone()
            before=c.execute('select cumulative_mileage from public.student where student_no=%s',(student,)).fetchone()[0]
            c.execute('savepoint successful_approval')
            c.execute('select public.fn_approve_mileage_application(%s,%s)',(app,ADMIN))
            c.execute('rollback to savepoint successful_approval')
            assert c.execute('select status from public.mileage_application where application_id=%s',(app,)).fetchone()[0]=='PENDING'
            assert c.execute('select cumulative_mileage from public.student where student_no=%s',(student,)).fetchone()[0]==before
        self.probe('ACID:explicit_rollback',rollback,'transaction')
        def followup_oracle(c):
            c.execute("set local statement_timeout='5s'")
            tz=ZoneInfo('Asia/Seoul');asof=datetime(2026,11,23,23,59,59,tzinfo=tz)
            start,through=c.execute('select observed_from,observed_through from pbl3.participation_coverage').fetchone()
            students={s[0]:s[1:] for s in c.execute('select student_no,admission_date,admission_type,enrollment_status,status_change_date from pbl3.student')}
            sessions=[(sid,pg,date,datetime.combine(date,tm,tzinfo=tz)) for sid,pg,date,tm in c.execute("select session_id,program_id,session_date,start_time from pbl3.program_session where session_status='COMPLETED'")]
            attended=set(c.execute("select session_id,student_no from pbl3.program_participant where attendance_status='ATTENDED'").fetchall())
            responses=c.execute('select r.response_id,r.student_no,s.program_id,r.responded_at from pbl3.survey_response r join pbl3.survey s using(survey_id) where r.is_completed').fetchall()
            def year(d):return d.year-int(d.month<3)
            for include in [True,False]:
                got={r[0]:r[1:] for r in c.execute('select * from pbl3.fn_survey_followup(%s,%s,%s)',(asof,'pbl3',include))}
                for rid,student,program,submitted in responses:
                    admitted,typ,status,changed=students[student];horizon=submitted+timedelta(days=90)
                    opportunities=[]
                    for sid,pg,date,at in sessions:
                        grade=year(date)-year(admitted)+1+(2 if typ=='TRANSFER' else 0)
                        if not (admitted<=date and 1<=grade<=4):continue
                        if status in ('ON_LEAVE','WITHDRAWN') and (changed is None or changed<=date):continue
                        if (include or pg!=program) and submitted<at<=min(horizon,asof):opportunities.append(sid)
                    expected='기록 범위 불명' if submitted<start else '관찰 기간 부족' if min(through,asof)<horizon else '후속 기회 없음' if not opportunities else '관찰 완료'
                    positive=any((sid,student) in attended for sid in opportunities) if expected=='관찰 완료' else None
                    assert got[rid]==(expected,positive,len(opportunities)),(rid,include,got[rid],expected,positive,len(opportunities))
            return {'responses':len(responses),'definitions':2,'oracle':'raw students, sessions and actual attendance; no candidate/view labels'}
        self.probe('analysis:followup_independent_oracle',followup_oracle,'analysis')

    def race(self,name,queries,verify,isolation='READ COMMITTED',stale=False):
        """Both workers have independent backend PIDs and hold snapshots before release."""
        def run():
            barrier=threading.Barrier(len(queries)); first_done=threading.Event()
            def worker(i,q,params):
                with self.connect() as c:
                    c.execute('SET TRANSACTION ISOLATION LEVEL '+isolation)
                    pid=c.execute('select pg_backend_pid()').fetchone()[0]
                    if stale:c.execute('select count(*) from public.expenditure').fetchone()
                    barrier.wait(timeout=10)
                    if stale and i:assert first_done.wait(10)
                    try:
                        c.execute(q,params);c.commit();state='committed'
                    except psycopg.Error as exc:
                        c.rollback();state=exc.sqlstate
                    finally:
                        if i==0:first_done.set()
                    return {'pid':pid,'outcome':state}
            with ThreadPoolExecutor(max_workers=len(queries)) as pool:
                fs=[pool.submit(worker,i,*q) for i,q in enumerate(queries)]
                outcomes=[f.result(timeout=30) for f in fs]
            assert len({x['pid'] for x in outcomes})==len(queries)
            assert not any(x['outcome'] in ('40P01','55P03','57014') for x in outcomes),outcomes
            with self.connect() as c:verify(c,outcomes)
            return outcomes
        self.check(name,run,'concurrency')

    def concurrency(self):
        # Separate fixtures per case; committed audit logs remain in this disposable DB.
        with self.connect() as c:
            pt=c.execute('select program_type_code from public.program_type order by 1 limit 1').fetchone()[0]
            programs=[]
            for i in range(5):
                pg=c.execute("insert into public.program(program_type_code,program_name,program_date) values(%s,%s,'2026-10-01') returning program_id",(pt,f'HARDENING_{time.time_ns()}_{i}')).fetchone()[0]
                c.execute('insert into public.mileage_criteria values(%s,10,20)',(pg,));programs.append(pg)
            apps=[c.execute("select public.fn_create_mileage_application('20230002','PROGRAM','20230002','STUDENT_REQUEST',%s,NULL,'PARTICIPATION')",(pg,)).fetchone()[0] for pg in programs]
            start=c.execute("select cumulative_mileage from public.student where student_no='20230002'").fetchone()[0]
            req=c.execute("select public.fn_create_student_info_change_request('20230002','phone_number','010-9999-0011')").fetchone()[0]
            item=c.execute('select budget_item_id from public.budget_item order by 1 limit 1').fetchone()[0]
            subject=c.execute('select subject_type_code from public.expenditure_subject_type order by 1 limit 1').fetchone()[0]
            prof=c.execute('select professor_id from public.professor order by 1 limit 1').fetchone()[0]
            exp=[]
            for i in range(3):
                project=c.execute("insert into public.budget_project(project_year,project_phase,project_name,start_date,end_date) values(2090,%s,'Hardening','2026-01-01','2026-12-31') returning project_id",(i+1,)).fetchone()[0]
                c.execute("insert into public.initial_budget(project_id,budget_item_id,initial_amount,expenditure_limit,status,created_by) values(%s,%s,100,100,'CONFIRMED',%s)",(project,item,ADMIN))
                exp.append([c.execute("select public.fn_create_expenditure(%s,%s,'2026-10-01',%s,%s,60,'race',%s)",(project,item,subject,prof,ADMIN)).fetchone()[0] for j in range(2)])
        def one(c,out):assert sum(x['outcome']=='committed' for x in out)==1,out
        self.race('race:same_mileage',[("select public.fn_approve_mileage_application(%s,%s)",(apps[0],ADMIN))]*2,one)
        def no_lost(c,out):
            assert all(x['outcome']=='committed' for x in out),out
            assert c.execute("select cumulative_mileage from public.student where student_no='20230002'").fetchone()[0]==start+30
        self.race('race:different_mileage_same_student',[("select public.fn_approve_mileage_application(%s,%s)",(x,ADMIN)) for x in apps[1:3]],no_lost)
        self.race('race:same_student_request',[("select public.fn_approve_student_info_change(%s,%s)",(req,ADMIN))]*2,one)
        self.race('race:same_expenditure',[("select public.fn_approve_expenditure(%s,%s)",(exp[0][0],ADMIN))]*2,one)
        for i,iso in enumerate(['READ COMMITTED','REPEATABLE READ'],1):
            def budget(c,out,ids=exp[i]):
                one(c,out)
                total=c.execute("select coalesce(sum(amount),0) from public.expenditure where expenditure_id=any(%s) and status='APPROVED'",(ids,)).fetchone()[0]
                assert total<=100,f'approved {total} > budget 100'
            self.race('race:budget:'+iso,[("select public.fn_approve_expenditure(%s,%s)",(x,ADMIN)) for x in exp[i]],budget,iso,stale=iso=='REPEATABLE READ')
        # PBL3 capacity is per session, including cancelled rows, matching 13_pbl3_verify.
        with self.connect() as c:
            pt=c.execute('select program_type_code from pbl3.program_type order by 1 limit 1').fetchone()[0]
            pg=c.execute("insert into pbl3.program(program_type_code,program_name,program_date,capacity,series_key) values(%s,%s,'2026-10-01',1,'hardening') returning program_id",(pt,f'Hardening {time.time_ns()}')).fetchone()[0]
            sid=c.execute("insert into pbl3.program_session(program_id,session_no,session_date,start_time,end_time,location_name,delivery_mode,session_status) values(%s,1,'2026-10-01','10:00','11:00','online','ONLINE','COMPLETED') returning session_id",(pg,)).fetchone()[0]
            students=[r[0] for r in c.execute("select student_no from pbl3.student where enrollment_status='ENROLLED' and pbl3.fn_grade_at(admission_date,admission_type,'2026-10-01') is not null order by 1 limit 2")]
        self.race('race:capacity',[("insert into pbl3.program_participant values(%s,%s,'REGISTERED','2026-09-29 10:00+09',null)",(sid,s)) for s in students],one)
        with self.connect() as c:
            row=c.execute("select s.survey_id,p.student_no,st.grade,st.dept_code from pbl3.survey s join pbl3.program_participant p using(session_id) join pbl3.student st using(student_no) where p.attendance_status='ATTENDED' and st.grade is not null and not exists(select from pbl3.survey_response r where r.survey_id=s.survey_id and r.student_no=p.student_no) limit 1").fetchone()
        q="insert into pbl3.survey_response(survey_id,student_no,grade_at_response,dept_code_at_response,responded_at,is_completed) values(%s,%s,%s,%s,'2026-11-23 10:00+09',false)"
        self.race('race:duplicate_survey',[(q,row)]*2,one)
        with self.connect() as c:
            pg=programs[3]
            survey=c.execute("insert into public.survey(program_id,survey_name,start_date,end_date) values(%s,'race','2026-10-01','2026-10-10') returning survey_id",(pg,)).fetchone()[0]
            cat=c.execute('select category_code from public.survey_question_category order by 1 limit 1').fetchone()[0]
            question=c.execute("insert into public.survey_question(survey_id,category_code,display_order,question_text,question_type,scale_max) values(%s,%s,1,'race','SCALE',5) returning question_id",(survey,cat)).fetchone()[0]
            response=c.execute("insert into public.survey_response(survey_id,student_no) values(%s,'20230002') returning response_id",(survey,)).fetchone()[0]
            c.execute('insert into public.survey_response_detail(response_id,question_id,score) values(%s,%s,3)',(response,question))
        def survey_consistent(c,out):
            one(c,out)
            complete=c.execute('select is_completed from public.survey_response where response_id=%s',(response,)).fetchone()[0]
            n=c.execute('select count(*) from public.survey_response_detail where response_id=%s',(response,)).fetchone()[0]
            assert not complete or n==1
        self.race('race:survey_complete_vs_detail_delete',[
            ('update public.survey_response set is_completed=true where response_id=%s',(response,)),
            ('delete from public.survey_response_detail where response_id=%s',(response,))],survey_consistent)

    def security(self):
        with self.connect() as c:
            present=c.execute("select to_regclass('public.db_principal') is not null and exists(select from pg_roles where rolname='swknu_app')").fetchone()[0]
        self.check('security:authenticated_identity_binding',lambda:present,'security')
        if not present:
            return
        # Actual low-privilege LOGIN connections, not SET ROLE from a superuser session.
        users={'hd_student_a':'20230001','hd_student_b':'20230002','hd_general':'90000002','hd_master':ADMIN,'hd_inactive':'20230003'}
        tag=uuid.uuid4().hex[:10]
        self.roles={label:label+'_'+tag for label in [*users,'hd_analyst']}
        with self.connect() as c:
            for label,uid in users.items():
                login=self.roles[label]
                if not c.execute('select exists(select from pg_roles where rolname=%s)',(login,)).fetchone()[0]:
                    c.execute(sql.SQL('CREATE ROLE {} LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT').format(sql.Identifier(login)))
                c.execute(sql.SQL('ALTER ROLE {} INHERIT').format(sql.Identifier(login)))
                c.execute(sql.SQL('GRANT swknu_app TO {}').format(sql.Identifier(login)))
                c.execute('insert into public.db_principal(db_role,user_id) values(%s,%s) on conflict(db_role) do update set user_id=excluded.user_id',(login,uid))
            c.execute("update public.app_user set is_active=false where user_id='20230003'")
            c.execute(sql.SQL('create role {} login').format(sql.Identifier(self.roles['hd_analyst'])))
            c.execute(sql.SQL('grant analytics_reader to {}').format(sql.Identifier(self.roles['hd_analyst'])))
        self.probe('security:unfiltered_student_select',lambda c:c.execute('select student_no from public.student').fetchall()==[('20230001',)],'security','hd_student_a')
        for tab in ['topcit_score','mileage_application','student_info_change_request']:
            self.probe('security:own_rows:'+tab,lambda c,t=tab:all(x[0]=='20230001' for x in c.execute(sql.SQL('select student_no from public.{}').format(sql.Identifier(t)))),'security','hd_student_a')
        attacks=[
          ('direct_student_update',"update public.student set cumulative_mileage=999 where student_no='20230001'"),
          ('other_request_update',"update public.student_info_change_request set new_value='x' where student_no='20230002'"),
          ('role_escalation',"insert into public.user_role(user_id,role_id) select '20230001',role_id from public.role where role_name='MASTER_ADMIN'"),
          ('binding_spoof',"update public.db_principal set user_id='90000001'"),
          ('hash_read','select password_hash from public.app_user'),
          ('log_forge',"select public.fn_write_change_log('student','20230001','UPDATE',null,null,'90000001')"),
          ('log_delete','delete from public.change_log'),
          ('log_truncate','truncate public.change_log'),
          ('set_executor','set role swknu_executor'),
          ('set_master','set role '+self.roles['hd_master']),
          ('approval_spoof',"select public.fn_approve_mileage_application((select min(application_id) from public.mileage_application where status='PENDING'),'90000001')"),
          ('request_spoof',"select public.fn_create_student_info_change_request('20230002','phone_number','010-9999-9999')"),
          ('self_approval',"select public.fn_approve_student_info_change((select min(request_id) from public.student_info_change_request),'20230001')"),
        ]
        for name,q in attacks:self.probe('security:'+name,lambda c,q=q:self.reject(c,q,states=('42501',)),'security','hd_student_a')
        def guc(c):
            c.execute("select set_config('app.user_id','90000001',true)")
            assert c.execute('select student_no from public.student').fetchall()==[('20230001',)]
        self.probe('security:guc_spoof',guc,'security','hd_student_a')
        self.probe('security:inactive_read',lambda c:c.execute('select count(*) from public.student').fetchone()[0]==0,'security','hd_inactive')
        self.probe('security:inactive_request',lambda c:self.reject(c,"select public.fn_create_student_info_change_request('20230003','phone_number','1')",states=('42501',)),'security','hd_inactive')
        self.probe('security:general_all_student_read',lambda c:c.execute('select count(*) from public.student').fetchone()[0]==32,'security','hd_general')
        self.probe('security:general_cannot_approve_mileage',lambda c:self.reject(c,"select public.fn_approve_mileage_application((select min(application_id) from public.mileage_application where status='PENDING'),'90000002')",states=('42501',)),'security','hd_general')
        for q in ['select * from public.student','select * from pbl3_truth.coef','select student_no from analytics.v_student_features','update pbl3.student set grade=1','delete from pbl3.program','select * from public.change_log']:
            self.probe('security:analyst:'+q,lambda c,q=q:self.reject(c,q,states=('42501',)),'security','hd_analyst')
        for q in ['select approved_mileage from analytics.v_student_features','select * from pbl3.v_program_cost','select * from pbl3.fn_survey_quality()']:
            self.probe('security:analyst_allowed:'+q,lambda c,q=q:len(c.execute(q).fetchall())>0,'security','hd_analyst')
        def request(c):
            rid=c.execute("select public.fn_create_student_info_change_request('20230002','phone_number','010-5555-5555')").fetchone()[0]
            assert c.execute('select new_value from public.student_info_change_request where request_id=%s',(rid,)).fetchone()[0]=='010-5555-5555'
            assert c.execute("select phone_number from public.student where student_no='20230002'").fetchone()[0]!='010-5555-5555'
        self.probe('security:legitimate_self_request',request,'security','hd_student_b')
        def q01(c):
            query=(self.source_root/'queries/Q01_student_info.sql').read_text(encoding='utf-8')
            query='\n'.join(line for line in query.splitlines() if not line.lstrip().startswith('\\'))
            query=query.replace(":'q01_student_no'","'20230001'").replace(":'q01_requester'","'20230001'")
            cursor=c.execute(query)
            permission=cursor.fetchall()
            assert len(permission)==1 and permission[0][2] is True
            assert cursor.nextset(),'Q01 must return its actual student result set too'
            rows=cursor.fetchall()
            assert len(rows)==1 and rows[0][0]=='20230001'
        self.probe('security:original_Q01_as_student',q01,'security','hd_student_a')
        def general_approval(c):
            rid=c.execute("select request_id from public.student_info_change_request where status='PENDING' order by request_id limit 1").fetchone()[0]
            c.execute("select public.fn_approve_student_info_change(%s,'90000002')",(rid,))
            assert c.execute('select status from public.student_info_change_request where request_id=%s',(rid,)).fetchone()[0]=='APPROVED'
        self.probe('security:legitimate_general_student_approval',general_approval,'security','hd_general')
        def approve(c,actor):
            app,student,points=c.execute("select application_id,student_no,requested_mileage from public.mileage_application where status='PENDING' order by application_id limit 1").fetchone()
            old=c.execute('select cumulative_mileage from public.student where student_no=%s',(student,)).fetchone()[0]
            c.execute('select public.fn_approve_mileage_application(%s,%s)',(app,actor))
            assert c.execute('select cumulative_mileage from public.student where student_no=%s',(student,)).fetchone()[0]==old+points
        self.probe('security:legitimate_master_approval',lambda c:approve(c,ADMIN),'security','hd_master')
        def shadow(c):
            c.execute('create temp table student(student_no text,cumulative_mileage int)')
            c.execute("insert into student values('20230001',-999)")
            assert c.execute("select student_no from public.student").fetchall()==[('20230001',)]
            assert c.execute('select public.fn_session_actor()').fetchone()[0]=='20230001'
        self.probe('security:temporary_table_shadow',shadow,'security','hd_student_a')
        with self.connect() as c:c.execute("update public.app_user set is_active=true where user_id='20230003'")

    def finish(self):
        if self.roles:
            with self.connect() as c:
                c.execute('delete from public.db_principal where db_role=any(%s)',(list(self.roles.values()),))
                for role in self.roles.values():c.execute(sql.SQL('drop role {}').format(sql.Identifier(role)))
        files={}
        for directory,dirs,names in os.walk(self.source_root):
            dirs[:]=[d for d in dirs if not d.startswith('.') and d not in ('verification','__pycache__')]
            for name in names:
                p=Path(directory)/name
                if p.suffix in ('.sql','.py','.js','.json','.md'):
                    files[p.relative_to(self.source_root).as_posix()]=hashlib.sha256(p.read_bytes()).hexdigest()
        report={'utc':datetime.now(timezone.utc).isoformat(),'commit':subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),
                'dirty':bool(subprocess.check_output(['git','status','--porcelain'],cwd=ROOT,text=True).strip()),
                'postgresql':self.version,'python':sys.version,'platform':platform.platform(),
                'source':'repository synthetic seed; measurements are from actual executions',
                'passed':sum(r['passed'] for r in self.results),'failed':sum(not r['passed'] for r in self.results),
                'results':self.results,'file_sha256':files,'audit_runner_sha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
        (self.out/'results.json').write_text(json.dumps(report,ensure_ascii=False,indent=2,default=str),encoding='utf-8')
        print(f"{self.out}: {report['passed']} passed, {report['failed']} failed")
        for r in self.results:
            if not r['passed']:print('FAIL',r['name'],str(r['detail'])[:180])
        return 1 if report['failed'] else 0


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--out',type=Path,required=True)
    ap.add_argument('--source-root',type=Path,default=ROOT)
    a=ap.parse_args()
    dsn=os.environ.get('HARDENING_DSN')
    if not dsn:raise SystemExit('Set HARDENING_DSN; do not put credentials in tracked files.')
    audit=Audit(dsn,a.out,a.source_root)
    for stage in [audit.metrics,audit.catalog,audit.mutations,audit.business,audit.security,audit.concurrency]:
        try:stage()
        except Exception as exc:
            audit.check('runner:'+stage.__name__,lambda exc=exc:(_ for _ in ()).throw(exc),'infrastructure')
    return audit.finish()


if __name__=='__main__':sys.exit(main())
