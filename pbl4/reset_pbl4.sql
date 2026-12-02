\encoding UTF8
\set ON_ERROR_STOP on
-- reset_pbl4.sql : 웹 서비스용 pbl4 스키마 생성 (pbl3이 먼저 있어야 함)
--   psql -d swknu_db -f pbl3/reset_pbl3.sql          (약 40초, pbl3 데이터)
--   bash pbl3/p2/run_participation.sh                  (관리자 '회차 일정' 추천 시간대, 선택)
--   psql -d swknu_db -f pbl4/reset_pbl4.sql           (약 5초)
--   psql -d swknu_db -f pbl4/23_pbl4_test.sql         (접근 제어 검사)
-- 이전 데모에서 웹이 pbl3 테이블(설문·회원정보 변경)에 넣은 행을 먼저 지운다 (pbl4 drop 전에).
DO $$ BEGIN
    IF to_regclass('pbl4.web_pbl3_row') IS NOT NULL THEN
        DELETE FROM pbl3.survey_response_detail d USING pbl4.web_pbl3_row w
         WHERE w.kind = 'survey' AND d.response_id = w.row_id;
        DELETE FROM pbl3.survey_response r USING pbl4.web_pbl3_row w
         WHERE w.kind = 'survey' AND r.response_id = w.row_id;
        -- 승인되어 pbl3.student 에 반영된 web 변경을 원래 값으로 되돌린 뒤 요청 행 삭제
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

-- pbl3 IDENTITY 시퀀스를 현재 최대값으로 올려, 웹 삽입이 기존 id와 겹치지 않게 한다 (pbl3 데이터는 그대로).
SELECT setval(pg_get_serial_sequence('pbl3.survey_response', 'response_id'),
              GREATEST((SELECT max(response_id) FROM pbl3.survey_response), 1));
SELECT setval(pg_get_serial_sequence('pbl3.student_info_change_request', 'request_id'),
              GREATEST((SELECT max(request_id) FROM pbl3.student_info_change_request), 1));

-- 로그인·신청 기록 시각을 한국 시간으로 (Render 등 서버 기본값은 UTC). 다음 접속부터 적용
DO $$ BEGIN
    EXECUTE format('ALTER DATABASE %I SET timezone = %L', current_database(), 'Asia/Seoul');
END $$;

\echo '===== pbl4 생성 결과 ====='
SELECT 'account ' || role_code AS item, count(*) FROM pbl4.app_account GROUP BY role_code
UNION ALL SELECT 'notice', count(*) FROM pbl4.notice
UNION ALL SELECT 'topcit_score', count(*) FROM pbl4.topcit_score
ORDER BY 1;
