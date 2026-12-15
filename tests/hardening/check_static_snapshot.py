"""Check the published satisfaction snapshot against SQL and a fresh model run."""
from __future__ import annotations
import argparse
import json
import math
import os
from pathlib import Path
import psycopg

ROOT=Path(__file__).resolve().parents[2]


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--model',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
    snapshot=json.loads((ROOT/'docs/data/satisfaction.json').read_text(encoding='utf-8'))
    model=json.loads(a.model.read_text(encoding='utf-8'))
    with psycopg.connect(os.environ['HARDENING_DSN']) as c:
        c.read_only=True;c.execute('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ')
        cursor=c.execute('select * from pbl3.fn_survey_summary()');columns=[x.name for x in cursor.description]
        actual={row[0]:dict(zip(columns,row)) for row in cursor.fetchall()}
        for program in snapshot['programs']:
            for key,value in program.items():
                if key not in actual[program['program_id']]:continue
                observed=actual[program['program_id']][key]
                numeric=isinstance(value,(int,float)) and observed is not None
                assert observed==value or (numeric and math.isclose(float(observed),value,abs_tol=1e-10)),(program['program_id'],key,observed,value)
        valid=c.execute('select count(*) from pbl3.fn_survey_quality() where is_latest and is_valid').fetchone()[0]
        assert valid==snapshot['quality']['response_count']==sum(x['response_count'] for x in snapshot['quality']['types'])
    assert len(snapshot['model']['metrics'])==len(model['metrics'])
    for old,new in zip(snapshot['model']['metrics'],model['metrics']):
        assert old['model']==new['model']
        for field in ['accuracy','precision','recall','f1','roc_auc']:
            assert math.isclose(old[field],new[field],abs_tol=1e-6),(new['model'],field)
    proof={'programs_matched':len(snapshot['programs']),'valid_responses_matched':valid,'model_metrics_reproduced':True,
           'student_overlap':model['student_overlap'],'input':'published snapshot vs live SQL and fresh recovered model'}
    a.out.parent.mkdir(parents=True,exist_ok=True);a.out.write_text(json.dumps(proof,indent=2),encoding='utf-8');print(json.dumps(proof))


if __name__=='__main__':main()
