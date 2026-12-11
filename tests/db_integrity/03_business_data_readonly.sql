\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout='120s';
SET LOCAL search_path=pg_catalog,public;
SELECT 'D01' id,'public.student' target,count(*) violations FROM public.student s
 WHERE s.cumulative_mileage<>coalesce((SELECT sum(m.requested_mileage) FROM public.mileage_application m WHERE m.student_no=s.student_no AND m.status='APPROVED'),0)
UNION ALL SELECT 'D02','public.mileage_application',count(*) FROM public.mileage_application m JOIN public.topcit_score t ON t.score_id=m.topcit_score_id WHERE m.student_no<>t.student_no
UNION ALL SELECT 'D03','public.mileage_application',count(*) FROM public.mileage_application WHERE approved_at<applied_at
UNION ALL SELECT 'D04','public.student_info_change_request',count(*) FROM public.student_info_change_request WHERE processed_at<requested_at
UNION ALL SELECT 'D05','public.expenditure',count(*) FROM public.expenditure WHERE approved_at<created_at
UNION ALL SELECT 'D06','public.initial_budget',count(*) FROM public.initial_budget b WHERE (SELECT coalesce(sum(e.amount),0) FROM public.expenditure e WHERE (e.project_id,e.budget_item_id)=(b.project_id,b.budget_item_id) AND e.status='APPROVED')>b.expenditure_limit
UNION ALL SELECT 'D07','public.expenditure',count(*) FROM public.expenditure e JOIN public.budget_project p USING(project_id) WHERE e.expenditure_date NOT BETWEEN p.start_date AND p.end_date
UNION ALL SELECT 'D08','public.survey_response_detail',count(*) FROM public.survey_response_detail d JOIN public.survey_response r USING(response_id) JOIN public.survey_question q USING(question_id) WHERE r.survey_id<>q.survey_id
UNION ALL SELECT 'D09','public.survey_response_detail',count(*) FROM public.survey_response_detail d JOIN public.survey_question q USING(question_id) WHERE (q.question_type='SCALE' AND (d.score IS NULL OR d.text_answer IS NOT NULL OR d.score>q.scale_max)) OR (q.question_type='TEXT' AND (d.score IS NOT NULL OR d.text_answer IS NULL))
UNION ALL SELECT 'D10','public.survey_response',count(*) FROM public.survey_response r WHERE r.is_completed AND (SELECT count(*) FROM public.survey_response_detail d WHERE d.response_id=r.response_id)<>(SELECT count(*) FROM public.survey_question q WHERE q.survey_id=r.survey_id)
UNION ALL SELECT 'D11','public.topcit_score',count(*) FROM public.topcit_score WHERE updated_at<created_at
UNION ALL SELECT 'D12','public.app_user',count(*) FROM public.app_user u WHERE (u.user_type='STUDENT' AND NOT EXISTS(SELECT 1 FROM public.student s WHERE s.student_no=u.user_id)) OR (u.user_type='ADMIN' AND NOT EXISTS(SELECT 1 FROM public.admin a WHERE a.staff_no=u.user_id))
UNION ALL SELECT 'D13','pbl3.survey',count(*) FROM pbl3.survey v JOIN pbl3.program_session s USING(session_id) WHERE v.program_id<>s.program_id
UNION ALL SELECT 'D14','pbl3.expenditure',count(*) FROM pbl3.expenditure e JOIN pbl3.program_session s USING(session_id) WHERE e.program_id<>s.program_id
UNION ALL SELECT 'D15','pbl3.survey_response_detail',count(*) FROM pbl3.survey_response_detail d JOIN pbl3.survey_response r USING(response_id) JOIN pbl3.survey_question q USING(question_id) WHERE r.survey_id<>q.survey_id
UNION ALL SELECT 'D16','pbl3.survey_response_detail',count(*) FROM pbl3.survey_response_detail d JOIN pbl3.survey_question q USING(question_id) WHERE (q.question_type='SCALE' AND (d.score IS NULL OR d.text_answer IS NOT NULL OR d.score>q.scale_max)) OR (q.question_type='TEXT' AND (d.score IS NOT NULL OR d.text_answer IS NULL))
UNION ALL SELECT 'D17','pbl3.survey_response',count(*) FROM pbl3.survey_response r WHERE r.is_completed AND (SELECT count(*) FROM pbl3.survey_response_detail d JOIN pbl3.survey_question q USING(question_id) WHERE d.response_id=r.response_id AND q.question_type='SCALE')<>(SELECT count(*) FROM pbl3.survey_question q WHERE q.survey_id=r.survey_id AND q.question_type='SCALE')
UNION ALL SELECT 'D18','pbl3.survey_response',count(*) FROM pbl3.survey_response r JOIN pbl3.survey v USING(survey_id) WHERE NOT EXISTS(SELECT 1 FROM pbl3.program_participant pp WHERE pp.session_id=v.session_id AND pp.student_no=r.student_no AND pp.attendance_status='ATTENDED')
UNION ALL SELECT 'D19','pbl3.program_participant',count(*) FROM pbl3.program_participant p JOIN pbl3.program_session s USING(session_id) WHERE s.session_status='SCHEDULED'
UNION ALL SELECT 'D20','pbl3.program_participant',count(*) FROM pbl3.program_participant p JOIN pbl3.program_session s USING(session_id) WHERE p.registered_at >= (s.session_date+s.start_time) AT TIME ZONE 'Asia/Seoul' OR (p.attended_at IS NOT NULL AND (p.attended_at AT TIME ZONE 'Asia/Seoul')::date<>s.session_date)
UNION ALL SELECT 'D21','pbl3.program_session',count(*) FROM pbl3.program_session s JOIN pbl3.program p USING(program_id) WHERE (SELECT count(*) FROM pbl3.program_participant pp WHERE pp.session_id=s.session_id)>p.capacity
UNION ALL SELECT 'D22','pbl3.mileage_criteria',count(*) FROM pbl3.mileage_criteria WHERE participation_mileage<0 OR award_mileage<0
UNION ALL SELECT 'D23','pbl3.student_info_change_request',count(*) FROM pbl3.student_info_change_request WHERE (status='PENDING' AND processed_at IS NOT NULL) OR (status<>'PENDING' AND processed_at IS NULL) OR processed_at<requested_at
UNION ALL SELECT 'D24','pbl3.program_participant',count(*) FROM pbl3.program_participant pp WHERE NOT EXISTS(SELECT 1 FROM pbl3.mv_candidate c WHERE c.session_id=pp.session_id AND c.student_no=pp.student_no)
UNION ALL SELECT 'D25','pbl3.p2_model_run',count(*) FROM pbl3.p2_model_run WHERE n_train<0 OR n_test<0 OR test_auc NOT BETWEEN 0 AND 1 OR test_session_mae<0 OR test_session_mape<0
UNION ALL SELECT 'D26','pbl3.p2_slot_forecast',count(*) FROM pbl3.p2_slot_forecast WHERE weekday_iso NOT BETWEEN 1 AND 7 OR extract(isodow FROM slot_date)<>weekday_iso OR eligible<0 OR conflict_rate NOT BETWEEN 0 AND 1 OR predicted_attended<0 OR predicted_registered<0 OR predicted_attended>predicted_registered OR predicted_registered>eligible
UNION ALL SELECT 'D27','pbl3.p2_session_factor',count(*) FROM pbl3.p2_session_factor WHERE affected_students<0 OR predicted_now<0 OR predicted_without<0 OR abs(lost_registrations-(predicted_without-predicted_now))>.011
UNION ALL SELECT 'D28','pbl3.p2_slot_forecast',count(*) FROM pbl3.p2_slot_forecast f JOIN pbl3.program_session s USING(session_id) WHERE f.is_current AND (f.slot_date<>s.session_date OR f.start_time<>s.start_time)
UNION ALL SELECT 'D29','pbl3.generation_meta',greatest(count(*)-1,0) FROM pbl3.generation_meta
UNION ALL SELECT 'D30','pbl3_truth.coef',greatest(count(*)-1,0) FROM pbl3_truth.coef
ORDER BY id;
ROLLBACK;
