"""Catalog-driven read-only audit. No business row values or credentials are exported."""
import argparse
import json
import os
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
try:
    import psycopg
except ImportError:
    sys.path.insert(0, str(ROOT / '.local/python'))
    import psycopg
from psycopg import sql
from psycopg.rows import dict_row

CATALOG = """
SELECT c.oid, n.nspname AS schema, c.relname AS name, c.relkind,
 obj_description(c.oid,'pg_class') AS comment,c.relrowsecurity AS rls,c.relforcerowsecurity AS force_rls,
 (SELECT jsonb_agg(jsonb_build_object('name',a.attname,'number',a.attnum,
 'type',format_type(a.atttypid,a.atttypmod),'type_oid',a.atttypid,'notnull',a.attnotnull,
 'identity',a.attidentity,'generated',a.attgenerated,'default',pg_get_expr(d.adbin,d.adrelid),
 'comment',col_description(c.oid,a.attnum)) ORDER BY a.attnum)
 FROM pg_attribute a LEFT JOIN pg_attrdef d ON d.adrelid=a.attrelid AND d.adnum=a.attnum
 WHERE a.attrelid=c.oid AND a.attnum>0 AND NOT a.attisdropped) AS columns,
 (SELECT coalesce(jsonb_agg(jsonb_build_object('name',x.conname,'type',x.contype,
 'validated',x.convalidated,'deferrable',x.condeferrable,'deferred',x.condeferred,
 'definition',pg_get_constraintdef(x.oid),'expression',pg_get_expr(x.conbin,x.conrelid),
 'keys',x.conkey,'ref_keys',x.confkey,'ref_oid',x.confrelid,'match',x.confmatchtype,
 'delete',x.confdeltype,'update',x.confupdtype) ORDER BY x.conname),'[]'::jsonb)
 FROM pg_constraint x WHERE x.conrelid=c.oid) AS constraints,
 (SELECT coalesce(jsonb_agg(jsonb_build_object('name',ic.relname,'valid',i.indisvalid,
 'ready',i.indisready,'unique',i.indisunique,'primary',i.indisprimary,
 'nulls_not_distinct',i.indnullsnotdistinct,'keys',i.indkey::text,
 'key_count',i.indnkeyatts,'definition',pg_get_indexdef(i.indexrelid),
 'predicate',pg_get_expr(i.indpred,i.indrelid)) ORDER BY ic.relname),'[]'::jsonb)
 FROM pg_index i JOIN pg_class ic ON ic.oid=i.indexrelid WHERE i.indrelid=c.oid) AS indexes,
 (SELECT coalesce(jsonb_agg(jsonb_build_object('name',t.tgname,'enabled',t.tgenabled,
 'definition',pg_get_triggerdef(t.oid),'function',t.tgfoid::regprocedure::text)
 ORDER BY t.tgname),'[]'::jsonb) FROM pg_trigger t WHERE t.tgrelid=c.oid AND NOT t.tgisinternal) AS triggers,
 (SELECT coalesce(jsonb_agg(jsonb_build_object('name',t.tgname,'enabled',t.tgenabled,
 'definition',pg_get_triggerdef(t.oid)) ORDER BY t.tgname),'[]'::jsonb)
 FROM pg_trigger t WHERE t.tgrelid=c.oid AND t.tgisinternal) AS internal_triggers
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE c.relkind IN ('r','p','f','m') AND n.nspname NOT IN ('pg_catalog','information_schema')
 AND n.nspname !~ '^pg_toast' ORDER BY n.nspname,c.relname
"""

def main():
    p=argparse.ArgumentParser()
    p.add_argument('--dsn-file', type=Path)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--sql-output', type=Path, required=True)
    p.add_argument('--label', default='unclassified-readonly-target')
    a=p.parse_args()
    dsn=a.dsn_file.read_text().strip() if a.dsn_file else os.environ['AUDIT_DATABASE_URL']
    a.output.mkdir(parents=True, exist_ok=True)
    checks=[]
    emitted=[]
    with psycopg.connect(dsn,connect_timeout=5,row_factory=dict_row,
            options='-c default_transaction_read_only=on -c statement_timeout=120000 -c lock_timeout=3000') as conn:
        conn.execute('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY')
        conn.execute("SET LOCAL search_path=pg_catalog,public")
        context=conn.execute("select version() version,current_setting('transaction_read_only') read_only,current_setting('session_replication_role') replication_role,current_timestamp inspected_at").fetchone()
        context['target_label']=a.label
        catalog=conn.execute(CATALOG).fetchall()
        # OIDs inside jsonb_build_object arrive as strings on this installation,
        # while the top-level oid column arrives as an integer.
        by_oid={str(t['oid']):t for t in catalog}
        def run(table,kind,name,query):
            text=query.as_string(conn) if isinstance(query,sql.Composable) else query
            emitted.append('-- '+table+' / '+kind+' / '+name+'\n'+text+';')
            try:
                with conn.transaction():
                    count=conn.execute(query).fetchone()['violations']
                checks.append(dict(table=table,kind=kind,name=name,violations=count,status='PASS' if count==0 else 'FAIL',sql=text))
            except psycopg.Error as e:
                checks.append(dict(table=table,kind=kind,name=name,violations=None,status='NOT VERIFIED',sqlstate=e.sqlstate,sql=text))
        for t in catalog:
            table=t['schema']+'.'+t['name'];ident=sql.Identifier(t['schema'],t['name'])
            t['rows']=conn.execute(sql.SQL('SELECT count(*) n FROM {}').format(ident)).fetchone()['n']
            cols={x['number']:x for x in t['columns']}
            if t['relkind']=='m': continue
            for col in t['columns']:
                if col['notnull']:
                    run(table,'NOT NULL',col['name'],sql.SQL('SELECT count(*) violations FROM {} WHERE {} IS NULL').format(ident,sql.Identifier(col['name'])))
            for c in t['constraints']:
                if c['type']=='c':
                    run(table,'CHECK',c['name'],sql.SQL('SELECT count(*) violations FROM {} WHERE ({}) IS FALSE').format(ident,sql.SQL(c['expression'])))
                if c['type']=='f':
                    ref=by_oid.get(str(c['ref_oid']))
                    if ref is None:
                        checks.append(dict(table=table,kind='FK',name=c['name'],status='NOT VERIFIED',violations=None,sql='Referenced relation was not enumerated'))
                        continue
                    rcols={x['number']:x for x in ref['columns']}
                    required=sql.SQL(' AND ').join(sql.SQL('s.{} IS NOT NULL').format(sql.Identifier(cols[k]['name'])) for k in c['keys'])
                    equal=sql.SQL(' AND ').join(sql.SQL('s.{}=p.{}').format(sql.Identifier(cols[k]['name']),sql.Identifier(rcols[r]['name'])) for k,r in zip(c['keys'],c['ref_keys']))
                    run(table,'FK',c['name'],sql.SQL('SELECT count(*) violations FROM {} s WHERE {} AND NOT EXISTS (SELECT 1 FROM {} p WHERE {})').format(ident,required,sql.Identifier(ref['schema'],ref['name']),equal))
                    c['type_match']=all(cols[k]['type_oid']==rcols[r]['type_oid'] for k,r in zip(c['keys'],c['ref_keys']))
            for idx in t['indexes']:
                if not idx['unique']:continue
                keys=[int(x) for x in idx['keys'].split()][:idx['key_count']]
                if 0 in keys:
                    checks.append(dict(table=table,kind='UNIQUE',name=idx['name'],status='NOT VERIFIED',violations=None,sql='expression index requires manual check'));continue
                names=[sql.Identifier(cols[k]['name']) for k in keys]
                predicate=sql.SQL(idx['predicate'] or 'true')
                nonnull=sql.SQL('true') if idx['nulls_not_distinct'] else sql.SQL(' AND ').join(sql.SQL('{} IS NOT NULL').format(n) for n in names)
                run(table,'PK' if idx['primary'] else 'UNIQUE',idx['name'],sql.SQL('SELECT count(*) violations FROM (SELECT {} FROM {} WHERE ({}) AND ({}) GROUP BY {} HAVING count(*)>1) d').format(sql.SQL(',').join(names),ident,predicate,nonnull,sql.SQL(',').join(names)))
            t['primary_key_present']=any(c['type']=='p' for c in t['constraints'])
        views=conn.execute("select schemaname,viewname,definition from pg_views where schemaname not in ('pg_catalog','information_schema') order by 1,2").fetchall()
        funcs=conn.execute("select n.nspname schema,p.proname name,pg_get_function_identity_arguments(p.oid) args,p.prosecdef security_definer,p.provolatile volatility,p.proconfig config from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname in ('public','analytics','pbl3','pbl3_truth') and not exists(select 1 from pg_depend d where d.objid=p.oid and d.deptype='e') order by 1,2").fetchall()
        roles=conn.execute("select rolname,rolsuper,rolcanlogin,rolbypassrls from pg_roles where rolname !~ '^pg_' order by 1").fetchall()
        conn.rollback()
    for file,value in [('catalog.json',dict(context=context,tables=catalog,views=views,functions=funcs,roles=roles)),('generic_results.json',checks)]:
        (a.output/file).write_text(json.dumps(value,ensure_ascii=False,indent=2,default=str),encoding='utf8')
    a.sql_output.write_text('\\set ON_ERROR_STOP on\nBEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;\nSET LOCAL statement_timeout=\'120s\';\nSET LOCAL lock_timeout=\'3s\';\nSET LOCAL search_path=pg_catalog,public;\n'+ '\n\n'.join(emitted)+'\nROLLBACK;\n',encoding='utf8')
    print(json.dumps(dict(tables=sum(t['relkind']!='m' for t in catalog),materialized_views=sum(t['relkind']=='m' for t in catalog),checks=len(checks),failed=sum(c['status']=='FAIL' for c in checks),not_verified=sum(c['status']=='NOT VERIFIED' for c in checks))))

if __name__=='__main__':main()
