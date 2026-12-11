\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout='120s';
SET LOCAL lock_timeout='3s';
SET LOCAL search_path=pg_catalog,public;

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
;
ROLLBACK;
