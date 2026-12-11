\encoding UTF8
\set ON_ERROR_STOP on
-- Synthetic generator coverage, not real student performance validation.
-- true_* values are continuous unbounded latent values: imposing the survey
-- score range 1..5 on them would be incorrect (generator clamps later).
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout='60s';
SET LOCAL search_path=pg_catalog;
SELECT 'G01' id,'pbl3_truth.attendee_satisfaction' target,count(*) violations
FROM pbl3_truth.attendee_satisfaction t
WHERE NOT EXISTS(SELECT 1 FROM pbl3.program_participant p
 WHERE (p.session_id,p.student_no)=(t.session_id,t.student_no) AND p.attendance_status='ATTENDED')
UNION ALL
SELECT 'G02','pbl3.program_participant',count(*) FROM pbl3.program_participant p
WHERE p.attendance_status='ATTENDED' AND NOT EXISTS(
 SELECT 1 FROM pbl3_truth.attendee_satisfaction t WHERE (t.session_id,t.student_no)=(p.session_id,p.student_no))
UNION ALL
SELECT 'G03','pbl3_truth.student_latent',count(*) FROM pbl3.student s
WHERE NOT EXISTS(SELECT 1 FROM pbl3_truth.student_latent t WHERE t.student_no=s.student_no)
UNION ALL
SELECT 'G04','pbl3_truth.program_latent',count(*) FROM pbl3.program p
WHERE NOT EXISTS(SELECT 1 FROM pbl3_truth.program_latent t WHERE t.program_id=p.program_id)
UNION ALL
SELECT 'G05','pbl3_truth.type_grade_affinity',count(*) FROM pbl3_truth.type_grade_affinity
WHERE grade NOT BETWEEN 1 AND 4
UNION ALL
SELECT 'G06','pbl3_truth.type_grade_affinity',count(*) FROM pbl3.program_type p CROSS JOIN generate_series(1,4) g(grade)
WHERE NOT EXISTS(SELECT 1 FROM pbl3_truth.type_grade_affinity t WHERE t.program_type_code=p.program_type_code AND t.grade=g.grade);
ROLLBACK;
