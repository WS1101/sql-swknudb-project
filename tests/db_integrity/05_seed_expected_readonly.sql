\encoding UTF8
\set ON_ERROR_STOP on
-- Fixed fixture assertions, NOT general production invariants.
-- Expected values come from Q05/Q08/Q09/Q10/Q11 header documentation.
-- Run on a fresh reconstruction of this commit's seed. Different business data
-- legitimately produces different values and must not be called corruption.
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout='60s';
SET LOCAL search_path=pg_catalog;
WITH final_response AS (
 SELECT r.* FROM public.survey_response r
 WHERE r.is_completed AND NOT EXISTS (
  SELECT 1 FROM public.survey_response newer
  WHERE newer.survey_id=r.survey_id AND newer.student_no=r.student_no
    AND newer.is_completed
    AND (newer.responded_at,newer.response_id)>(r.responded_at,r.response_id)
 )
), final_score AS (
 SELECT d.*,q.survey_id,q.display_order FROM final_response r
 JOIN public.survey_response_detail d USING(response_id)
 JOIN public.survey_question q USING(question_id)
 WHERE q.question_type='SCALE'
), earliest_survey AS (
 SELECT s.survey_id FROM public.survey s JOIN public.program p USING(program_id)
 ORDER BY p.program_date,s.survey_id LIMIT 1
), actuals AS (
 SELECT 'A01' id,'student_count' metric,32::numeric expected,(SELECT count(*) FROM public.student)::numeric actual
 UNION ALL SELECT 'A02','approved_mileage',2825,(SELECT sum(requested_mileage) FROM public.mileage_application WHERE status='APPROVED')
 UNION ALL SELECT 'A03','zero_mileage_students',10,(SELECT count(*) FROM public.student s WHERE NOT EXISTS(SELECT 1 FROM public.mileage_application m WHERE m.student_no=s.student_no AND m.status='APPROVED'))
 UNION ALL SELECT 'A04','initial_budget',1310000000,(SELECT sum(initial_amount) FROM public.initial_budget)
 UNION ALL SELECT 'A05','expenditure_limit',1217000000,(SELECT sum(expenditure_limit) FROM public.initial_budget)
 UNION ALL SELECT 'A06','approved_expenditure',106750000,(SELECT sum(amount) FROM public.expenditure WHERE status='APPROVED')
 UNION ALL SELECT 'A07','approved_expenditure_count',19,(SELECT count(*) FROM public.expenditure WHERE status='APPROVED')
 UNION ALL SELECT 'A08','balance_initial_minus_approved',1203250000,(SELECT sum(initial_amount) FROM public.initial_budget)-(SELECT sum(amount) FROM public.expenditure WHERE status='APPROVED')
 UNION ALL SELECT 'A09','remaining_limit',1110250000,(SELECT sum(expenditure_limit) FROM public.initial_budget)-(SELECT sum(amount) FROM public.expenditure WHERE status='APPROVED')
 UNION ALL SELECT 'A10','latest_complete_submissions',128,(SELECT count(*) FROM final_response)
 UNION ALL SELECT 'A11','latest_scale_answers',384,(SELECT count(*) FROM final_score)
 UNION ALL SELECT 'A12','latest_scale_mean',2.99,(SELECT round(avg(score),2) FROM final_score)
 UNION ALL SELECT 'A13','latest_text_answers',128,(SELECT count(*) FROM final_response r JOIN public.survey_response_detail d USING(response_id) JOIN public.survey_question q USING(question_id) WHERE q.question_type='TEXT')
 UNION ALL SELECT 'A14','first_survey_q1_latest_count',21,(SELECT count(*) FROM final_score WHERE survey_id=(SELECT survey_id FROM earliest_survey) AND display_order=1)
 UNION ALL SELECT 'A15','first_survey_q1_latest_mean',2.90,(SELECT round(avg(score),2) FROM final_score WHERE survey_id=(SELECT survey_id FROM earliest_survey) AND display_order=1)
)
SELECT *,CASE WHEN actual IS NOT DISTINCT FROM expected THEN 'PASS' ELSE 'FAIL' END status
FROM actuals ORDER BY id;
ROLLBACK;
