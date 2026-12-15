\encoding UTF8
\set ON_ERROR_STOP on
SET search_path=public,pg_temp;
-- 필수 조회·집계 Q01~Q12 (queries/ 파일을 순서대로 실행)
\ir queries/Q01_student_info.sql
\ir queries/Q02_student_change_history.sql
\ir queries/Q03_topcit_score_trend.sql
\ir queries/Q04_topcit_average.sql
\ir queries/Q05_cumulative_mileage.sql
\ir queries/Q06_mileage_by_program_period.sql
\ir queries/Q07_pending_mileage.sql
\ir queries/Q08_budget_balance.sql
\ir queries/Q09_expenditure_by_professor.sql
\ir queries/Q10_survey_by_question.sql
\ir queries/Q11_survey_by_dept_grade.sql
\ir queries/Q12_change_log.sql
