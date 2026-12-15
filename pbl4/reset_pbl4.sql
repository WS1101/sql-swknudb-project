\encoding UTF8
\set ON_ERROR_STOP on
DO $$ BEGIN
    IF to_regclass('pbl4.web_pbl3_row') IS NOT NULL THEN
        DELETE FROM pbl3.survey_response_detail d USING pbl4.web_pbl3_row w
         WHERE w.kind = 'survey' AND d.response_id = w.row_id;
        DELETE FROM pbl3.survey_response r USING pbl4.web_pbl3_row w
         WHERE w.kind = 'survey' AND r.response_id = w.row_id;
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

\echo '===== pbl4 생성 결과 ====='
SELECT 'account ' || role_code AS item, count(*) FROM pbl4.app_account GROUP BY role_code
UNION ALL SELECT 'notice', count(*) FROM pbl4.notice
UNION ALL SELECT 'topcit_score', count(*) FROM pbl4.topcit_score
ORDER BY 1;
