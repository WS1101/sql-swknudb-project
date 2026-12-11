\encoding UTF8
\set ON_ERROR_STOP on
-- Existing-data counterpart of all three declared EXCLUDE constraints.
-- Pair counts are reported; identifiers and personal row values are not output.
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout='60s';
SET LOCAL search_path=pg_catalog;
SELECT 'E01' id,'public.academic_term' target,count(*) violations
FROM public.academic_term a JOIN public.academic_term b
 ON (a.term_year,a.term_code)<(b.term_year,b.term_code)
 AND daterange(a.start_date,a.end_date,'[]') && daterange(b.start_date,b.end_date,'[]')
UNION ALL
SELECT 'E02','pbl3.academic_term',count(*)
FROM pbl3.academic_term a JOIN pbl3.academic_term b
 ON (a.term_year,a.term_code)<(b.term_year,b.term_code)
 AND daterange(a.start_date,a.end_date,'[]') && daterange(b.start_date,b.end_date,'[]')
UNION ALL
SELECT 'E03','public.topcit_mileage_criteria',count(*)
FROM public.topcit_mileage_criteria a JOIN public.topcit_mileage_criteria b
 ON a.criteria_id<b.criteria_id
 AND int4range(a.min_score,a.max_score,'[)') && int4range(b.min_score,b.max_score,'[)');
ROLLBACK;
