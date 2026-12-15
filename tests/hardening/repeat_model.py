"""Repeat the existing model run and compare inputs, metrics and all stored results."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import psycopg
from psycopg import sql
from psycopg.conninfo import conninfo_to_dict

ROOT=Path(__file__).resolve().parents[2]


def fingerprint(c):
    run=c.execute('select max(run_id) from pbl3.p2_model_run').fetchone()[0]
    assert run is not None,'Train the first model before checking repeatability'
    rows={}
    for t in ['p2_model_run','p2_effect','p2_session_factor','p2_slot_forecast']:
        q=sql.SQL("select md5(string_agg(md5((to_jsonb(t)-'run_id'-'created_at')::text),'' order by (to_jsonb(t)-'run_id'-'created_at')::text)) from pbl3.{} t where run_id=%s").format(sql.Identifier(t))
        rows[t]=c.execute(q,(run,)).fetchone()[0]
    return rows


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--workdir',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
    dsn=os.environ['HARDENING_DSN'];db=conninfo_to_dict(dsn)['dbname'];assert db.startswith('hardening_')
    def inputs():return {name:hashlib.sha256((a.workdir/name).read_bytes()).hexdigest() for name in ['candidate.csv','whatif.csv']}
    with psycopg.connect(dsn) as c:before=fingerprint(c)
    old_inputs=inputs()
    r=subprocess.run([sys.executable,str(ROOT/'pbl3/p2/participation_model.py'),'--db',db,'--workdir',str(a.workdir)],cwd=ROOT,capture_output=True,encoding='utf-8')
    a.out.mkdir(parents=True,exist_ok=True);(a.out/'model_repeat.txt').write_text(r.stdout+'\n'+r.stderr,encoding='utf-8');r.check_returncode()
    with psycopg.connect(dsn) as c:after=fingerprint(c)
    result={'input_csv_identical':old_inputs==inputs(),'metrics_coefficients_forecasts_identical':before==after,
            'inputs_sha256':inputs(),'first_result_hashes':before,'second_result_hashes':after,
            'model_source_sha256':hashlib.sha256((ROOT/'pbl3/p2/participation_model.py').read_bytes()).hexdigest()}
    (a.out/'model_repeatability.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
    assert result['input_csv_identical'] and result['metrics_coefficients_forecasts_identical'],result
    print('Ordered inputs, validation metrics, coefficients and every forecast are identical on repeat.')


if __name__=='__main__':main()
