"""Read the complete source tree, record dependencies/document provenance and DBML."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import zipfile
import xml.etree.ElementTree as ET
import psycopg

ROOT=Path(__file__).resolve().parents[2]


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--out',type=Path,required=True);p.add_argument('--source-root',type=Path,default=ROOT);a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True);root=a.source_root.resolve()
    inventory=[];includes=[];documents=[]
    for directory,dirs,names in os.walk(root):
        dirs[:]=[d for d in dirs if not d.startswith('.') and d not in ('verification','__pycache__')]
        for name in sorted(names):
            f=Path(directory)/name;rel=f.relative_to(root).as_posix()
            if f.suffix not in ('.md','.sql','.py','.js','.json','.docx','.pdf'):continue
            record={'path':rel,'sha256':hashlib.sha256(f.read_bytes()).hexdigest(),'bytes':f.stat().st_size}
            if f.suffix in ('.md','.sql','.py','.js','.json'):
                text=f.read_text(encoding='utf-8-sig');record['lines']=len(text.splitlines())
                if f.suffix=='.sql':
                    record['objects']=re.findall(r'(?i)CREATE\s+(?:OR REPLACE\s+)?(TABLE|FUNCTION|VIEW|MATERIALIZED VIEW|TRIGGER)\s+([\w.]+)',text)
                    record['references']=sorted(set(re.findall(r'(?i)REFERENCES\s+([\w.]+)',text)))
                    for target in re.findall(r'(?m)^\\ir\s+([^\r\n]+)',text):
                        child=(f.parent/target.strip().strip("'\"")).resolve()
                        includes.append({'from':rel,'to':child.relative_to(root).as_posix(),'exists':child.exists()})
                if f.suffix=='.py':record['imports']=sorted(set(re.findall(r'(?m)^(?:from|import)\s+([\w.]+)',text)))
                if f.suffix=='.js':record['data_files']=re.findall(r"data:\s*'([^']+)'",text)
                if f.suffix=='.json':
                    obj=json.loads(text);record['top_level_keys']=list(obj) if isinstance(obj,dict) else None
                    record['arrays']={k:len(v) for k,v in obj.items() if isinstance(v,list)} if isinstance(obj,dict) else {'root':len(obj)}
                if f.suffix=='.md':documents.append({'path':rel,'characters':len(text),'read':True})
            elif f.suffix=='.docx':
                with zipfile.ZipFile(f) as z:
                    doc=ET.fromstring(z.read('word/document.xml'));text='\n'.join(doc.itertext())
                documents.append({'path':rel,'characters':len(text),'parser':'zipfile/ElementTree','read':True})
            elif f.suffix=='.pdf':
                try:
                    import pymupdf
                    with pymupdf.open(f) as d:text='\n'.join(page.get_text() for page in d);pages=len(d)
                    documents.append({'path':rel,'characters':len(text),'pages':pages,'parser':'PyMuPDF','read':True})
                except ImportError:documents.append({'path':rel,'read':False,'reason':'Optional PyMuPDF not installed; retained document SHA256'})
            inventory.append(record)
    assert all(x['exists'] for x in includes),[x for x in includes if not x['exists']]
    report={'files':inventory,'psql_includes':includes,'documents':documents,'notes':[
        'public/analytics are mission 2; pbl3/pbl3_truth are independent mission 3 schemas.',
        'docs/tabs/budget.js uses embedded illustrative values; budget.json is a separate DB export.',
        'Static Pages do not authenticate users; students.json contains synthetic records only.'
    ]}
    (a.out/'source_inventory.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
    dsn=os.environ.get('HARDENING_DSN')
    if dsn:
        with psycopg.connect(dsn) as c:
            c.read_only=True;lines=['// Generated from the actual PostgreSQL catalog.']
            for ns,t,oid in c.execute("select n.nspname,c.relname,c.oid from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname in ('public','pbl3','pbl3_truth') and c.relkind='r' order by 1,2"):
                lines.append(f'Table {ns}.{t} {{')
                pk=[r[0] for r in c.execute("select a.attname from pg_constraint k cross join lateral unnest(k.conkey) with ordinality v(attnum,pos) join pg_attribute a on a.attrelid=k.conrelid and a.attnum=v.attnum where k.conrelid=%s and k.contype='p' order by v.pos",(oid,))]
                for name,typ,nonnull in c.execute('select attname,format_type(atttypid,atttypmod),attnotnull from pg_attribute where attrelid=%s and attnum>0 and not attisdropped order by attnum',(oid,)):
                    flags=(['pk'] if pk==[name] else [])+(['not null'] if nonnull else [])
                    lines.append(f'  {name} "{typ}"'+(' ['+', '.join(flags)+']' if flags else ''))
                if len(pk)>1:lines.append('  indexes { ('+', '.join(pk)+') [pk] }')
                lines.append('}')
            for ns,t,pns,pt,cols,pcols in c.execute("""select n.nspname,t.relname,pn.nspname,p.relname,
                array(select a.attname from unnest(k.conkey) with ordinality v(attnum,pos) join pg_attribute a on a.attrelid=k.conrelid and a.attnum=v.attnum order by v.pos),
                array(select a.attname from unnest(k.confkey) with ordinality v(attnum,pos) join pg_attribute a on a.attrelid=k.confrelid and a.attnum=v.attnum order by v.pos)
                from pg_constraint k join pg_class t on t.oid=k.conrelid join pg_namespace n on n.oid=t.relnamespace
                join pg_class p on p.oid=k.confrelid join pg_namespace pn on pn.oid=p.relnamespace
                where k.contype='f' and n.nspname in ('public','pbl3','pbl3_truth') order by 1,2,k.conname"""):
                left=cols[0] if len(cols)==1 else '('+', '.join(cols)+')';right=pcols[0] if len(pcols)==1 else '('+', '.join(pcols)+')'
                lines.append(f'Ref: {ns}.{t}.{left} > {pns}.{pt}.{right}')
            (a.out/'schema.dbml').write_text('\n'.join(lines)+'\n',encoding='utf-8')
    print(f'Read {len(inventory)} sources, {len(documents)} documents and {len(includes)} psql dependency links.')


if __name__=='__main__':main()
