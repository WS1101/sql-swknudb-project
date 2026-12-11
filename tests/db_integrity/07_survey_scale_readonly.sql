\encoding UTF8
\set ON_ERROR_STOP on
-- The PBL3 CHECK allows UNKNOWN when a SCALE question has scale_max=NULL.
-- This query explicitly tests the business domain, independently of CHECK.
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout='60s';
SET LOCAL search_path=pg_catalog;
SELECT 'S01' id,'public.survey_question' target,count(*) violations
FROM public.survey_question
WHERE question_type='SCALE' AND (scale_max IS NULL OR scale_max<>5)
UNION ALL
SELECT 'S02','pbl3.survey_question',count(*)
FROM pbl3.survey_question
WHERE question_type='SCALE' AND (scale_max IS NULL OR scale_max<>5);
ROLLBACK;
