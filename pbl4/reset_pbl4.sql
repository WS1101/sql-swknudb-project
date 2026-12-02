\encoding UTF8
\set ON_ERROR_STOP on
-- reset_pbl4.sql : 웹 서비스용 pbl4 스키마 생성 (pbl3이 먼저 있어야 함)
--   psql -d swknu_db -f pbl3/reset_pbl3.sql          (약 40초, pbl3 데이터)
--   bash pbl3/p2/run_participation.sh                  (관리자 '회차 일정' 추천 시간대, 선택)
--   psql -d swknu_db -f pbl4/reset_pbl4.sql           (약 5초)
--   psql -d swknu_db -f pbl4/23_pbl4_test.sql         (접근 제어 검사)
\ir 20_pbl4_schema.sql
\ir 21_pbl4_seed.sql
\ir 22_pbl4_functions.sql

-- 로그인·신청 기록 시각을 한국 시간으로 (Render 등 서버 기본값은 UTC). 다음 접속부터 적용
DO $$ BEGIN
    EXECUTE format('ALTER DATABASE %I SET timezone = %L', current_database(), 'Asia/Seoul');
END $$;

\echo '===== pbl4 생성 결과 ====='
SELECT 'account ' || role_code AS item, count(*) FROM pbl4.app_account GROUP BY role_code
UNION ALL SELECT 'notice', count(*) FROM pbl4.notice
UNION ALL SELECT 'topcit_score', count(*) FROM pbl4.topcit_score
ORDER BY 1;
