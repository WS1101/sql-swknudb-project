\encoding UTF8
\set ON_ERROR_STOP on
SET search_path=public,pg_temp;
-- 테이블·제약조건·함수 생성 (schema/ 파일을 순서대로 실행)
\ir schema/00_init.sql
\ir schema/01_common.sql
\ir schema/02_master.sql
\ir schema/03_student.sql
\ir schema/04_topcit.sql
\ir schema/05_mileage.sql
\ir schema/06_budget.sql
\ir schema/07_survey.sql
\ir schema/08_procedures.sql
\ir schema/09_analytics.sql
\ir schema/10_integrity.sql
\ir schema/11_access_control.sql
