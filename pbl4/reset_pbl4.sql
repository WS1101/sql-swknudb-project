\encoding UTF8
\set ON_ERROR_STOP on
BEGIN;
DO $$
DECLARE guards JSONB; g RECORD;
BEGIN
    IF to_regclass('pbl4.web_pbl3_row') IS NOT NULL THEN
        -- DB 소유자의 초기화 트랜잭션 안에서만 완료 응답 보호를 중지한다.
        SELECT coalesce(jsonb_agg(jsonb_build_object(
                   'rel', tgrelid::regclass::TEXT, 'name', tgname, 'mode', tgenabled)), '[]')
          INTO guards FROM pg_trigger
         WHERE tgrelid IN ('pbl3.survey_response'::regclass, 'pbl3.survey_response_detail'::regclass)
           AND tgname IN ('trg_p3_response_guard', 'trg_p3_detail_guard') AND NOT tgisinternal;
        FOR g IN SELECT * FROM jsonb_to_recordset(guards) AS t(rel TEXT, name TEXT, mode TEXT) LOOP
            EXECUTE format('ALTER TABLE %s DISABLE TRIGGER %I', g.rel, g.name);
        END LOOP;
        DELETE FROM pbl3.survey_response_detail d USING pbl4.web_pbl3_row w
         WHERE w.kind = 'survey' AND d.response_id = w.row_id;
        DELETE FROM pbl3.survey_response r USING pbl4.web_pbl3_row w
         WHERE w.kind = 'survey' AND r.response_id = w.row_id;
        FOR g IN SELECT * FROM jsonb_to_recordset(guards) AS t(rel TEXT, name TEXT, mode TEXT) LOOP
            EXECUTE format('ALTER TABLE %s %s TRIGGER %I', g.rel,
                CASE g.mode WHEN 'D' THEN 'DISABLE' WHEN 'A' THEN 'ENABLE ALWAYS'
                            WHEN 'R' THEN 'ENABLE REPLICA' ELSE 'ENABLE' END, g.name);
        END LOOP;
        UPDATE pbl3.student s SET sms_opt_in = (c.old_value = 'true')
          FROM pbl4.web_pbl3_row w
          JOIN pbl3.student_info_change_request c ON c.request_id = w.row_id
         WHERE w.kind = 'change' AND c.field_name = 'sms_opt_in' AND c.status = 'APPROVED'
           AND s.student_no = c.student_no;
        DELETE FROM pbl3.student_info_change_request c USING pbl4.web_pbl3_row w
         WHERE w.kind = 'change' AND c.request_id = w.row_id;
    END IF;
END $$;

\ir 20_pbl4_schema.sql
\ir 21_pbl4_seed.sql
\ir 22_pbl4_functions.sql
\ir 24_pbl4_web_ops.sql

SELECT setval(pg_get_serial_sequence('pbl3.survey_response', 'response_id'),
              GREATEST((SELECT max(response_id) FROM pbl3.survey_response), 1));
SELECT setval(pg_get_serial_sequence('pbl3.student_info_change_request', 'request_id'),
              GREATEST((SELECT max(request_id) FROM pbl3.student_info_change_request), 1));

DO $$ BEGIN
    EXECUTE format('ALTER DATABASE %I SET timezone = %L', current_database(), 'Asia/Seoul');
END $$;

COMMIT;

\echo '===== pbl4 생성 결과 ====='
SELECT 'account ' || role_code AS item, count(*) FROM pbl4.app_account GROUP BY role_code
UNION ALL SELECT 'notice', count(*) FROM pbl4.notice
UNION ALL SELECT 'topcit_score', count(*) FROM pbl4.topcit_score
ORDER BY 1;
