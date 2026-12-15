\encoding UTF8
\set ON_ERROR_STOP on
-- pbl3·pbl3_truth를 삭제하고 데이터·분석 뷰를 재생성한다. public과 독립적으로 실행한다.
-- 실행: psql -d swknu_db -f pbl3/reset_pbl3.sql
\ir 10_pbl3_schema.sql
\ir 11_pbl3_generate.sql
\ir 12_pbl3_views.sql
\ir 14_pbl3_survey_insight.sql
\ir 15_pbl3_participation.sql
\ir 16_pbl3_student_activity.sql
\ir 17_pbl3_hardening.sql
\ir 13_pbl3_verify.sql
