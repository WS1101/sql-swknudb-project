-- 정상 가상 데이터 입력 (seed/ 파일을 순서대로 실행)
\encoding UTF8
\set ON_ERROR_STOP on
SET search_path=public,pg_temp;
\ir seed/00_guard.sql
\ir seed/01_common.sql
\ir seed/02_master.sql
\ir seed/03_student.sql
\ir seed/04_topcit.sql
\ir seed/05_mileage.sql
\ir seed/06_budget.sql
\ir seed/07_survey.sql
\ir seed/08_verify.sql
