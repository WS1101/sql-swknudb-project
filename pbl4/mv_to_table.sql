\encoding UTF8
\set ON_ERROR_STOP on
BEGIN;

DO $$
DECLARE extra TEXT;
BEGIN
    SELECT string_agg(DISTINCT v.oid::regclass::TEXT, ', ') INTO extra
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid
      JOIN pg_class v ON v.oid = r.ev_class
     WHERE d.refobjid IN ('pbl3.mv_candidate'::regclass, 'pbl3.mv_p2_whatif'::regclass)
       AND v.oid NOT IN ('pbl3.mv_candidate'::regclass, 'pbl3.mv_p2_whatif'::regclass,
                         'pbl3.v_session_overview'::regclass, 'pbl3.v_p2_recommendation'::regclass);
    IF extra IS NOT NULL THEN
        RAISE EXCEPTION 'mv_to_table: 예상하지 못한 의존 객체 %. 이 스크립트에 추가해야 합니다.', extra;
    END IF;
END $$;

CREATE TEMP TABLE _views AS
SELECT c.oid::regclass::TEXT AS name, pg_get_viewdef(c.oid, TRUE) AS def,
       obj_description(c.oid, 'pg_class') AS cmt,
       CASE c.relname WHEN 'v_session_overview' THEN 1 ELSE 2 END AS ord
  FROM pg_class c
 WHERE c.oid IN ('pbl3.v_session_overview'::regclass, 'pbl3.v_p2_recommendation'::regclass);

CREATE TEMP TABLE _indexes AS
SELECT pg_get_indexdef(indexrelid) AS def
  FROM pg_index WHERE indrelid IN ('pbl3.mv_candidate'::regclass, 'pbl3.mv_p2_whatif'::regclass);

CREATE TEMP TABLE _comments AS
SELECT 'pbl3.mv_candidate' AS name, obj_description('pbl3.mv_candidate'::regclass, 'pg_class') AS cmt
UNION ALL
SELECT 'pbl3.mv_p2_whatif', obj_description('pbl3.mv_p2_whatif'::regclass, 'pg_class');

CREATE TABLE pbl3._t_candidate AS SELECT * FROM pbl3.mv_candidate;
CREATE TABLE pbl3._t_whatif    AS SELECT * FROM pbl3.mv_p2_whatif;

DROP MATERIALIZED VIEW pbl3.mv_candidate CASCADE;   -- mv_p2_whatif, 뷰 2개도 같이 지워짐
DROP MATERIALIZED VIEW IF EXISTS pbl3.mv_p2_whatif CASCADE;

ALTER TABLE pbl3._t_candidate RENAME TO mv_candidate;
ALTER TABLE pbl3._t_whatif    RENAME TO mv_p2_whatif;

DO $$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT def FROM _indexes LOOP EXECUTE r.def; END LOOP;
    FOR r IN SELECT * FROM _views ORDER BY ord LOOP
        EXECUTE format('CREATE VIEW %s AS %s', r.name, r.def);
        IF r.cmt IS NOT NULL THEN EXECUTE format('COMMENT ON VIEW %s IS %L', r.name, r.cmt); END IF;
    END LOOP;
    FOR r IN SELECT * FROM _comments LOOP
        EXECUTE format('COMMENT ON TABLE %s IS %L', r.name,
                       coalesce(r.cmt || ' ', '') || '[원격 배포본: PC에서 계산한 결과를 표로 옮김. 다시 계산하려면 PC에서 push_remote.sh 재실행]');
    END LOOP;
END $$;

ANALYZE pbl3.mv_candidate;
ANALYZE pbl3.mv_p2_whatif;
COMMIT;
