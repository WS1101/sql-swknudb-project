"""Verify PBL4 against hardened PBL3 in an existing disposable hardening_* DB."""
from __future__ import annotations

import argparse
from html.parser import HTMLParser
import json
import os
from pathlib import Path
import re
import subprocess
import sys

import psycopg
from psycopg.conninfo import conninfo_to_dict

ROOT = Path(__file__).resolve().parents[2]


class Scripts(HTMLParser):
    def __init__(self):
        super().__init__()
        self.active = False
        self.items = []

    def handle_starttag(self, tag, attrs):
        if tag == 'script':
            self.active = not dict(attrs).get('src')
            if self.active:
                self.items.append('')

    def handle_endtag(self, tag):
        if tag == 'script':
            self.active = False

    def handle_data(self, data):
        if self.active:
            self.items[-1] += data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--source-root', type=Path, default=ROOT)
    args = parser.parse_args()
    source, out = args.source_root.resolve(), args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    dsn = os.environ.get('HARDENING_DSN')
    if not dsn:
        raise SystemExit('Set HARDENING_DSN to a disposable hardening_* database.')
    with psycopg.connect(dsn) as conn:
        database = conn.execute('SELECT current_database()').fetchone()[0]
        if not database.startswith('hardening_'):
            raise SystemExit('Only a disposable hardening_* database is accepted.')
    psql_env = os.environ.copy()
    env_names = {'dbname': 'PGDATABASE', 'password': 'PGPASSWORD', 'application_name': 'PGAPPNAME',
                 'target_session_attrs': 'PGTARGETSESSIONATTRS', 'channel_binding': 'PGCHANNELBINDING'}
    psql_env.update({env_names.get(key, 'PG' + key.upper()): value
                     for key, value in conninfo_to_dict(dsn).items()})
    psql_env['PGCLIENTENCODING'] = 'UTF8'

    checks = []

    def record(name, condition=True):
        if not condition:
            raise AssertionError(name)
        checks.append({'name': name, 'passed': True})

    def psql(name, path, expected_error=None):
        result = subprocess.run(['psql', '-X', '-w', '-v', 'ON_ERROR_STOP=1', '-f', str(source / path)],
                                cwd=source, env=psql_env, capture_output=True, encoding='utf-8')
        log = result.stdout + '\n' + result.stderr
        (out / (name + '.txt')).write_text(log, encoding='utf-8')
        ok = result.returncode != 0 and expected_error in log if expected_error else result.returncode == 0
        if not ok:
            raise AssertionError(f'{name}: {log[-1800:]}')
        record(name)
        return log

    def guard_state(conn):
        return conn.execute("SELECT tgname,tgenabled FROM pg_trigger WHERE tgname IN "
                            "('trg_p3_response_guard','trg_p3_detail_guard') ORDER BY tgname").fetchall()

    def survey_state(conn):
        result = []
        for table in ('survey_response', 'survey_response_detail'):
            result.append(conn.execute(
                f"SELECT md5(coalesce(string_agg(md5(to_jsonb(t)::text),'' ORDER BY to_jsonb(t)::text),'')) "
                f"FROM pbl3.{table} t").fetchone()[0])
        return result

    try:
        psql('install', 'pbl4/reset_pbl4.sql')
        log = psql('sql_tests', 'pbl4/23_pbl4_test.sql')
        sql_checks = len(re.findall(r'NOTICE:\s+T\w* \uD1B5\uACFC', log))
        record('all_18_pbl4_sql_checks', sql_checks == 18)
        with psycopg.connect(dsn) as conn:
            before_guards = guard_state(conn)
            record('completion_guards_enabled', len(before_guards) == 2 and all(mode == 'O' for _, mode in before_guards))
            record('seed_responses_completed', conn.execute(
                "SELECT count(*)>0 AND bool_and(r.is_completed) FROM pbl4.web_pbl3_row w "
                "JOIN pbl3.survey_response r ON r.response_id=w.row_id WHERE w.kind='survey'").fetchone()[0])
            before_rows = survey_state(conn)
            conn.execute("CREATE FUNCTION pbl3.fn_web_reset_rollback_probe() RETURNS trigger LANGUAGE plpgsql "
                         "AS $$ BEGIN RAISE EXCEPTION 'web reset rollback probe'; END $$")
            conn.execute('CREATE TRIGGER trg_web_reset_rollback_probe BEFORE DELETE ON pbl3.survey_response '
                         'FOR EACH ROW EXECUTE FUNCTION pbl3.fn_web_reset_rollback_probe()')
        try:
            psql('reset_rollback', 'pbl4/reset_pbl4.sql', expected_error='web reset rollback probe')
            with psycopg.connect(dsn) as conn:
                record('failed_reset_preserves_responses', survey_state(conn) == before_rows)
                record('failed_reset_restores_guards', guard_state(conn) == before_guards)
        finally:
            with psycopg.connect(dsn) as conn:
                conn.execute('DROP TRIGGER IF EXISTS trg_web_reset_rollback_probe ON pbl3.survey_response')
                conn.execute('DROP FUNCTION IF EXISTS pbl3.fn_web_reset_rollback_probe()')

        psql('repeat_reset', 'pbl4/reset_pbl4.sql')
        psql('repeat_sql_tests', 'pbl4/23_pbl4_test.sql')
        with psycopg.connect(dsn) as conn:
            record('successful_reset_restores_guards', guard_state(conn) == before_guards)
            for table, key in [('survey_response', 'response_id'), ('survey_response_detail', 'response_id')]:
                try:
                    with conn.transaction():
                        conn.execute(f'DELETE FROM pbl3.{table} WHERE {key}=(SELECT min(response_id) '
                                     'FROM pbl3.survey_response WHERE is_completed)')
                        raise AssertionError('Completed response deletion was accepted')
                except psycopg.errors.CheckViolation:
                    record('completed_' + table + '_protected')

        os.environ.update(DATABASE_URL=dsn, PGCLIENTENCODING='UTF8')
        sys.path.insert(0, str(source / 'web'))
        import app as web
        web.app.config.update(TESTING=True)
        inline_scripts = []

        for driver in ('psycopg2', 'psql'):
            web.db.DRIVER = driver

            def page(client, path, expected=200):
                response = client.get(path)
                record(f'{driver}:GET:{path}:{expected}', response.status_code == expected)
                if expected == 200:
                    scripts = Scripts()
                    scripts.feed(response.get_data(as_text=True))
                    inline_scripts.extend(scripts.items)
                return response

            def login(client, login_id):
                page(client, '/login')
                with client.session_transaction() as session:
                    csrf = session['csrf']
                response = client.post('/login', data={'csrf': csrf, 'login_id': login_id, 'password': 'demo1234'})
                record(f'{driver}:login:{login_id}', response.status_code == 302)

            with web.app.test_client() as client:
                page(client, '/healthz')
                page(client, '/')
                page(client, '/my', 302)
                login(client, '202408015')
                for path in ('/my', '/my/profile', '/my/surveys'):
                    page(client, path)
                page(client, '/admin', 403)
                record(f'{driver}:csrf_rejected', client.post('/my/profile', data={'email': 'probe@example.com'}).status_code == 400)
                with client.session_transaction() as session:
                    csrf = session['csrf']
                response = client.post('/my/profile', data={'csrf': csrf, 'email': driver + '@example.com'})
                record(f'{driver}:profile_update', response.status_code == 302)
                page(client, '/logout', 302)
            with web.app.test_client() as client:
                login(client, 'prof.swe')
                page(client, '/prof')
                page(client, '/admin', 403)
            with web.app.test_client() as client:
                login(client, 'admin')
                for tab in ('overview', 'satisfaction', 'outcome', 'finance', 'register', 'changes'):
                    page(client, '/admin?tab=' + tab)
                page(client, '/admin?tab=student&no=202408015')

        result = subprocess.run(['node', '-e', "const fs=require('node:fs'),vm=require('node:vm');"
                                 "for(const s of JSON.parse(fs.readFileSync(0,'utf8')))new vm.Script(s);"],
                                input=json.dumps(inline_scripts), capture_output=True, encoding='utf-8')
        record('rendered_inline_javascript', result.returncode == 0)
        psql('final_reset', 'pbl4/reset_pbl4.sql')
    except Exception as error:
        checks.append({'name': 'integration_failure', 'passed': False, 'detail': str(error)})
    report = {'database': database, 'passed': sum(c['passed'] for c in checks),
              'failed': sum(not c['passed'] for c in checks), 'checks': checks}
    (out / 'results.json').write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
    print(f"PBL4 integration: {report['passed']} passed, {report['failed']} failed")
    if report['failed']:
        print(checks[-1]['detail'])
    return int(report['failed'] > 0)


if __name__ == '__main__':
    sys.exit(main())
