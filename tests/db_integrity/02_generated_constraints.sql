\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout='120s';
SET LOCAL lock_timeout='3s';
SET LOCAL search_path=pg_catalog,public;
-- pbl3.academic_event / NOT NULL / event_id
SELECT count(*) violations FROM "pbl3"."academic_event" WHERE "event_id" IS NULL;

-- pbl3.academic_event / NOT NULL / event_name
SELECT count(*) violations FROM "pbl3"."academic_event" WHERE "event_name" IS NULL;

-- pbl3.academic_event / NOT NULL / event_type
SELECT count(*) violations FROM "pbl3"."academic_event" WHERE "event_type" IS NULL;

-- pbl3.academic_event / NOT NULL / start_date
SELECT count(*) violations FROM "pbl3"."academic_event" WHERE "start_date" IS NULL;

-- pbl3.academic_event / NOT NULL / end_date
SELECT count(*) violations FROM "pbl3"."academic_event" WHERE "end_date" IS NULL;

-- pbl3.academic_event / CHECK / ck_p3_event_period
SELECT count(*) violations FROM "pbl3"."academic_event" WHERE ((end_date >= start_date)) IS FALSE;

-- pbl3.academic_event / CHECK / ck_p3_event_type
SELECT count(*) violations FROM "pbl3"."academic_event" WHERE (((event_type)::text = ANY ((ARRAY['MIDTERM'::character varying, 'FINAL'::character varying, 'OTHER'::character varying])::text[]))) IS FALSE;

-- pbl3.academic_event / PK / academic_event_pkey
SELECT count(*) violations FROM (SELECT "event_id" FROM "pbl3"."academic_event" WHERE (true) AND ("event_id" IS NOT NULL) GROUP BY "event_id" HAVING count(*)>1) d;

-- pbl3.academic_event / UNIQUE / uq_p3_event
SELECT count(*) violations FROM (SELECT "event_name" FROM "pbl3"."academic_event" WHERE (true) AND ("event_name" IS NOT NULL) GROUP BY "event_name" HAVING count(*)>1) d;

-- pbl3.academic_term / NOT NULL / term_id
SELECT count(*) violations FROM "pbl3"."academic_term" WHERE "term_id" IS NULL;

-- pbl3.academic_term / NOT NULL / term_year
SELECT count(*) violations FROM "pbl3"."academic_term" WHERE "term_year" IS NULL;

-- pbl3.academic_term / NOT NULL / term_code
SELECT count(*) violations FROM "pbl3"."academic_term" WHERE "term_code" IS NULL;

-- pbl3.academic_term / NOT NULL / start_date
SELECT count(*) violations FROM "pbl3"."academic_term" WHERE "start_date" IS NULL;

-- pbl3.academic_term / NOT NULL / end_date
SELECT count(*) violations FROM "pbl3"."academic_term" WHERE "end_date" IS NULL;

-- pbl3.academic_term / CHECK / ck_p3_term_code
SELECT count(*) violations FROM "pbl3"."academic_term" WHERE (((term_code)::text = ANY ((ARRAY['1'::character varying, 'S'::character varying, '2'::character varying, 'W'::character varying])::text[]))) IS FALSE;

-- pbl3.academic_term / CHECK / ck_p3_term_period
SELECT count(*) violations FROM "pbl3"."academic_term" WHERE ((end_date >= start_date)) IS FALSE;

-- pbl3.academic_term / PK / academic_term_pkey
SELECT count(*) violations FROM (SELECT "term_id" FROM "pbl3"."academic_term" WHERE (true) AND ("term_id" IS NOT NULL) GROUP BY "term_id" HAVING count(*)>1) d;

-- pbl3.academic_term / UNIQUE / uq_p3_term_year_code
SELECT count(*) violations FROM (SELECT "term_year","term_code" FROM "pbl3"."academic_term" WHERE (true) AND ("term_year" IS NOT NULL AND "term_code" IS NOT NULL) GROUP BY "term_year","term_code" HAVING count(*)>1) d;

-- pbl3.budget_item / NOT NULL / item_code
SELECT count(*) violations FROM "pbl3"."budget_item" WHERE "item_code" IS NULL;

-- pbl3.budget_item / NOT NULL / item_name
SELECT count(*) violations FROM "pbl3"."budget_item" WHERE "item_name" IS NULL;

-- pbl3.budget_item / PK / budget_item_pkey
SELECT count(*) violations FROM (SELECT "item_code" FROM "pbl3"."budget_item" WHERE (true) AND ("item_code" IS NOT NULL) GROUP BY "item_code" HAVING count(*)>1) d;

-- pbl3.campus / NOT NULL / campus_code
SELECT count(*) violations FROM "pbl3"."campus" WHERE "campus_code" IS NULL;

-- pbl3.campus / NOT NULL / campus_name
SELECT count(*) violations FROM "pbl3"."campus" WHERE "campus_name" IS NULL;

-- pbl3.campus / PK / campus_pkey
SELECT count(*) violations FROM (SELECT "campus_code" FROM "pbl3"."campus" WHERE (true) AND ("campus_code" IS NOT NULL) GROUP BY "campus_code" HAVING count(*)>1) d;

-- pbl3.course_timetable / NOT NULL / course_id
SELECT count(*) violations FROM "pbl3"."course_timetable" WHERE "course_id" IS NULL;

-- pbl3.course_timetable / NOT NULL / dept_code
SELECT count(*) violations FROM "pbl3"."course_timetable" WHERE "dept_code" IS NULL;

-- pbl3.course_timetable / NOT NULL / grade
SELECT count(*) violations FROM "pbl3"."course_timetable" WHERE "grade" IS NULL;

-- pbl3.course_timetable / NOT NULL / term_id
SELECT count(*) violations FROM "pbl3"."course_timetable" WHERE "term_id" IS NULL;

-- pbl3.course_timetable / NOT NULL / weekday_iso
SELECT count(*) violations FROM "pbl3"."course_timetable" WHERE "weekday_iso" IS NULL;

-- pbl3.course_timetable / NOT NULL / start_time
SELECT count(*) violations FROM "pbl3"."course_timetable" WHERE "start_time" IS NULL;

-- pbl3.course_timetable / NOT NULL / end_time
SELECT count(*) violations FROM "pbl3"."course_timetable" WHERE "end_time" IS NULL;

-- pbl3.course_timetable / NOT NULL / course_label
SELECT count(*) violations FROM "pbl3"."course_timetable" WHERE "course_label" IS NULL;

-- pbl3.course_timetable / CHECK / ck_p3_course_grade
SELECT count(*) violations FROM "pbl3"."course_timetable" WHERE (((grade >= 1) AND (grade <= 4))) IS FALSE;

-- pbl3.course_timetable / CHECK / ck_p3_course_time
SELECT count(*) violations FROM "pbl3"."course_timetable" WHERE ((end_time > start_time)) IS FALSE;

-- pbl3.course_timetable / CHECK / ck_p3_course_weekday
SELECT count(*) violations FROM "pbl3"."course_timetable" WHERE (((weekday_iso >= 1) AND (weekday_iso <= 7))) IS FALSE;

-- pbl3.course_timetable / FK / fk_p3_course_dept
SELECT count(*) violations FROM "pbl3"."course_timetable" s WHERE s."dept_code" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."department" p WHERE s."dept_code"=p."dept_code");

-- pbl3.course_timetable / FK / fk_p3_course_term
SELECT count(*) violations FROM "pbl3"."course_timetable" s WHERE s."term_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."academic_term" p WHERE s."term_id"=p."term_id");

-- pbl3.course_timetable / PK / course_timetable_pkey
SELECT count(*) violations FROM (SELECT "course_id" FROM "pbl3"."course_timetable" WHERE (true) AND ("course_id" IS NOT NULL) GROUP BY "course_id" HAVING count(*)>1) d;

-- pbl3.course_timetable / UNIQUE / uq_p3_course_slot
SELECT count(*) violations FROM (SELECT "dept_code","grade","term_id","weekday_iso","start_time" FROM "pbl3"."course_timetable" WHERE (true) AND ("dept_code" IS NOT NULL AND "grade" IS NOT NULL AND "term_id" IS NOT NULL AND "weekday_iso" IS NOT NULL AND "start_time" IS NOT NULL) GROUP BY "dept_code","grade","term_id","weekday_iso","start_time" HAVING count(*)>1) d;

-- pbl3.department / NOT NULL / dept_code
SELECT count(*) violations FROM "pbl3"."department" WHERE "dept_code" IS NULL;

-- pbl3.department / NOT NULL / dept_name
SELECT count(*) violations FROM "pbl3"."department" WHERE "dept_name" IS NULL;

-- pbl3.department / NOT NULL / campus_code
SELECT count(*) violations FROM "pbl3"."department" WHERE "campus_code" IS NULL;

-- pbl3.department / NOT NULL / track_type
SELECT count(*) violations FROM "pbl3"."department" WHERE "track_type" IS NULL;

-- pbl3.department / CHECK / ck_p3_department_track
SELECT count(*) violations FROM "pbl3"."department" WHERE ((track_type = ANY (ARRAY['ENG'::bpchar, 'DAI'::bpchar]))) IS FALSE;

-- pbl3.department / FK / fk_p3_department_campus
SELECT count(*) violations FROM "pbl3"."department" s WHERE s."campus_code" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."campus" p WHERE s."campus_code"=p."campus_code");

-- pbl3.department / PK / department_pkey
SELECT count(*) violations FROM (SELECT "dept_code" FROM "pbl3"."department" WHERE (true) AND ("dept_code" IS NOT NULL) GROUP BY "dept_code" HAVING count(*)>1) d;

-- pbl3.expenditure / NOT NULL / expenditure_id
SELECT count(*) violations FROM "pbl3"."expenditure" WHERE "expenditure_id" IS NULL;

-- pbl3.expenditure / NOT NULL / program_id
SELECT count(*) violations FROM "pbl3"."expenditure" WHERE "program_id" IS NULL;

-- pbl3.expenditure / NOT NULL / budget_item_code
SELECT count(*) violations FROM "pbl3"."expenditure" WHERE "budget_item_code" IS NULL;

-- pbl3.expenditure / NOT NULL / expenditure_date
SELECT count(*) violations FROM "pbl3"."expenditure" WHERE "expenditure_date" IS NULL;

-- pbl3.expenditure / NOT NULL / amount
SELECT count(*) violations FROM "pbl3"."expenditure" WHERE "amount" IS NULL;

-- pbl3.expenditure / NOT NULL / description
SELECT count(*) violations FROM "pbl3"."expenditure" WHERE "description" IS NULL;

-- pbl3.expenditure / NOT NULL / status
SELECT count(*) violations FROM "pbl3"."expenditure" WHERE "status" IS NULL;

-- pbl3.expenditure / CHECK / ck_p3_exp_amount
SELECT count(*) violations FROM "pbl3"."expenditure" WHERE ((amount > 0)) IS FALSE;

-- pbl3.expenditure / CHECK / ck_p3_exp_status
SELECT count(*) violations FROM "pbl3"."expenditure" WHERE (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying, 'REJECTED'::character varying, 'CANCELLED'::character varying])::text[]))) IS FALSE;

-- pbl3.expenditure / FK / fk_p3_exp_item
SELECT count(*) violations FROM "pbl3"."expenditure" s WHERE s."budget_item_code" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."budget_item" p WHERE s."budget_item_code"=p."item_code");

-- pbl3.expenditure / FK / fk_p3_exp_program
SELECT count(*) violations FROM "pbl3"."expenditure" s WHERE s."program_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."program" p WHERE s."program_id"=p."program_id");

-- pbl3.expenditure / FK / fk_p3_exp_session
SELECT count(*) violations FROM "pbl3"."expenditure" s WHERE s."session_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."program_session" p WHERE s."session_id"=p."session_id");

-- pbl3.expenditure / PK / expenditure_pkey
SELECT count(*) violations FROM (SELECT "expenditure_id" FROM "pbl3"."expenditure" WHERE (true) AND ("expenditure_id" IS NOT NULL) GROUP BY "expenditure_id" HAVING count(*)>1) d;

-- pbl3.generation_meta / NOT NULL / as_of_date
SELECT count(*) violations FROM "pbl3"."generation_meta" WHERE "as_of_date" IS NULL;

-- pbl3.generation_meta / NOT NULL / generator_ver
SELECT count(*) violations FROM "pbl3"."generation_meta" WHERE "generator_ver" IS NULL;

-- pbl3.generation_meta / NOT NULL / generated_at
SELECT count(*) violations FROM "pbl3"."generation_meta" WHERE "generated_at" IS NULL;

-- pbl3.mileage_criteria / NOT NULL / program_id
SELECT count(*) violations FROM "pbl3"."mileage_criteria" WHERE "program_id" IS NULL;

-- pbl3.mileage_criteria / CHECK / ck_p3_mc_value
SELECT count(*) violations FROM "pbl3"."mileage_criteria" WHERE (((participation_mileage IS NOT NULL) OR (award_mileage IS NOT NULL))) IS FALSE;

-- pbl3.mileage_criteria / FK / fk_p3_mc_program
SELECT count(*) violations FROM "pbl3"."mileage_criteria" s WHERE s."program_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."program" p WHERE s."program_id"=p."program_id");

-- pbl3.mileage_criteria / PK / mileage_criteria_pkey
SELECT count(*) violations FROM (SELECT "program_id" FROM "pbl3"."mileage_criteria" WHERE (true) AND ("program_id" IS NOT NULL) GROUP BY "program_id" HAVING count(*)>1) d;

-- pbl3.p2_effect / NOT NULL / run_id
SELECT count(*) violations FROM "pbl3"."p2_effect" WHERE "run_id" IS NULL;

-- pbl3.p2_effect / NOT NULL / feature
SELECT count(*) violations FROM "pbl3"."p2_effect" WHERE "feature" IS NULL;

-- pbl3.p2_effect / NOT NULL / label
SELECT count(*) violations FROM "pbl3"."p2_effect" WHERE "label" IS NULL;

-- pbl3.p2_effect / NOT NULL / coef
SELECT count(*) violations FROM "pbl3"."p2_effect" WHERE "coef" IS NULL;

-- pbl3.p2_effect / NOT NULL / odds_ratio
SELECT count(*) violations FROM "pbl3"."p2_effect" WHERE "odds_ratio" IS NULL;

-- pbl3.p2_effect / FK / p2_effect_run_id_fkey
SELECT count(*) violations FROM "pbl3"."p2_effect" s WHERE s."run_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."p2_model_run" p WHERE s."run_id"=p."run_id");

-- pbl3.p2_effect / PK / pk_p2_effect
SELECT count(*) violations FROM (SELECT "run_id","feature" FROM "pbl3"."p2_effect" WHERE (true) AND ("run_id" IS NOT NULL AND "feature" IS NOT NULL) GROUP BY "run_id","feature" HAVING count(*)>1) d;

-- pbl3.p2_model_run / NOT NULL / run_id
SELECT count(*) violations FROM "pbl3"."p2_model_run" WHERE "run_id" IS NULL;

-- pbl3.p2_model_run / NOT NULL / created_at
SELECT count(*) violations FROM "pbl3"."p2_model_run" WHERE "created_at" IS NULL;

-- pbl3.p2_model_run / NOT NULL / model_name
SELECT count(*) violations FROM "pbl3"."p2_model_run" WHERE "model_name" IS NULL;

-- pbl3.p2_model_run / NOT NULL / train_until
SELECT count(*) violations FROM "pbl3"."p2_model_run" WHERE "train_until" IS NULL;

-- pbl3.p2_model_run / NOT NULL / n_train
SELECT count(*) violations FROM "pbl3"."p2_model_run" WHERE "n_train" IS NULL;

-- pbl3.p2_model_run / NOT NULL / n_test
SELECT count(*) violations FROM "pbl3"."p2_model_run" WHERE "n_test" IS NULL;

-- pbl3.p2_model_run / PK / p2_model_run_pkey
SELECT count(*) violations FROM (SELECT "run_id" FROM "pbl3"."p2_model_run" WHERE (true) AND ("run_id" IS NOT NULL) GROUP BY "run_id" HAVING count(*)>1) d;

-- pbl3.p2_session_factor / NOT NULL / run_id
SELECT count(*) violations FROM "pbl3"."p2_session_factor" WHERE "run_id" IS NULL;

-- pbl3.p2_session_factor / NOT NULL / session_id
SELECT count(*) violations FROM "pbl3"."p2_session_factor" WHERE "session_id" IS NULL;

-- pbl3.p2_session_factor / NOT NULL / factor
SELECT count(*) violations FROM "pbl3"."p2_session_factor" WHERE "factor" IS NULL;

-- pbl3.p2_session_factor / NOT NULL / label
SELECT count(*) violations FROM "pbl3"."p2_session_factor" WHERE "label" IS NULL;

-- pbl3.p2_session_factor / NOT NULL / affected_students
SELECT count(*) violations FROM "pbl3"."p2_session_factor" WHERE "affected_students" IS NULL;

-- pbl3.p2_session_factor / NOT NULL / predicted_now
SELECT count(*) violations FROM "pbl3"."p2_session_factor" WHERE "predicted_now" IS NULL;

-- pbl3.p2_session_factor / NOT NULL / predicted_without
SELECT count(*) violations FROM "pbl3"."p2_session_factor" WHERE "predicted_without" IS NULL;

-- pbl3.p2_session_factor / NOT NULL / lost_registrations
SELECT count(*) violations FROM "pbl3"."p2_session_factor" WHERE "lost_registrations" IS NULL;

-- pbl3.p2_session_factor / FK / p2_session_factor_run_id_fkey
SELECT count(*) violations FROM "pbl3"."p2_session_factor" s WHERE s."run_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."p2_model_run" p WHERE s."run_id"=p."run_id");

-- pbl3.p2_session_factor / FK / p2_session_factor_session_id_fkey
SELECT count(*) violations FROM "pbl3"."p2_session_factor" s WHERE s."session_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."program_session" p WHERE s."session_id"=p."session_id");

-- pbl3.p2_session_factor / PK / pk_p2_session_factor
SELECT count(*) violations FROM (SELECT "run_id","session_id","factor" FROM "pbl3"."p2_session_factor" WHERE (true) AND ("run_id" IS NOT NULL AND "session_id" IS NOT NULL AND "factor" IS NOT NULL) GROUP BY "run_id","session_id","factor" HAVING count(*)>1) d;

-- pbl3.p2_slot_forecast / NOT NULL / run_id
SELECT count(*) violations FROM "pbl3"."p2_slot_forecast" WHERE "run_id" IS NULL;

-- pbl3.p2_slot_forecast / NOT NULL / session_id
SELECT count(*) violations FROM "pbl3"."p2_slot_forecast" WHERE "session_id" IS NULL;

-- pbl3.p2_slot_forecast / NOT NULL / weekday_iso
SELECT count(*) violations FROM "pbl3"."p2_slot_forecast" WHERE "weekday_iso" IS NULL;

-- pbl3.p2_slot_forecast / NOT NULL / start_time
SELECT count(*) violations FROM "pbl3"."p2_slot_forecast" WHERE "start_time" IS NULL;

-- pbl3.p2_slot_forecast / NOT NULL / slot_date
SELECT count(*) violations FROM "pbl3"."p2_slot_forecast" WHERE "slot_date" IS NULL;

-- pbl3.p2_slot_forecast / NOT NULL / is_current
SELECT count(*) violations FROM "pbl3"."p2_slot_forecast" WHERE "is_current" IS NULL;

-- pbl3.p2_slot_forecast / NOT NULL / eligible
SELECT count(*) violations FROM "pbl3"."p2_slot_forecast" WHERE "eligible" IS NULL;

-- pbl3.p2_slot_forecast / NOT NULL / conflict_rate
SELECT count(*) violations FROM "pbl3"."p2_slot_forecast" WHERE "conflict_rate" IS NULL;

-- pbl3.p2_slot_forecast / NOT NULL / near_exam
SELECT count(*) violations FROM "pbl3"."p2_slot_forecast" WHERE "near_exam" IS NULL;

-- pbl3.p2_slot_forecast / NOT NULL / predicted_registered
SELECT count(*) violations FROM "pbl3"."p2_slot_forecast" WHERE "predicted_registered" IS NULL;

-- pbl3.p2_slot_forecast / NOT NULL / predicted_attended
SELECT count(*) violations FROM "pbl3"."p2_slot_forecast" WHERE "predicted_attended" IS NULL;

-- pbl3.p2_slot_forecast / FK / p2_slot_forecast_run_id_fkey
SELECT count(*) violations FROM "pbl3"."p2_slot_forecast" s WHERE s."run_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."p2_model_run" p WHERE s."run_id"=p."run_id");

-- pbl3.p2_slot_forecast / FK / p2_slot_forecast_session_id_fkey
SELECT count(*) violations FROM "pbl3"."p2_slot_forecast" s WHERE s."session_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."program_session" p WHERE s."session_id"=p."session_id");

-- pbl3.p2_slot_forecast / PK / pk_p2_slot_forecast
SELECT count(*) violations FROM (SELECT "run_id","session_id","weekday_iso","start_time" FROM "pbl3"."p2_slot_forecast" WHERE (true) AND ("run_id" IS NOT NULL AND "session_id" IS NOT NULL AND "weekday_iso" IS NOT NULL AND "start_time" IS NOT NULL) GROUP BY "run_id","session_id","weekday_iso","start_time" HAVING count(*)>1) d;

-- pbl3.p2_whatif_target / NOT NULL / session_id
SELECT count(*) violations FROM "pbl3"."p2_whatif_target" WHERE "session_id" IS NULL;

-- pbl3.p2_whatif_target / NOT NULL / reason
SELECT count(*) violations FROM "pbl3"."p2_whatif_target" WHERE "reason" IS NULL;

-- pbl3.p2_whatif_target / FK / p2_whatif_target_session_id_fkey
SELECT count(*) violations FROM "pbl3"."p2_whatif_target" s WHERE s."session_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."program_session" p WHERE s."session_id"=p."session_id");

-- pbl3.p2_whatif_target / PK / p2_whatif_target_pkey
SELECT count(*) violations FROM (SELECT "session_id" FROM "pbl3"."p2_whatif_target" WHERE (true) AND ("session_id" IS NOT NULL) GROUP BY "session_id" HAVING count(*)>1) d;

-- pbl3.participation_coverage / NOT NULL / data_source
SELECT count(*) violations FROM "pbl3"."participation_coverage" WHERE "data_source" IS NULL;

-- pbl3.participation_coverage / NOT NULL / observed_from
SELECT count(*) violations FROM "pbl3"."participation_coverage" WHERE "observed_from" IS NULL;

-- pbl3.participation_coverage / NOT NULL / observed_through
SELECT count(*) violations FROM "pbl3"."participation_coverage" WHERE "observed_through" IS NULL;

-- pbl3.participation_coverage / NOT NULL / evidence
SELECT count(*) violations FROM "pbl3"."participation_coverage" WHERE "evidence" IS NULL;

-- pbl3.participation_coverage / CHECK / participation_coverage_check
SELECT count(*) violations FROM "pbl3"."participation_coverage" WHERE ((observed_from <= observed_through)) IS FALSE;

-- pbl3.participation_coverage / CHECK / participation_coverage_data_source_check
SELECT count(*) violations FROM "pbl3"."participation_coverage" WHERE ((data_source = 'pbl3'::text)) IS FALSE;

-- pbl3.participation_coverage / PK / participation_coverage_pkey
SELECT count(*) violations FROM (SELECT "data_source" FROM "pbl3"."participation_coverage" WHERE (true) AND ("data_source" IS NOT NULL) GROUP BY "data_source" HAVING count(*)>1) d;

-- pbl3.program / NOT NULL / program_id
SELECT count(*) violations FROM "pbl3"."program" WHERE "program_id" IS NULL;

-- pbl3.program / NOT NULL / program_type_code
SELECT count(*) violations FROM "pbl3"."program" WHERE "program_type_code" IS NULL;

-- pbl3.program / NOT NULL / program_name
SELECT count(*) violations FROM "pbl3"."program" WHERE "program_name" IS NULL;

-- pbl3.program / NOT NULL / program_date
SELECT count(*) violations FROM "pbl3"."program" WHERE "program_date" IS NULL;

-- pbl3.program / NOT NULL / series_key
SELECT count(*) violations FROM "pbl3"."program" WHERE "series_key" IS NULL;

-- pbl3.program / CHECK / ck_p3_program_capacity
SELECT count(*) violations FROM "pbl3"."program" WHERE (((capacity IS NULL) OR (capacity > 0))) IS FALSE;

-- pbl3.program / FK / fk_p3_program_type
SELECT count(*) violations FROM "pbl3"."program" s WHERE s."program_type_code" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."program_type" p WHERE s."program_type_code"=p."program_type_code");

-- pbl3.program / PK / program_pkey
SELECT count(*) violations FROM (SELECT "program_id" FROM "pbl3"."program" WHERE (true) AND ("program_id" IS NOT NULL) GROUP BY "program_id" HAVING count(*)>1) d;

-- pbl3.program / UNIQUE / uq_p3_program_name
SELECT count(*) violations FROM (SELECT "program_name" FROM "pbl3"."program" WHERE (true) AND ("program_name" IS NOT NULL) GROUP BY "program_name" HAVING count(*)>1) d;

-- pbl3.program_participant / NOT NULL / session_id
SELECT count(*) violations FROM "pbl3"."program_participant" WHERE "session_id" IS NULL;

-- pbl3.program_participant / NOT NULL / student_no
SELECT count(*) violations FROM "pbl3"."program_participant" WHERE "student_no" IS NULL;

-- pbl3.program_participant / NOT NULL / attendance_status
SELECT count(*) violations FROM "pbl3"."program_participant" WHERE "attendance_status" IS NULL;

-- pbl3.program_participant / NOT NULL / registered_at
SELECT count(*) violations FROM "pbl3"."program_participant" WHERE "registered_at" IS NULL;

-- pbl3.program_participant / CHECK / ck_p3_participant_attended
SELECT count(*) violations FROM "pbl3"."program_participant" WHERE ((((attendance_status)::text = 'ATTENDED'::text) = (attended_at IS NOT NULL))) IS FALSE;

-- pbl3.program_participant / CHECK / ck_p3_participant_status
SELECT count(*) violations FROM "pbl3"."program_participant" WHERE (((attendance_status)::text = ANY ((ARRAY['REGISTERED'::character varying, 'ATTENDED'::character varying, 'NO_SHOW'::character varying, 'CANCELLED'::character varying])::text[]))) IS FALSE;

-- pbl3.program_participant / FK / fk_p3_participant_session
SELECT count(*) violations FROM "pbl3"."program_participant" s WHERE s."session_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."program_session" p WHERE s."session_id"=p."session_id");

-- pbl3.program_participant / FK / fk_p3_participant_student
SELECT count(*) violations FROM "pbl3"."program_participant" s WHERE s."student_no" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."student" p WHERE s."student_no"=p."student_no");

-- pbl3.program_participant / PK / pk_p3_participant
SELECT count(*) violations FROM (SELECT "session_id","student_no" FROM "pbl3"."program_participant" WHERE (true) AND ("session_id" IS NOT NULL AND "student_no" IS NOT NULL) GROUP BY "session_id","student_no" HAVING count(*)>1) d;

-- pbl3.program_session / NOT NULL / session_id
SELECT count(*) violations FROM "pbl3"."program_session" WHERE "session_id" IS NULL;

-- pbl3.program_session / NOT NULL / program_id
SELECT count(*) violations FROM "pbl3"."program_session" WHERE "program_id" IS NULL;

-- pbl3.program_session / NOT NULL / session_no
SELECT count(*) violations FROM "pbl3"."program_session" WHERE "session_no" IS NULL;

-- pbl3.program_session / NOT NULL / session_date
SELECT count(*) violations FROM "pbl3"."program_session" WHERE "session_date" IS NULL;

-- pbl3.program_session / NOT NULL / start_time
SELECT count(*) violations FROM "pbl3"."program_session" WHERE "start_time" IS NULL;

-- pbl3.program_session / NOT NULL / end_time
SELECT count(*) violations FROM "pbl3"."program_session" WHERE "end_time" IS NULL;

-- pbl3.program_session / NOT NULL / location_name
SELECT count(*) violations FROM "pbl3"."program_session" WHERE "location_name" IS NULL;

-- pbl3.program_session / NOT NULL / delivery_mode
SELECT count(*) violations FROM "pbl3"."program_session" WHERE "delivery_mode" IS NULL;

-- pbl3.program_session / NOT NULL / session_status
SELECT count(*) violations FROM "pbl3"."program_session" WHERE "session_status" IS NULL;

-- pbl3.program_session / CHECK / ck_p3_session_campus
SELECT count(*) violations FROM "pbl3"."program_session" WHERE ((((delivery_mode)::text = 'ONLINE'::text) = (campus_code IS NULL))) IS FALSE;

-- pbl3.program_session / CHECK / ck_p3_session_mode
SELECT count(*) violations FROM "pbl3"."program_session" WHERE (((delivery_mode)::text = ANY ((ARRAY['OFFLINE'::character varying, 'ONLINE'::character varying])::text[]))) IS FALSE;

-- pbl3.program_session / CHECK / ck_p3_session_no
SELECT count(*) violations FROM "pbl3"."program_session" WHERE ((session_no >= 1)) IS FALSE;

-- pbl3.program_session / CHECK / ck_p3_session_status
SELECT count(*) violations FROM "pbl3"."program_session" WHERE (((session_status)::text = ANY ((ARRAY['COMPLETED'::character varying, 'SCHEDULED'::character varying])::text[]))) IS FALSE;

-- pbl3.program_session / CHECK / ck_p3_session_time
SELECT count(*) violations FROM "pbl3"."program_session" WHERE ((end_time > start_time)) IS FALSE;

-- pbl3.program_session / FK / fk_p3_session_campus
SELECT count(*) violations FROM "pbl3"."program_session" s WHERE s."campus_code" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."campus" p WHERE s."campus_code"=p."campus_code");

-- pbl3.program_session / FK / fk_p3_session_program
SELECT count(*) violations FROM "pbl3"."program_session" s WHERE s."program_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."program" p WHERE s."program_id"=p."program_id");

-- pbl3.program_session / PK / program_session_pkey
SELECT count(*) violations FROM (SELECT "session_id" FROM "pbl3"."program_session" WHERE (true) AND ("session_id" IS NOT NULL) GROUP BY "session_id" HAVING count(*)>1) d;

-- pbl3.program_session / UNIQUE / uq_p3_session
SELECT count(*) violations FROM (SELECT "program_id","session_no" FROM "pbl3"."program_session" WHERE (true) AND ("program_id" IS NOT NULL AND "session_no" IS NOT NULL) GROUP BY "program_id","session_no" HAVING count(*)>1) d;

-- pbl3.program_type / NOT NULL / program_type_code
SELECT count(*) violations FROM "pbl3"."program_type" WHERE "program_type_code" IS NULL;

-- pbl3.program_type / NOT NULL / program_type_name
SELECT count(*) violations FROM "pbl3"."program_type" WHERE "program_type_name" IS NULL;

-- pbl3.program_type / PK / program_type_pkey
SELECT count(*) violations FROM (SELECT "program_type_code" FROM "pbl3"."program_type" WHERE (true) AND ("program_type_code" IS NOT NULL) GROUP BY "program_type_code" HAVING count(*)>1) d;

-- pbl3.student / NOT NULL / student_no
SELECT count(*) violations FROM "pbl3"."student" WHERE "student_no" IS NULL;

-- pbl3.student / NOT NULL / dept_code
SELECT count(*) violations FROM "pbl3"."student" WHERE "dept_code" IS NULL;

-- pbl3.student / NOT NULL / enrollment_status
SELECT count(*) violations FROM "pbl3"."student" WHERE "enrollment_status" IS NULL;

-- pbl3.student / NOT NULL / admission_type
SELECT count(*) violations FROM "pbl3"."student" WHERE "admission_type" IS NULL;

-- pbl3.student / NOT NULL / admission_date
SELECT count(*) violations FROM "pbl3"."student" WHERE "admission_date" IS NULL;

-- pbl3.student / NOT NULL / sms_opt_in
SELECT count(*) violations FROM "pbl3"."student" WHERE "sms_opt_in" IS NULL;

-- pbl3.student / CHECK / ck_p3_student_admission
SELECT count(*) violations FROM "pbl3"."student" WHERE (((admission_type)::text = ANY ((ARRAY['NEW'::character varying, 'TRANSFER'::character varying])::text[]))) IS FALSE;

-- pbl3.student / CHECK / ck_p3_student_change_pair
SELECT count(*) violations FROM "pbl3"."student" WHERE (((status_change_type IS NULL) = (status_change_date IS NULL))) IS FALSE;

-- pbl3.student / CHECK / ck_p3_student_grade
SELECT count(*) violations FROM "pbl3"."student" WHERE (((grade IS NULL) OR ((grade >= 1) AND (grade <= 4)))) IS FALSE;

-- pbl3.student / CHECK / ck_p3_student_status
SELECT count(*) violations FROM "pbl3"."student" WHERE (((enrollment_status)::text = ANY ((ARRAY['ENROLLED'::character varying, 'ON_LEAVE'::character varying, 'GRADUATED'::character varying, 'WITHDRAWN'::character varying])::text[]))) IS FALSE;

-- pbl3.student / FK / fk_p3_student_department
SELECT count(*) violations FROM "pbl3"."student" s WHERE s."dept_code" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."department" p WHERE s."dept_code"=p."dept_code");

-- pbl3.student / PK / student_pkey
SELECT count(*) violations FROM (SELECT "student_no" FROM "pbl3"."student" WHERE (true) AND ("student_no" IS NOT NULL) GROUP BY "student_no" HAVING count(*)>1) d;

-- pbl3.student_info_change_request / NOT NULL / request_id
SELECT count(*) violations FROM "pbl3"."student_info_change_request" WHERE "request_id" IS NULL;

-- pbl3.student_info_change_request / NOT NULL / student_no
SELECT count(*) violations FROM "pbl3"."student_info_change_request" WHERE "student_no" IS NULL;

-- pbl3.student_info_change_request / NOT NULL / field_name
SELECT count(*) violations FROM "pbl3"."student_info_change_request" WHERE "field_name" IS NULL;

-- pbl3.student_info_change_request / NOT NULL / new_value
SELECT count(*) violations FROM "pbl3"."student_info_change_request" WHERE "new_value" IS NULL;

-- pbl3.student_info_change_request / NOT NULL / requested_at
SELECT count(*) violations FROM "pbl3"."student_info_change_request" WHERE "requested_at" IS NULL;

-- pbl3.student_info_change_request / NOT NULL / status
SELECT count(*) violations FROM "pbl3"."student_info_change_request" WHERE "status" IS NULL;

-- pbl3.student_info_change_request / CHECK / ck_p3_sicr_field
SELECT count(*) violations FROM "pbl3"."student_info_change_request" WHERE (((field_name)::text = ANY ((ARRAY['phone_number'::character varying, 'email'::character varying, 'sms_opt_in'::character varying])::text[]))) IS FALSE;

-- pbl3.student_info_change_request / CHECK / ck_p3_sicr_status
SELECT count(*) violations FROM "pbl3"."student_info_change_request" WHERE (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying, 'REJECTED'::character varying])::text[]))) IS FALSE;

-- pbl3.student_info_change_request / FK / fk_p3_sicr_student
SELECT count(*) violations FROM "pbl3"."student_info_change_request" s WHERE s."student_no" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."student" p WHERE s."student_no"=p."student_no");

-- pbl3.student_info_change_request / PK / student_info_change_request_pkey
SELECT count(*) violations FROM (SELECT "request_id" FROM "pbl3"."student_info_change_request" WHERE (true) AND ("request_id" IS NOT NULL) GROUP BY "request_id" HAVING count(*)>1) d;

-- pbl3.survey / NOT NULL / survey_id
SELECT count(*) violations FROM "pbl3"."survey" WHERE "survey_id" IS NULL;

-- pbl3.survey / NOT NULL / program_id
SELECT count(*) violations FROM "pbl3"."survey" WHERE "program_id" IS NULL;

-- pbl3.survey / NOT NULL / session_id
SELECT count(*) violations FROM "pbl3"."survey" WHERE "session_id" IS NULL;

-- pbl3.survey / NOT NULL / survey_name
SELECT count(*) violations FROM "pbl3"."survey" WHERE "survey_name" IS NULL;

-- pbl3.survey / NOT NULL / start_date
SELECT count(*) violations FROM "pbl3"."survey" WHERE "start_date" IS NULL;

-- pbl3.survey / NOT NULL / end_date
SELECT count(*) violations FROM "pbl3"."survey" WHERE "end_date" IS NULL;

-- pbl3.survey / NOT NULL / status
SELECT count(*) violations FROM "pbl3"."survey" WHERE "status" IS NULL;

-- pbl3.survey / CHECK / ck_p3_survey_period
SELECT count(*) violations FROM "pbl3"."survey" WHERE ((end_date >= start_date)) IS FALSE;

-- pbl3.survey / CHECK / ck_p3_survey_status
SELECT count(*) violations FROM "pbl3"."survey" WHERE (((status)::text = ANY ((ARRAY['DRAFT'::character varying, 'OPEN'::character varying, 'CLOSED'::character varying])::text[]))) IS FALSE;

-- pbl3.survey / FK / fk_p3_survey_program
SELECT count(*) violations FROM "pbl3"."survey" s WHERE s."program_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."program" p WHERE s."program_id"=p."program_id");

-- pbl3.survey / FK / fk_p3_survey_session
SELECT count(*) violations FROM "pbl3"."survey" s WHERE s."session_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."program_session" p WHERE s."session_id"=p."session_id");

-- pbl3.survey / PK / survey_pkey
SELECT count(*) violations FROM (SELECT "survey_id" FROM "pbl3"."survey" WHERE (true) AND ("survey_id" IS NOT NULL) GROUP BY "survey_id" HAVING count(*)>1) d;

-- pbl3.survey / UNIQUE / uq_p3_survey_session
SELECT count(*) violations FROM (SELECT "session_id" FROM "pbl3"."survey" WHERE (true) AND ("session_id" IS NOT NULL) GROUP BY "session_id" HAVING count(*)>1) d;

-- pbl3.survey_insight_setting / NOT NULL / setting_id
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE "setting_id" IS NULL;

-- pbl3.survey_insight_setting / NOT NULL / absolute_seconds
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE "absolute_seconds" IS NULL;

-- pbl3.survey_insight_setting / NOT NULL / relative_fraction
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE "relative_fraction" IS NULL;

-- pbl3.survey_insight_setting / NOT NULL / relative_percentile
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE "relative_percentile" IS NULL;

-- pbl3.survey_insight_setting / NOT NULL / min_cohort
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE "min_cohort" IS NULL;

-- pbl3.survey_insight_setting / NOT NULL / min_questions
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE "min_questions" IS NULL;

-- pbl3.survey_insight_setting / NOT NULL / speed_mode
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE "speed_mode" IS NULL;

-- pbl3.survey_insight_setting / NOT NULL / fast_penalty
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE "fast_penalty" IS NULL;

-- pbl3.survey_insight_setting / NOT NULL / straight_penalty
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE "straight_penalty" IS NULL;

-- pbl3.survey_insight_setting / NOT NULL / interaction_penalty
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE "interaction_penalty" IS NULL;

-- pbl3.survey_insight_setting / NOT NULL / suspicious_below
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE "suspicious_below" IS NULL;

-- pbl3.survey_insight_setting / CHECK / survey_insight_setting_absolute_seconds_check
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE (((absolute_seconds > (0)::double precision) AND (absolute_seconds < (600)::double precision))) IS FALSE;

-- pbl3.survey_insight_setting / CHECK / survey_insight_setting_fast_penalty_check
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE (((fast_penalty >= 0) AND (fast_penalty <= 100))) IS FALSE;

-- pbl3.survey_insight_setting / CHECK / survey_insight_setting_interaction_penalty_check
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE (((interaction_penalty >= 0) AND (interaction_penalty <= 100))) IS FALSE;

-- pbl3.survey_insight_setting / CHECK / survey_insight_setting_min_cohort_check
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE ((min_cohort >= 2)) IS FALSE;

-- pbl3.survey_insight_setting / CHECK / survey_insight_setting_min_questions_check
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE ((min_questions >= 2)) IS FALSE;

-- pbl3.survey_insight_setting / CHECK / survey_insight_setting_relative_fraction_check
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE (((relative_fraction > (0)::double precision) AND (relative_fraction < (1)::double precision))) IS FALSE;

-- pbl3.survey_insight_setting / CHECK / survey_insight_setting_relative_percentile_check
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE (((relative_percentile > (0)::double precision) AND (relative_percentile < (1)::double precision))) IS FALSE;

-- pbl3.survey_insight_setting / CHECK / survey_insight_setting_setting_id_check
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE ((setting_id = 1)) IS FALSE;

-- pbl3.survey_insight_setting / CHECK / survey_insight_setting_speed_mode_check
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE ((speed_mode = ANY (ARRAY['absolute'::text, 'relative'::text, 'either'::text, 'both'::text]))) IS FALSE;

-- pbl3.survey_insight_setting / CHECK / survey_insight_setting_straight_penalty_check
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE (((straight_penalty >= 0) AND (straight_penalty <= 100))) IS FALSE;

-- pbl3.survey_insight_setting / CHECK / survey_insight_setting_suspicious_below_check
SELECT count(*) violations FROM "pbl3"."survey_insight_setting" WHERE (((suspicious_below >= 0) AND (suspicious_below <= 100))) IS FALSE;

-- pbl3.survey_insight_setting / PK / survey_insight_setting_pkey
SELECT count(*) violations FROM (SELECT "setting_id" FROM "pbl3"."survey_insight_setting" WHERE (true) AND ("setting_id" IS NOT NULL) GROUP BY "setting_id" HAVING count(*)>1) d;

-- pbl3.survey_participation_setting / NOT NULL / setting_id
SELECT count(*) violations FROM "pbl3"."survey_participation_setting" WHERE "setting_id" IS NULL;

-- pbl3.survey_participation_setting / NOT NULL / attendance_connected
SELECT count(*) violations FROM "pbl3"."survey_participation_setting" WHERE "attendance_connected" IS NULL;

-- pbl3.survey_participation_setting / NOT NULL / opportunity_connected
SELECT count(*) violations FROM "pbl3"."survey_participation_setting" WHERE "opportunity_connected" IS NULL;

-- pbl3.survey_participation_setting / CHECK / survey_participation_setting_setting_id_check
SELECT count(*) violations FROM "pbl3"."survey_participation_setting" WHERE ((setting_id = 1)) IS FALSE;

-- pbl3.survey_participation_setting / PK / survey_participation_setting_pkey
SELECT count(*) violations FROM (SELECT "setting_id" FROM "pbl3"."survey_participation_setting" WHERE (true) AND ("setting_id" IS NOT NULL) GROUP BY "setting_id" HAVING count(*)>1) d;

-- pbl3.survey_question / NOT NULL / question_id
SELECT count(*) violations FROM "pbl3"."survey_question" WHERE "question_id" IS NULL;

-- pbl3.survey_question / NOT NULL / survey_id
SELECT count(*) violations FROM "pbl3"."survey_question" WHERE "survey_id" IS NULL;

-- pbl3.survey_question / NOT NULL / category_code
SELECT count(*) violations FROM "pbl3"."survey_question" WHERE "category_code" IS NULL;

-- pbl3.survey_question / NOT NULL / display_order
SELECT count(*) violations FROM "pbl3"."survey_question" WHERE "display_order" IS NULL;

-- pbl3.survey_question / NOT NULL / question_text
SELECT count(*) violations FROM "pbl3"."survey_question" WHERE "question_text" IS NULL;

-- pbl3.survey_question / NOT NULL / question_type
SELECT count(*) violations FROM "pbl3"."survey_question" WHERE "question_type" IS NULL;

-- pbl3.survey_question / CHECK / ck_p3_question_scale
SELECT count(*) violations FROM "pbl3"."survey_question" WHERE (((((question_type)::text = 'SCALE'::text) AND (scale_max = 5)) OR (((question_type)::text = 'TEXT'::text) AND (scale_max IS NULL)))) IS FALSE;

-- pbl3.survey_question / CHECK / ck_p3_question_type
SELECT count(*) violations FROM "pbl3"."survey_question" WHERE (((question_type)::text = ANY ((ARRAY['SCALE'::character varying, 'TEXT'::character varying])::text[]))) IS FALSE;

-- pbl3.survey_question / FK / fk_p3_question_category
SELECT count(*) violations FROM "pbl3"."survey_question" s WHERE s."category_code" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."survey_question_category" p WHERE s."category_code"=p."category_code");

-- pbl3.survey_question / FK / fk_p3_question_survey
SELECT count(*) violations FROM "pbl3"."survey_question" s WHERE s."survey_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."survey" p WHERE s."survey_id"=p."survey_id");

-- pbl3.survey_question / PK / survey_question_pkey
SELECT count(*) violations FROM (SELECT "question_id" FROM "pbl3"."survey_question" WHERE (true) AND ("question_id" IS NOT NULL) GROUP BY "question_id" HAVING count(*)>1) d;

-- pbl3.survey_question / UNIQUE / uq_p3_question_order
SELECT count(*) violations FROM (SELECT "survey_id","display_order" FROM "pbl3"."survey_question" WHERE (true) AND ("survey_id" IS NOT NULL AND "display_order" IS NOT NULL) GROUP BY "survey_id","display_order" HAVING count(*)>1) d;

-- pbl3.survey_question_category / NOT NULL / category_code
SELECT count(*) violations FROM "pbl3"."survey_question_category" WHERE "category_code" IS NULL;

-- pbl3.survey_question_category / NOT NULL / category_name
SELECT count(*) violations FROM "pbl3"."survey_question_category" WHERE "category_name" IS NULL;

-- pbl3.survey_question_category / PK / survey_question_category_pkey
SELECT count(*) violations FROM (SELECT "category_code" FROM "pbl3"."survey_question_category" WHERE (true) AND ("category_code" IS NOT NULL) GROUP BY "category_code" HAVING count(*)>1) d;

-- pbl3.survey_response / NOT NULL / response_id
SELECT count(*) violations FROM "pbl3"."survey_response" WHERE "response_id" IS NULL;

-- pbl3.survey_response / NOT NULL / survey_id
SELECT count(*) violations FROM "pbl3"."survey_response" WHERE "survey_id" IS NULL;

-- pbl3.survey_response / NOT NULL / student_no
SELECT count(*) violations FROM "pbl3"."survey_response" WHERE "student_no" IS NULL;

-- pbl3.survey_response / NOT NULL / grade_at_response
SELECT count(*) violations FROM "pbl3"."survey_response" WHERE "grade_at_response" IS NULL;

-- pbl3.survey_response / NOT NULL / dept_code_at_response
SELECT count(*) violations FROM "pbl3"."survey_response" WHERE "dept_code_at_response" IS NULL;

-- pbl3.survey_response / NOT NULL / responded_at
SELECT count(*) violations FROM "pbl3"."survey_response" WHERE "responded_at" IS NULL;

-- pbl3.survey_response / NOT NULL / is_completed
SELECT count(*) violations FROM "pbl3"."survey_response" WHERE "is_completed" IS NULL;

-- pbl3.survey_response / CHECK / ck_p3_response_grade
SELECT count(*) violations FROM "pbl3"."survey_response" WHERE (((grade_at_response >= 1) AND (grade_at_response <= 4))) IS FALSE;

-- pbl3.survey_response / CHECK / ck_p3_response_started
SELECT count(*) violations FROM "pbl3"."survey_response" WHERE (((started_at IS NULL) OR (started_at < responded_at))) IS FALSE;

-- pbl3.survey_response / FK / fk_p3_response_dept
SELECT count(*) violations FROM "pbl3"."survey_response" s WHERE s."dept_code_at_response" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."department" p WHERE s."dept_code_at_response"=p."dept_code");

-- pbl3.survey_response / FK / fk_p3_response_student
SELECT count(*) violations FROM "pbl3"."survey_response" s WHERE s."student_no" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."student" p WHERE s."student_no"=p."student_no");

-- pbl3.survey_response / FK / fk_p3_response_survey
SELECT count(*) violations FROM "pbl3"."survey_response" s WHERE s."survey_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."survey" p WHERE s."survey_id"=p."survey_id");

-- pbl3.survey_response / PK / survey_response_pkey
SELECT count(*) violations FROM (SELECT "response_id" FROM "pbl3"."survey_response" WHERE (true) AND ("response_id" IS NOT NULL) GROUP BY "response_id" HAVING count(*)>1) d;

-- pbl3.survey_response / UNIQUE / uq_p3_response
SELECT count(*) violations FROM (SELECT "survey_id","student_no" FROM "pbl3"."survey_response" WHERE (true) AND ("survey_id" IS NOT NULL AND "student_no" IS NOT NULL) GROUP BY "survey_id","student_no" HAVING count(*)>1) d;

-- pbl3.survey_response_detail / NOT NULL / response_id
SELECT count(*) violations FROM "pbl3"."survey_response_detail" WHERE "response_id" IS NULL;

-- pbl3.survey_response_detail / NOT NULL / question_id
SELECT count(*) violations FROM "pbl3"."survey_response_detail" WHERE "question_id" IS NULL;

-- pbl3.survey_response_detail / CHECK / ck_p3_detail_answer
SELECT count(*) violations FROM "pbl3"."survey_response_detail" WHERE ((((score IS NOT NULL) AND (text_answer IS NULL)) OR ((score IS NULL) AND (text_answer IS NOT NULL)))) IS FALSE;

-- pbl3.survey_response_detail / CHECK / ck_p3_detail_score
SELECT count(*) violations FROM "pbl3"."survey_response_detail" WHERE (((score IS NULL) OR ((score >= 1) AND (score <= 5)))) IS FALSE;

-- pbl3.survey_response_detail / FK / fk_p3_detail_question
SELECT count(*) violations FROM "pbl3"."survey_response_detail" s WHERE s."question_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."survey_question" p WHERE s."question_id"=p."question_id");

-- pbl3.survey_response_detail / FK / fk_p3_detail_response
SELECT count(*) violations FROM "pbl3"."survey_response_detail" s WHERE s."response_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."survey_response" p WHERE s."response_id"=p."response_id");

-- pbl3.survey_response_detail / PK / pk_p3_detail
SELECT count(*) violations FROM (SELECT "response_id","question_id" FROM "pbl3"."survey_response_detail" WHERE (true) AND ("response_id" IS NOT NULL AND "question_id" IS NOT NULL) GROUP BY "response_id","question_id" HAVING count(*)>1) d;

-- pbl3_truth.attendee_satisfaction / NOT NULL / session_id
SELECT count(*) violations FROM "pbl3_truth"."attendee_satisfaction" WHERE "session_id" IS NULL;

-- pbl3_truth.attendee_satisfaction / NOT NULL / student_no
SELECT count(*) violations FROM "pbl3_truth"."attendee_satisfaction" WHERE "student_no" IS NULL;

-- pbl3_truth.attendee_satisfaction / NOT NULL / true_content
SELECT count(*) violations FROM "pbl3_truth"."attendee_satisfaction" WHERE "true_content" IS NULL;

-- pbl3_truth.attendee_satisfaction / NOT NULL / true_instructor
SELECT count(*) violations FROM "pbl3_truth"."attendee_satisfaction" WHERE "true_instructor" IS NULL;

-- pbl3_truth.attendee_satisfaction / NOT NULL / true_operation
SELECT count(*) violations FROM "pbl3_truth"."attendee_satisfaction" WHERE "true_operation" IS NULL;

-- pbl3_truth.attendee_satisfaction / NOT NULL / true_facility
SELECT count(*) violations FROM "pbl3_truth"."attendee_satisfaction" WHERE "true_facility" IS NULL;

-- pbl3_truth.attendee_satisfaction / NOT NULL / true_schedule
SELECT count(*) violations FROM "pbl3_truth"."attendee_satisfaction" WHERE "true_schedule" IS NULL;

-- pbl3_truth.attendee_satisfaction / NOT NULL / is_straightliner
SELECT count(*) violations FROM "pbl3_truth"."attendee_satisfaction" WHERE "is_straightliner" IS NULL;

-- pbl3_truth.attendee_satisfaction / NOT NULL / is_speeder
SELECT count(*) violations FROM "pbl3_truth"."attendee_satisfaction" WHERE "is_speeder" IS NULL;

-- pbl3_truth.attendee_satisfaction / PK / pk_p3t_sat
SELECT count(*) violations FROM (SELECT "session_id","student_no" FROM "pbl3_truth"."attendee_satisfaction" WHERE (true) AND ("session_id" IS NOT NULL AND "student_no" IS NOT NULL) GROUP BY "session_id","student_no" HAVING count(*)>1) d;

-- pbl3_truth.coef / NOT NULL / reg_intercept
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_intercept" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_engagement
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_engagement" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_class_conflict
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_class_conflict" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_near_exam
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_near_exam" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_vacation
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_vacation" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_session_fatigue
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_session_fatigue" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_prev_content
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_prev_content" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_returning
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_returning" IS NULL;

-- pbl3_truth.coef / NOT NULL / ret_content
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "ret_content" IS NULL;

-- pbl3_truth.coef / NOT NULL / ret_instructor
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "ret_instructor" IS NULL;

-- pbl3_truth.coef / NOT NULL / ret_operation
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "ret_operation" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_cross_campus
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_cross_campus" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_online
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_online" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_friday
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_friday" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_saturday
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_saturday" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_evening
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_evening" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_mileage_per_pt
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_mileage_per_pt" IS NULL;

-- pbl3_truth.coef / NOT NULL / reg_program_appeal
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "reg_program_appeal" IS NULL;

-- pbl3_truth.coef / NOT NULL / att_intercept
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "att_intercept" IS NULL;

-- pbl3_truth.coef / NOT NULL / att_engagement
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "att_engagement" IS NULL;

-- pbl3_truth.coef / NOT NULL / att_class_conflict
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "att_class_conflict" IS NULL;

-- pbl3_truth.coef / NOT NULL / att_near_exam
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "att_near_exam" IS NULL;

-- pbl3_truth.coef / NOT NULL / att_online
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "att_online" IS NULL;

-- pbl3_truth.coef / NOT NULL / att_cross_campus
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "att_cross_campus" IS NULL;

-- pbl3_truth.coef / NOT NULL / att_evening
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "att_evening" IS NULL;

-- pbl3_truth.coef / NOT NULL / cancel_rate
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "cancel_rate" IS NULL;

-- pbl3_truth.coef / NOT NULL / sat_mean_content
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "sat_mean_content" IS NULL;

-- pbl3_truth.coef / NOT NULL / sat_mean_instructor
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "sat_mean_instructor" IS NULL;

-- pbl3_truth.coef / NOT NULL / sat_mean_operation
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "sat_mean_operation" IS NULL;

-- pbl3_truth.coef / NOT NULL / sat_mean_facility
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "sat_mean_facility" IS NULL;

-- pbl3_truth.coef / NOT NULL / sat_mean_schedule
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "sat_mean_schedule" IS NULL;

-- pbl3_truth.coef / NOT NULL / sat_quality_content
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "sat_quality_content" IS NULL;

-- pbl3_truth.coef / NOT NULL / sat_quality_instr
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "sat_quality_instr" IS NULL;

-- pbl3_truth.coef / NOT NULL / sat_quality_oper
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "sat_quality_oper" IS NULL;

-- pbl3_truth.coef / NOT NULL / sat_engagement
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "sat_engagement" IS NULL;

-- pbl3_truth.coef / NOT NULL / sat_conflict_sched
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "sat_conflict_sched" IS NULL;

-- pbl3_truth.coef / NOT NULL / sat_noise_sd
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "sat_noise_sd" IS NULL;

-- pbl3_truth.coef / NOT NULL / straightline_base
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "straightline_base" IS NULL;

-- pbl3_truth.coef / NOT NULL / straightline_low_eng
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "straightline_low_eng" IS NULL;

-- pbl3_truth.coef / NOT NULL / eng_transfer_dai
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "eng_transfer_dai" IS NULL;

-- pbl3_truth.coef / NOT NULL / eng_fading_drop
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "eng_fading_drop" IS NULL;

-- pbl3_truth.coef / NOT NULL / fading_ratio
SELECT count(*) violations FROM "pbl3_truth"."coef" WHERE "fading_ratio" IS NULL;

-- pbl3_truth.program_latent / NOT NULL / program_id
SELECT count(*) violations FROM "pbl3_truth"."program_latent" WHERE "program_id" IS NULL;

-- pbl3_truth.program_latent / NOT NULL / quality
SELECT count(*) violations FROM "pbl3_truth"."program_latent" WHERE "quality" IS NULL;

-- pbl3_truth.program_latent / NOT NULL / appeal
SELECT count(*) violations FROM "pbl3_truth"."program_latent" WHERE "appeal" IS NULL;

-- pbl3_truth.program_latent / FK / fk_p3t_program
SELECT count(*) violations FROM "pbl3_truth"."program_latent" s WHERE s."program_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."program" p WHERE s."program_id"=p."program_id");

-- pbl3_truth.program_latent / PK / program_latent_pkey
SELECT count(*) violations FROM (SELECT "program_id" FROM "pbl3_truth"."program_latent" WHERE (true) AND ("program_id" IS NOT NULL) GROUP BY "program_id" HAVING count(*)>1) d;

-- pbl3_truth.student_latent / NOT NULL / student_no
SELECT count(*) violations FROM "pbl3_truth"."student_latent" WHERE "student_no" IS NULL;

-- pbl3_truth.student_latent / NOT NULL / engagement
SELECT count(*) violations FROM "pbl3_truth"."student_latent" WHERE "engagement" IS NULL;

-- pbl3_truth.student_latent / NOT NULL / is_fading
SELECT count(*) violations FROM "pbl3_truth"."student_latent" WHERE "is_fading" IS NULL;

-- pbl3_truth.student_latent / FK / fk_p3t_student
SELECT count(*) violations FROM "pbl3_truth"."student_latent" s WHERE s."student_no" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "pbl3"."student" p WHERE s."student_no"=p."student_no");

-- pbl3_truth.student_latent / PK / student_latent_pkey
SELECT count(*) violations FROM (SELECT "student_no" FROM "pbl3_truth"."student_latent" WHERE (true) AND ("student_no" IS NOT NULL) GROUP BY "student_no" HAVING count(*)>1) d;

-- pbl3_truth.type_grade_affinity / NOT NULL / program_type_code
SELECT count(*) violations FROM "pbl3_truth"."type_grade_affinity" WHERE "program_type_code" IS NULL;

-- pbl3_truth.type_grade_affinity / NOT NULL / grade
SELECT count(*) violations FROM "pbl3_truth"."type_grade_affinity" WHERE "grade" IS NULL;

-- pbl3_truth.type_grade_affinity / NOT NULL / value
SELECT count(*) violations FROM "pbl3_truth"."type_grade_affinity" WHERE "value" IS NULL;

-- pbl3_truth.type_grade_affinity / PK / pk_p3t_affinity
SELECT count(*) violations FROM (SELECT "program_type_code","grade" FROM "pbl3_truth"."type_grade_affinity" WHERE (true) AND ("program_type_code" IS NOT NULL AND "grade" IS NOT NULL) GROUP BY "program_type_code","grade" HAVING count(*)>1) d;

-- public.academic_term / NOT NULL / term_id
SELECT count(*) violations FROM "public"."academic_term" WHERE "term_id" IS NULL;

-- public.academic_term / NOT NULL / term_year
SELECT count(*) violations FROM "public"."academic_term" WHERE "term_year" IS NULL;

-- public.academic_term / NOT NULL / term_code
SELECT count(*) violations FROM "public"."academic_term" WHERE "term_code" IS NULL;

-- public.academic_term / NOT NULL / start_date
SELECT count(*) violations FROM "public"."academic_term" WHERE "start_date" IS NULL;

-- public.academic_term / NOT NULL / end_date
SELECT count(*) violations FROM "public"."academic_term" WHERE "end_date" IS NULL;

-- public.academic_term / CHECK / ck_academic_term_code
SELECT count(*) violations FROM "public"."academic_term" WHERE (((term_code)::text = ANY ((ARRAY['1'::character varying, 'S'::character varying, '2'::character varying, 'W'::character varying])::text[]))) IS FALSE;

-- public.academic_term / CHECK / ck_academic_term_period
SELECT count(*) violations FROM "public"."academic_term" WHERE ((end_date >= start_date)) IS FALSE;

-- public.academic_term / PK / academic_term_pkey
SELECT count(*) violations FROM (SELECT "term_id" FROM "public"."academic_term" WHERE (true) AND ("term_id" IS NOT NULL) GROUP BY "term_id" HAVING count(*)>1) d;

-- public.academic_term / UNIQUE / uq_academic_term_year_code
SELECT count(*) violations FROM (SELECT "term_year","term_code" FROM "public"."academic_term" WHERE (true) AND ("term_year" IS NOT NULL AND "term_code" IS NOT NULL) GROUP BY "term_year","term_code" HAVING count(*)>1) d;

-- public.admin / NOT NULL / staff_no
SELECT count(*) violations FROM "public"."admin" WHERE "staff_no" IS NULL;

-- public.admin / NOT NULL / user_type
SELECT count(*) violations FROM "public"."admin" WHERE "user_type" IS NULL;

-- public.admin / CHECK / ck_admin_user_type
SELECT count(*) violations FROM "public"."admin" WHERE (((user_type)::text = 'ADMIN'::text)) IS FALSE;

-- public.admin / FK / fk_admin_app_user
SELECT count(*) violations FROM "public"."admin" s WHERE s."staff_no" IS NOT NULL AND s."user_type" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."app_user" p WHERE s."staff_no"=p."user_id" AND s."user_type"=p."user_type");

-- public.admin / PK / admin_pkey
SELECT count(*) violations FROM (SELECT "staff_no" FROM "public"."admin" WHERE (true) AND ("staff_no" IS NOT NULL) GROUP BY "staff_no" HAVING count(*)>1) d;

-- public.app_user / NOT NULL / user_id
SELECT count(*) violations FROM "public"."app_user" WHERE "user_id" IS NULL;

-- public.app_user / NOT NULL / login_id
SELECT count(*) violations FROM "public"."app_user" WHERE "login_id" IS NULL;

-- public.app_user / NOT NULL / password_hash
SELECT count(*) violations FROM "public"."app_user" WHERE "password_hash" IS NULL;

-- public.app_user / NOT NULL / user_name
SELECT count(*) violations FROM "public"."app_user" WHERE "user_name" IS NULL;

-- public.app_user / NOT NULL / user_type
SELECT count(*) violations FROM "public"."app_user" WHERE "user_type" IS NULL;

-- public.app_user / NOT NULL / is_active
SELECT count(*) violations FROM "public"."app_user" WHERE "is_active" IS NULL;

-- public.app_user / NOT NULL / created_at
SELECT count(*) violations FROM "public"."app_user" WHERE "created_at" IS NULL;

-- public.app_user / CHECK / ck_app_user_user_type
SELECT count(*) violations FROM "public"."app_user" WHERE (((user_type)::text = ANY ((ARRAY['STUDENT'::character varying, 'ADMIN'::character varying])::text[]))) IS FALSE;

-- public.app_user / PK / app_user_pkey
SELECT count(*) violations FROM (SELECT "user_id" FROM "public"."app_user" WHERE (true) AND ("user_id" IS NOT NULL) GROUP BY "user_id" HAVING count(*)>1) d;

-- public.app_user / UNIQUE / uq_app_user_id_type
SELECT count(*) violations FROM (SELECT "user_id","user_type" FROM "public"."app_user" WHERE (true) AND ("user_id" IS NOT NULL AND "user_type" IS NOT NULL) GROUP BY "user_id","user_type" HAVING count(*)>1) d;

-- public.app_user / UNIQUE / uq_app_user_login_id
SELECT count(*) violations FROM (SELECT "login_id" FROM "public"."app_user" WHERE (true) AND ("login_id" IS NOT NULL) GROUP BY "login_id" HAVING count(*)>1) d;

-- public.attachment / NOT NULL / attachment_id
SELECT count(*) violations FROM "public"."attachment" WHERE "attachment_id" IS NULL;

-- public.attachment / NOT NULL / application_id
SELECT count(*) violations FROM "public"."attachment" WHERE "application_id" IS NULL;

-- public.attachment / NOT NULL / file_name
SELECT count(*) violations FROM "public"."attachment" WHERE "file_name" IS NULL;

-- public.attachment / NOT NULL / file_path
SELECT count(*) violations FROM "public"."attachment" WHERE "file_path" IS NULL;

-- public.attachment / NOT NULL / uploaded_at
SELECT count(*) violations FROM "public"."attachment" WHERE "uploaded_at" IS NULL;

-- public.attachment / FK / fk_attachment_mileage_application
SELECT count(*) violations FROM "public"."attachment" s WHERE s."application_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."mileage_application" p WHERE s."application_id"=p."application_id");

-- public.attachment / PK / pk_attachment
SELECT count(*) violations FROM (SELECT "attachment_id" FROM "public"."attachment" WHERE (true) AND ("attachment_id" IS NOT NULL) GROUP BY "attachment_id" HAVING count(*)>1) d;

-- public.budget_item / NOT NULL / budget_item_id
SELECT count(*) violations FROM "public"."budget_item" WHERE "budget_item_id" IS NULL;

-- public.budget_item / NOT NULL / item_code
SELECT count(*) violations FROM "public"."budget_item" WHERE "item_code" IS NULL;

-- public.budget_item / NOT NULL / item_name
SELECT count(*) violations FROM "public"."budget_item" WHERE "item_name" IS NULL;

-- public.budget_item / NOT NULL / is_active
SELECT count(*) violations FROM "public"."budget_item" WHERE "is_active" IS NULL;

-- public.budget_item / PK / budget_item_pkey
SELECT count(*) violations FROM (SELECT "budget_item_id" FROM "public"."budget_item" WHERE (true) AND ("budget_item_id" IS NOT NULL) GROUP BY "budget_item_id" HAVING count(*)>1) d;

-- public.budget_item / UNIQUE / uq_budget_item_code
SELECT count(*) violations FROM (SELECT "item_code" FROM "public"."budget_item" WHERE (true) AND ("item_code" IS NOT NULL) GROUP BY "item_code" HAVING count(*)>1) d;

-- public.budget_project / NOT NULL / project_id
SELECT count(*) violations FROM "public"."budget_project" WHERE "project_id" IS NULL;

-- public.budget_project / NOT NULL / project_year
SELECT count(*) violations FROM "public"."budget_project" WHERE "project_year" IS NULL;

-- public.budget_project / NOT NULL / project_phase
SELECT count(*) violations FROM "public"."budget_project" WHERE "project_phase" IS NULL;

-- public.budget_project / NOT NULL / project_name
SELECT count(*) violations FROM "public"."budget_project" WHERE "project_name" IS NULL;

-- public.budget_project / NOT NULL / start_date
SELECT count(*) violations FROM "public"."budget_project" WHERE "start_date" IS NULL;

-- public.budget_project / NOT NULL / end_date
SELECT count(*) violations FROM "public"."budget_project" WHERE "end_date" IS NULL;

-- public.budget_project / NOT NULL / status
SELECT count(*) violations FROM "public"."budget_project" WHERE "status" IS NULL;

-- public.budget_project / CHECK / ck_budget_project_dates
SELECT count(*) violations FROM "public"."budget_project" WHERE ((end_date >= start_date)) IS FALSE;

-- public.budget_project / CHECK / ck_budget_project_phase
SELECT count(*) violations FROM "public"."budget_project" WHERE ((project_phase > 0)) IS FALSE;

-- public.budget_project / CHECK / ck_budget_project_status
SELECT count(*) violations FROM "public"."budget_project" WHERE (((status)::text = ANY ((ARRAY['PLANNED'::character varying, 'ACTIVE'::character varying, 'COMPLETED'::character varying, 'CANCELLED'::character varying])::text[]))) IS FALSE;

-- public.budget_project / CHECK / ck_budget_project_year
SELECT count(*) violations FROM "public"."budget_project" WHERE (((project_year >= 2000) AND (project_year <= 2100))) IS FALSE;

-- public.budget_project / PK / pk_budget_project
SELECT count(*) violations FROM (SELECT "project_id" FROM "public"."budget_project" WHERE (true) AND ("project_id" IS NOT NULL) GROUP BY "project_id" HAVING count(*)>1) d;

-- public.budget_project / UNIQUE / uq_budget_project_year_phase
SELECT count(*) violations FROM (SELECT "project_year","project_phase" FROM "public"."budget_project" WHERE (true) AND ("project_year" IS NOT NULL AND "project_phase" IS NOT NULL) GROUP BY "project_year","project_phase" HAVING count(*)>1) d;

-- public.campus / NOT NULL / campus_code
SELECT count(*) violations FROM "public"."campus" WHERE "campus_code" IS NULL;

-- public.campus / NOT NULL / campus_name
SELECT count(*) violations FROM "public"."campus" WHERE "campus_name" IS NULL;

-- public.campus / NOT NULL / is_active
SELECT count(*) violations FROM "public"."campus" WHERE "is_active" IS NULL;

-- public.campus / PK / campus_pkey
SELECT count(*) violations FROM (SELECT "campus_code" FROM "public"."campus" WHERE (true) AND ("campus_code" IS NOT NULL) GROUP BY "campus_code" HAVING count(*)>1) d;

-- public.change_log / NOT NULL / log_id
SELECT count(*) violations FROM "public"."change_log" WHERE "log_id" IS NULL;

-- public.change_log / NOT NULL / target_type
SELECT count(*) violations FROM "public"."change_log" WHERE "target_type" IS NULL;

-- public.change_log / NOT NULL / target_id
SELECT count(*) violations FROM "public"."change_log" WHERE "target_id" IS NULL;

-- public.change_log / NOT NULL / action_type
SELECT count(*) violations FROM "public"."change_log" WHERE "action_type" IS NULL;

-- public.change_log / NOT NULL / processed_by
SELECT count(*) violations FROM "public"."change_log" WHERE "processed_by" IS NULL;

-- public.change_log / NOT NULL / processed_at
SELECT count(*) violations FROM "public"."change_log" WHERE "processed_at" IS NULL;

-- public.change_log / CHECK / ck_change_log_action_type
SELECT count(*) violations FROM "public"."change_log" WHERE (((action_type)::text = ANY ((ARRAY['CREATE'::character varying, 'UPDATE'::character varying, 'APPROVE'::character varying, 'REJECT'::character varying, 'CANCEL'::character varying, 'DELETE'::character varying, 'REVOKE'::character varying])::text[]))) IS FALSE;

-- public.change_log / FK / fk_change_log_processed_by
SELECT count(*) violations FROM "public"."change_log" s WHERE s."processed_by" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."app_user" p WHERE s."processed_by"=p."user_id");

-- public.change_log / PK / change_log_pkey
SELECT count(*) violations FROM (SELECT "log_id" FROM "public"."change_log" WHERE (true) AND ("log_id" IS NOT NULL) GROUP BY "log_id" HAVING count(*)>1) d;

-- public.college / NOT NULL / college_code
SELECT count(*) violations FROM "public"."college" WHERE "college_code" IS NULL;

-- public.college / NOT NULL / college_name
SELECT count(*) violations FROM "public"."college" WHERE "college_name" IS NULL;

-- public.college / NOT NULL / is_active
SELECT count(*) violations FROM "public"."college" WHERE "is_active" IS NULL;

-- public.college / PK / college_pkey
SELECT count(*) violations FROM (SELECT "college_code" FROM "public"."college" WHERE (true) AND ("college_code" IS NOT NULL) GROUP BY "college_code" HAVING count(*)>1) d;

-- public.department / NOT NULL / dept_code
SELECT count(*) violations FROM "public"."department" WHERE "dept_code" IS NULL;

-- public.department / NOT NULL / dept_name
SELECT count(*) violations FROM "public"."department" WHERE "dept_name" IS NULL;

-- public.department / NOT NULL / college_code
SELECT count(*) violations FROM "public"."department" WHERE "college_code" IS NULL;

-- public.department / NOT NULL / campus_code
SELECT count(*) violations FROM "public"."department" WHERE "campus_code" IS NULL;

-- public.department / NOT NULL / track_type
SELECT count(*) violations FROM "public"."department" WHERE "track_type" IS NULL;

-- public.department / NOT NULL / is_active
SELECT count(*) violations FROM "public"."department" WHERE "is_active" IS NULL;

-- public.department / CHECK / ck_department_track_type
SELECT count(*) violations FROM "public"."department" WHERE ((track_type = ANY (ARRAY['ENG'::bpchar, 'DAI'::bpchar]))) IS FALSE;

-- public.department / FK / fk_department_campus
SELECT count(*) violations FROM "public"."department" s WHERE s."campus_code" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."campus" p WHERE s."campus_code"=p."campus_code");

-- public.department / FK / fk_department_college
SELECT count(*) violations FROM "public"."department" s WHERE s."college_code" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."college" p WHERE s."college_code"=p."college_code");

-- public.department / PK / department_pkey
SELECT count(*) violations FROM (SELECT "dept_code" FROM "public"."department" WHERE (true) AND ("dept_code" IS NOT NULL) GROUP BY "dept_code" HAVING count(*)>1) d;

-- public.expenditure / NOT NULL / expenditure_id
SELECT count(*) violations FROM "public"."expenditure" WHERE "expenditure_id" IS NULL;

-- public.expenditure / NOT NULL / project_id
SELECT count(*) violations FROM "public"."expenditure" WHERE "project_id" IS NULL;

-- public.expenditure / NOT NULL / budget_item_id
SELECT count(*) violations FROM "public"."expenditure" WHERE "budget_item_id" IS NULL;

-- public.expenditure / NOT NULL / expenditure_date
SELECT count(*) violations FROM "public"."expenditure" WHERE "expenditure_date" IS NULL;

-- public.expenditure / NOT NULL / subject_type_code
SELECT count(*) violations FROM "public"."expenditure" WHERE "subject_type_code" IS NULL;

-- public.expenditure / NOT NULL / professor_id
SELECT count(*) violations FROM "public"."expenditure" WHERE "professor_id" IS NULL;

-- public.expenditure / NOT NULL / amount
SELECT count(*) violations FROM "public"."expenditure" WHERE "amount" IS NULL;

-- public.expenditure / NOT NULL / description
SELECT count(*) violations FROM "public"."expenditure" WHERE "description" IS NULL;

-- public.expenditure / NOT NULL / status
SELECT count(*) violations FROM "public"."expenditure" WHERE "status" IS NULL;

-- public.expenditure / NOT NULL / created_by
SELECT count(*) violations FROM "public"."expenditure" WHERE "created_by" IS NULL;

-- public.expenditure / NOT NULL / created_at
SELECT count(*) violations FROM "public"."expenditure" WHERE "created_at" IS NULL;

-- public.expenditure / CHECK / ck_expenditure_amount
SELECT count(*) violations FROM "public"."expenditure" WHERE ((amount > 0)) IS FALSE;

-- public.expenditure / CHECK / ck_expenditure_description
SELECT count(*) violations FROM "public"."expenditure" WHERE ((btrim((description)::text) <> ''::text)) IS FALSE;

-- public.expenditure / CHECK / ck_expenditure_processing
SELECT count(*) violations FROM "public"."expenditure" WHERE (((((status)::text = ANY ((ARRAY['PENDING'::character varying, 'CANCELLED'::character varying])::text[])) AND (approved_by IS NULL) AND (approved_at IS NULL)) OR (((status)::text = ANY ((ARRAY['APPROVED'::character varying, 'REJECTED'::character varying])::text[])) AND (approved_by IS NOT NULL) AND (approved_at IS NOT NULL)))) IS FALSE;

-- public.expenditure / CHECK / ck_expenditure_status
SELECT count(*) violations FROM "public"."expenditure" WHERE (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying, 'REJECTED'::character varying, 'CANCELLED'::character varying])::text[]))) IS FALSE;

-- public.expenditure / FK / fk_expenditure_approved_by
SELECT count(*) violations FROM "public"."expenditure" s WHERE s."approved_by" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."app_user" p WHERE s."approved_by"=p."user_id");

-- public.expenditure / FK / fk_expenditure_created_by
SELECT count(*) violations FROM "public"."expenditure" s WHERE s."created_by" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."app_user" p WHERE s."created_by"=p."user_id");

-- public.expenditure / FK / fk_expenditure_initial_budget
SELECT count(*) violations FROM "public"."expenditure" s WHERE s."project_id" IS NOT NULL AND s."budget_item_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."initial_budget" p WHERE s."project_id"=p."project_id" AND s."budget_item_id"=p."budget_item_id");

-- public.expenditure / FK / fk_expenditure_professor
SELECT count(*) violations FROM "public"."expenditure" s WHERE s."professor_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."professor" p WHERE s."professor_id"=p."professor_id");

-- public.expenditure / FK / fk_expenditure_program
SELECT count(*) violations FROM "public"."expenditure" s WHERE s."program_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."program" p WHERE s."program_id"=p."program_id");

-- public.expenditure / FK / fk_expenditure_subject_type
SELECT count(*) violations FROM "public"."expenditure" s WHERE s."subject_type_code" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."expenditure_subject_type" p WHERE s."subject_type_code"=p."subject_type_code");

-- public.expenditure / PK / pk_expenditure
SELECT count(*) violations FROM (SELECT "expenditure_id" FROM "public"."expenditure" WHERE (true) AND ("expenditure_id" IS NOT NULL) GROUP BY "expenditure_id" HAVING count(*)>1) d;

-- public.expenditure_subject_type / NOT NULL / subject_type_code
SELECT count(*) violations FROM "public"."expenditure_subject_type" WHERE "subject_type_code" IS NULL;

-- public.expenditure_subject_type / NOT NULL / subject_type_name
SELECT count(*) violations FROM "public"."expenditure_subject_type" WHERE "subject_type_name" IS NULL;

-- public.expenditure_subject_type / PK / expenditure_subject_type_pkey
SELECT count(*) violations FROM (SELECT "subject_type_code" FROM "public"."expenditure_subject_type" WHERE (true) AND ("subject_type_code" IS NOT NULL) GROUP BY "subject_type_code" HAVING count(*)>1) d;

-- public.initial_budget / NOT NULL / project_id
SELECT count(*) violations FROM "public"."initial_budget" WHERE "project_id" IS NULL;

-- public.initial_budget / NOT NULL / budget_item_id
SELECT count(*) violations FROM "public"."initial_budget" WHERE "budget_item_id" IS NULL;

-- public.initial_budget / NOT NULL / initial_amount
SELECT count(*) violations FROM "public"."initial_budget" WHERE "initial_amount" IS NULL;

-- public.initial_budget / NOT NULL / expenditure_limit
SELECT count(*) violations FROM "public"."initial_budget" WHERE "expenditure_limit" IS NULL;

-- public.initial_budget / NOT NULL / status
SELECT count(*) violations FROM "public"."initial_budget" WHERE "status" IS NULL;

-- public.initial_budget / NOT NULL / created_by
SELECT count(*) violations FROM "public"."initial_budget" WHERE "created_by" IS NULL;

-- public.initial_budget / NOT NULL / created_at
SELECT count(*) violations FROM "public"."initial_budget" WHERE "created_at" IS NULL;

-- public.initial_budget / CHECK / ck_initial_budget_expenditure_limit
SELECT count(*) violations FROM "public"."initial_budget" WHERE ((expenditure_limit >= 0)) IS FALSE;

-- public.initial_budget / CHECK / ck_initial_budget_initial_amount
SELECT count(*) violations FROM "public"."initial_budget" WHERE ((initial_amount >= 0)) IS FALSE;

-- public.initial_budget / CHECK / ck_initial_budget_limit
SELECT count(*) violations FROM "public"."initial_budget" WHERE ((expenditure_limit <= initial_amount)) IS FALSE;

-- public.initial_budget / CHECK / ck_initial_budget_status
SELECT count(*) violations FROM "public"."initial_budget" WHERE (((status)::text = ANY ((ARRAY['UNCONFIRMED'::character varying, 'CONFIRMED'::character varying])::text[]))) IS FALSE;

-- public.initial_budget / FK / fk_initial_budget_budget_item
SELECT count(*) violations FROM "public"."initial_budget" s WHERE s."budget_item_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."budget_item" p WHERE s."budget_item_id"=p."budget_item_id");

-- public.initial_budget / FK / fk_initial_budget_created_by
SELECT count(*) violations FROM "public"."initial_budget" s WHERE s."created_by" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."app_user" p WHERE s."created_by"=p."user_id");

-- public.initial_budget / FK / fk_initial_budget_project
SELECT count(*) violations FROM "public"."initial_budget" s WHERE s."project_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."budget_project" p WHERE s."project_id"=p."project_id");

-- public.initial_budget / PK / pk_initial_budget
SELECT count(*) violations FROM (SELECT "project_id","budget_item_id" FROM "public"."initial_budget" WHERE (true) AND ("project_id" IS NOT NULL AND "budget_item_id" IS NOT NULL) GROUP BY "project_id","budget_item_id" HAVING count(*)>1) d;

-- public.mileage_application / NOT NULL / application_id
SELECT count(*) violations FROM "public"."mileage_application" WHERE "application_id" IS NULL;

-- public.mileage_application / NOT NULL / student_no
SELECT count(*) violations FROM "public"."mileage_application" WHERE "student_no" IS NULL;

-- public.mileage_application / NOT NULL / source_type
SELECT count(*) violations FROM "public"."mileage_application" WHERE "source_type" IS NULL;

-- public.mileage_application / NOT NULL / registration_path
SELECT count(*) violations FROM "public"."mileage_application" WHERE "registration_path" IS NULL;

-- public.mileage_application / NOT NULL / registered_by
SELECT count(*) violations FROM "public"."mileage_application" WHERE "registered_by" IS NULL;

-- public.mileage_application / NOT NULL / requested_mileage
SELECT count(*) violations FROM "public"."mileage_application" WHERE "requested_mileage" IS NULL;

-- public.mileage_application / NOT NULL / applied_at
SELECT count(*) violations FROM "public"."mileage_application" WHERE "applied_at" IS NULL;

-- public.mileage_application / NOT NULL / status
SELECT count(*) violations FROM "public"."mileage_application" WHERE "status" IS NULL;

-- public.mileage_application / CHECK / ck_mileage_application_participation_type
SELECT count(*) violations FROM "public"."mileage_application" WHERE (((participation_type IS NULL) OR ((participation_type)::text = ANY ((ARRAY['PARTICIPATION'::character varying, 'AWARD'::character varying])::text[])))) IS FALSE;

-- public.mileage_application / CHECK / ck_mileage_application_processing
SELECT count(*) violations FROM "public"."mileage_application" WHERE (((((status)::text = ANY ((ARRAY['PENDING'::character varying, 'CANCELLED'::character varying])::text[])) AND (approved_by IS NULL) AND (approved_at IS NULL)) OR (((status)::text = ANY ((ARRAY['APPROVED'::character varying, 'REJECTED'::character varying, 'REVOKED'::character varying])::text[])) AND (approved_by IS NOT NULL) AND (approved_at IS NOT NULL)))) IS FALSE;

-- public.mileage_application / CHECK / ck_mileage_application_registration_path
SELECT count(*) violations FROM "public"."mileage_application" WHERE (((registration_path)::text = ANY ((ARRAY['STUDENT_REQUEST'::character varying, 'ADMIN_DIRECT'::character varying])::text[]))) IS FALSE;

-- public.mileage_application / CHECK / ck_mileage_application_requested_mileage
SELECT count(*) violations FROM "public"."mileage_application" WHERE ((requested_mileage > 0)) IS FALSE;

-- public.mileage_application / CHECK / ck_mileage_application_source_reference
SELECT count(*) violations FROM "public"."mileage_application" WHERE (((((source_type)::text = 'PROGRAM'::text) AND (program_id IS NOT NULL) AND (topcit_score_id IS NULL) AND (participation_type IS NOT NULL)) OR (((source_type)::text = 'TOPCIT'::text) AND (program_id IS NULL) AND (topcit_score_id IS NOT NULL) AND (participation_type IS NULL)))) IS FALSE;

-- public.mileage_application / CHECK / ck_mileage_application_source_type
SELECT count(*) violations FROM "public"."mileage_application" WHERE (((source_type)::text = ANY ((ARRAY['PROGRAM'::character varying, 'TOPCIT'::character varying])::text[]))) IS FALSE;

-- public.mileage_application / CHECK / ck_mileage_application_status
SELECT count(*) violations FROM "public"."mileage_application" WHERE (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying, 'REJECTED'::character varying, 'CANCELLED'::character varying, 'REVOKED'::character varying])::text[]))) IS FALSE;

-- public.mileage_application / CHECK / ck_mileage_application_student_registration
SELECT count(*) violations FROM "public"."mileage_application" WHERE ((((registration_path)::text <> 'STUDENT_REQUEST'::text) OR ((registered_by)::text = (student_no)::text))) IS FALSE;

-- public.mileage_application / FK / fk_mileage_application_approved_by_app_user
SELECT count(*) violations FROM "public"."mileage_application" s WHERE s."approved_by" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."app_user" p WHERE s."approved_by"=p."user_id");

-- public.mileage_application / FK / fk_mileage_application_program
SELECT count(*) violations FROM "public"."mileage_application" s WHERE s."program_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."program" p WHERE s."program_id"=p."program_id");

-- public.mileage_application / FK / fk_mileage_application_registered_by_app_user
SELECT count(*) violations FROM "public"."mileage_application" s WHERE s."registered_by" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."app_user" p WHERE s."registered_by"=p."user_id");

-- public.mileage_application / FK / fk_mileage_application_student
SELECT count(*) violations FROM "public"."mileage_application" s WHERE s."student_no" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."student" p WHERE s."student_no"=p."student_no");

-- public.mileage_application / FK / fk_mileage_application_topcit_score
SELECT count(*) violations FROM "public"."mileage_application" s WHERE s."topcit_score_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."topcit_score" p WHERE s."topcit_score_id"=p."score_id");

-- public.mileage_application / PK / pk_mileage_application
SELECT count(*) violations FROM (SELECT "application_id" FROM "public"."mileage_application" WHERE (true) AND ("application_id" IS NOT NULL) GROUP BY "application_id" HAVING count(*)>1) d;

-- public.mileage_application / UNIQUE / uq_mileage_application_active_program
SELECT count(*) violations FROM (SELECT "student_no","program_id" FROM "public"."mileage_application" WHERE ((((source_type)::text = 'PROGRAM'::text) AND ((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying])::text[])))) AND ("student_no" IS NOT NULL AND "program_id" IS NOT NULL) GROUP BY "student_no","program_id" HAVING count(*)>1) d;

-- public.mileage_application / UNIQUE / uq_mileage_application_active_topcit
SELECT count(*) violations FROM (SELECT "topcit_score_id" FROM "public"."mileage_application" WHERE ((((source_type)::text = 'TOPCIT'::text) AND ((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying])::text[])))) AND ("topcit_score_id" IS NOT NULL) GROUP BY "topcit_score_id" HAVING count(*)>1) d;

-- public.mileage_criteria / NOT NULL / program_id
SELECT count(*) violations FROM "public"."mileage_criteria" WHERE "program_id" IS NULL;

-- public.mileage_criteria / CHECK / ck_mileage_criteria_award_mileage
SELECT count(*) violations FROM "public"."mileage_criteria" WHERE (((award_mileage IS NULL) OR (award_mileage >= 0))) IS FALSE;

-- public.mileage_criteria / CHECK / ck_mileage_criteria_participation_mileage
SELECT count(*) violations FROM "public"."mileage_criteria" WHERE (((participation_mileage IS NULL) OR (participation_mileage >= 0))) IS FALSE;

-- public.mileage_criteria / CHECK / ck_mileage_criteria_value_required
SELECT count(*) violations FROM "public"."mileage_criteria" WHERE (((participation_mileage IS NOT NULL) OR (award_mileage IS NOT NULL))) IS FALSE;

-- public.mileage_criteria / FK / fk_mileage_criteria_program
SELECT count(*) violations FROM "public"."mileage_criteria" s WHERE s."program_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."program" p WHERE s."program_id"=p."program_id");

-- public.mileage_criteria / PK / pk_mileage_criteria
SELECT count(*) violations FROM (SELECT "program_id" FROM "public"."mileage_criteria" WHERE (true) AND ("program_id" IS NOT NULL) GROUP BY "program_id" HAVING count(*)>1) d;

-- public.permission / NOT NULL / permission_id
SELECT count(*) violations FROM "public"."permission" WHERE "permission_id" IS NULL;

-- public.permission / NOT NULL / permission_code
SELECT count(*) violations FROM "public"."permission" WHERE "permission_code" IS NULL;

-- public.permission / NOT NULL / permission_name
SELECT count(*) violations FROM "public"."permission" WHERE "permission_name" IS NULL;

-- public.permission / PK / permission_pkey
SELECT count(*) violations FROM (SELECT "permission_id" FROM "public"."permission" WHERE (true) AND ("permission_id" IS NOT NULL) GROUP BY "permission_id" HAVING count(*)>1) d;

-- public.permission / UNIQUE / uq_permission_code
SELECT count(*) violations FROM (SELECT "permission_code" FROM "public"."permission" WHERE (true) AND ("permission_code" IS NOT NULL) GROUP BY "permission_code" HAVING count(*)>1) d;

-- public.professor / NOT NULL / professor_id
SELECT count(*) violations FROM "public"."professor" WHERE "professor_id" IS NULL;

-- public.professor / NOT NULL / professor_name
SELECT count(*) violations FROM "public"."professor" WHERE "professor_name" IS NULL;

-- public.professor / NOT NULL / is_active
SELECT count(*) violations FROM "public"."professor" WHERE "is_active" IS NULL;

-- public.professor / PK / professor_pkey
SELECT count(*) violations FROM (SELECT "professor_id" FROM "public"."professor" WHERE (true) AND ("professor_id" IS NOT NULL) GROUP BY "professor_id" HAVING count(*)>1) d;

-- public.program / NOT NULL / program_id
SELECT count(*) violations FROM "public"."program" WHERE "program_id" IS NULL;

-- public.program / NOT NULL / program_type_code
SELECT count(*) violations FROM "public"."program" WHERE "program_type_code" IS NULL;

-- public.program / NOT NULL / program_name
SELECT count(*) violations FROM "public"."program" WHERE "program_name" IS NULL;

-- public.program / NOT NULL / program_date
SELECT count(*) violations FROM "public"."program" WHERE "program_date" IS NULL;

-- public.program / CHECK / ck_program_capacity
SELECT count(*) violations FROM "public"."program" WHERE (((capacity IS NULL) OR (capacity > 0))) IS FALSE;

-- public.program / FK / fk_program_program_type
SELECT count(*) violations FROM "public"."program" s WHERE s."program_type_code" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."program_type" p WHERE s."program_type_code"=p."program_type_code");

-- public.program / PK / pk_program
SELECT count(*) violations FROM (SELECT "program_id" FROM "public"."program" WHERE (true) AND ("program_id" IS NOT NULL) GROUP BY "program_id" HAVING count(*)>1) d;

-- public.program_type / NOT NULL / program_type_code
SELECT count(*) violations FROM "public"."program_type" WHERE "program_type_code" IS NULL;

-- public.program_type / NOT NULL / program_type_name
SELECT count(*) violations FROM "public"."program_type" WHERE "program_type_name" IS NULL;

-- public.program_type / NOT NULL / is_active
SELECT count(*) violations FROM "public"."program_type" WHERE "is_active" IS NULL;

-- public.program_type / PK / program_type_pkey
SELECT count(*) violations FROM (SELECT "program_type_code" FROM "public"."program_type" WHERE (true) AND ("program_type_code" IS NOT NULL) GROUP BY "program_type_code" HAVING count(*)>1) d;

-- public.role / NOT NULL / role_id
SELECT count(*) violations FROM "public"."role" WHERE "role_id" IS NULL;

-- public.role / NOT NULL / role_name
SELECT count(*) violations FROM "public"."role" WHERE "role_name" IS NULL;

-- public.role / PK / role_pkey
SELECT count(*) violations FROM (SELECT "role_id" FROM "public"."role" WHERE (true) AND ("role_id" IS NOT NULL) GROUP BY "role_id" HAVING count(*)>1) d;

-- public.role / UNIQUE / uq_role_role_name
SELECT count(*) violations FROM (SELECT "role_name" FROM "public"."role" WHERE (true) AND ("role_name" IS NOT NULL) GROUP BY "role_name" HAVING count(*)>1) d;

-- public.role_permission / NOT NULL / role_id
SELECT count(*) violations FROM "public"."role_permission" WHERE "role_id" IS NULL;

-- public.role_permission / NOT NULL / permission_id
SELECT count(*) violations FROM "public"."role_permission" WHERE "permission_id" IS NULL;

-- public.role_permission / FK / fk_role_permission_permission
SELECT count(*) violations FROM "public"."role_permission" s WHERE s."permission_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."permission" p WHERE s."permission_id"=p."permission_id");

-- public.role_permission / FK / fk_role_permission_role
SELECT count(*) violations FROM "public"."role_permission" s WHERE s."role_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."role" p WHERE s."role_id"=p."role_id");

-- public.role_permission / PK / pk_role_permission
SELECT count(*) violations FROM (SELECT "role_id","permission_id" FROM "public"."role_permission" WHERE (true) AND ("role_id" IS NOT NULL AND "permission_id" IS NOT NULL) GROUP BY "role_id","permission_id" HAVING count(*)>1) d;

-- public.student / NOT NULL / student_no
SELECT count(*) violations FROM "public"."student" WHERE "student_no" IS NULL;

-- public.student / NOT NULL / user_type
SELECT count(*) violations FROM "public"."student" WHERE "user_type" IS NULL;

-- public.student / NOT NULL / dept_code
SELECT count(*) violations FROM "public"."student" WHERE "dept_code" IS NULL;

-- public.student / NOT NULL / grade
SELECT count(*) violations FROM "public"."student" WHERE "grade" IS NULL;

-- public.student / NOT NULL / enrollment_status
SELECT count(*) violations FROM "public"."student" WHERE "enrollment_status" IS NULL;

-- public.student / NOT NULL / admission_type
SELECT count(*) violations FROM "public"."student" WHERE "admission_type" IS NULL;

-- public.student / NOT NULL / admission_date
SELECT count(*) violations FROM "public"."student" WHERE "admission_date" IS NULL;

-- public.student / NOT NULL / sms_opt_in
SELECT count(*) violations FROM "public"."student" WHERE "sms_opt_in" IS NULL;

-- public.student / NOT NULL / cumulative_mileage
SELECT count(*) violations FROM "public"."student" WHERE "cumulative_mileage" IS NULL;

-- public.student / CHECK / ck_student_admission_type
SELECT count(*) violations FROM "public"."student" WHERE (((admission_type)::text = ANY ((ARRAY['NEW'::character varying, 'TRANSFER'::character varying])::text[]))) IS FALSE;

-- public.student / CHECK / ck_student_cumulative_mileage
SELECT count(*) violations FROM "public"."student" WHERE ((cumulative_mileage >= 0)) IS FALSE;

-- public.student / CHECK / ck_student_email
SELECT count(*) violations FROM "public"."student" WHERE (((email IS NULL) OR ((email)::text ~~ '%_@_%'::text))) IS FALSE;

-- public.student / CHECK / ck_student_enrollment_status
SELECT count(*) violations FROM "public"."student" WHERE (((enrollment_status)::text = ANY ((ARRAY['ENROLLED'::character varying, 'ON_LEAVE'::character varying, 'GRADUATED'::character varying, 'WITHDRAWN'::character varying])::text[]))) IS FALSE;

-- public.student / CHECK / ck_student_grade
SELECT count(*) violations FROM "public"."student" WHERE (((grade >= 1) AND (grade <= 4))) IS FALSE;

-- public.student / CHECK / ck_student_status_change_pair
SELECT count(*) violations FROM "public"."student" WHERE (((status_change_type IS NULL) = (status_change_date IS NULL))) IS FALSE;

-- public.student / CHECK / ck_student_user_type
SELECT count(*) violations FROM "public"."student" WHERE (((user_type)::text = 'STUDENT'::text)) IS FALSE;

-- public.student / FK / fk_student_app_user
SELECT count(*) violations FROM "public"."student" s WHERE s."student_no" IS NOT NULL AND s."user_type" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."app_user" p WHERE s."student_no"=p."user_id" AND s."user_type"=p."user_type");

-- public.student / FK / fk_student_department
SELECT count(*) violations FROM "public"."student" s WHERE s."dept_code" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."department" p WHERE s."dept_code"=p."dept_code");

-- public.student / PK / student_pkey
SELECT count(*) violations FROM (SELECT "student_no" FROM "public"."student" WHERE (true) AND ("student_no" IS NOT NULL) GROUP BY "student_no" HAVING count(*)>1) d;

-- public.student_info_change_request / NOT NULL / request_id
SELECT count(*) violations FROM "public"."student_info_change_request" WHERE "request_id" IS NULL;

-- public.student_info_change_request / NOT NULL / student_no
SELECT count(*) violations FROM "public"."student_info_change_request" WHERE "student_no" IS NULL;

-- public.student_info_change_request / NOT NULL / field_name
SELECT count(*) violations FROM "public"."student_info_change_request" WHERE "field_name" IS NULL;

-- public.student_info_change_request / NOT NULL / new_value
SELECT count(*) violations FROM "public"."student_info_change_request" WHERE "new_value" IS NULL;

-- public.student_info_change_request / NOT NULL / requested_at
SELECT count(*) violations FROM "public"."student_info_change_request" WHERE "requested_at" IS NULL;

-- public.student_info_change_request / NOT NULL / status
SELECT count(*) violations FROM "public"."student_info_change_request" WHERE "status" IS NULL;

-- public.student_info_change_request / CHECK / ck_sicr_field_name
SELECT count(*) violations FROM "public"."student_info_change_request" WHERE (((field_name)::text = ANY ((ARRAY['phone_number'::character varying, 'email'::character varying, 'sms_opt_in'::character varying])::text[]))) IS FALSE;

-- public.student_info_change_request / CHECK / ck_sicr_processed
SELECT count(*) violations FROM "public"."student_info_change_request" WHERE (((((status)::text = 'PENDING'::text) AND (processed_by IS NULL) AND (processed_at IS NULL)) OR (((status)::text <> 'PENDING'::text) AND (processed_by IS NOT NULL) AND (processed_at IS NOT NULL)))) IS FALSE;

-- public.student_info_change_request / CHECK / ck_sicr_status
SELECT count(*) violations FROM "public"."student_info_change_request" WHERE (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying, 'REJECTED'::character varying])::text[]))) IS FALSE;

-- public.student_info_change_request / FK / fk_sicr_processed_by
SELECT count(*) violations FROM "public"."student_info_change_request" s WHERE s."processed_by" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."app_user" p WHERE s."processed_by"=p."user_id");

-- public.student_info_change_request / FK / fk_sicr_student
SELECT count(*) violations FROM "public"."student_info_change_request" s WHERE s."student_no" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."student" p WHERE s."student_no"=p."student_no");

-- public.student_info_change_request / PK / student_info_change_request_pkey
SELECT count(*) violations FROM (SELECT "request_id" FROM "public"."student_info_change_request" WHERE (true) AND ("request_id" IS NOT NULL) GROUP BY "request_id" HAVING count(*)>1) d;

-- public.student_info_change_request / UNIQUE / uq_sicr_one_pending
SELECT count(*) violations FROM (SELECT "student_no","field_name" FROM "public"."student_info_change_request" WHERE (((status)::text = 'PENDING'::text)) AND ("student_no" IS NOT NULL AND "field_name" IS NOT NULL) GROUP BY "student_no","field_name" HAVING count(*)>1) d;

-- public.survey / NOT NULL / survey_id
SELECT count(*) violations FROM "public"."survey" WHERE "survey_id" IS NULL;

-- public.survey / NOT NULL / program_id
SELECT count(*) violations FROM "public"."survey" WHERE "program_id" IS NULL;

-- public.survey / NOT NULL / survey_name
SELECT count(*) violations FROM "public"."survey" WHERE "survey_name" IS NULL;

-- public.survey / NOT NULL / start_date
SELECT count(*) violations FROM "public"."survey" WHERE "start_date" IS NULL;

-- public.survey / NOT NULL / end_date
SELECT count(*) violations FROM "public"."survey" WHERE "end_date" IS NULL;

-- public.survey / NOT NULL / status
SELECT count(*) violations FROM "public"."survey" WHERE "status" IS NULL;

-- public.survey / CHECK / ck_survey_period
SELECT count(*) violations FROM "public"."survey" WHERE ((end_date >= start_date)) IS FALSE;

-- public.survey / CHECK / ck_survey_status
SELECT count(*) violations FROM "public"."survey" WHERE (((status)::text = ANY ((ARRAY['DRAFT'::character varying, 'OPEN'::character varying, 'CLOSED'::character varying])::text[]))) IS FALSE;

-- public.survey / FK / fk_survey_program
SELECT count(*) violations FROM "public"."survey" s WHERE s."program_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."program" p WHERE s."program_id"=p."program_id");

-- public.survey / PK / pk_survey
SELECT count(*) violations FROM (SELECT "survey_id" FROM "public"."survey" WHERE (true) AND ("survey_id" IS NOT NULL) GROUP BY "survey_id" HAVING count(*)>1) d;

-- public.survey / UNIQUE / uq_survey_program_name
SELECT count(*) violations FROM (SELECT "program_id","survey_name" FROM "public"."survey" WHERE (true) AND ("program_id" IS NOT NULL AND "survey_name" IS NOT NULL) GROUP BY "program_id","survey_name" HAVING count(*)>1) d;

-- public.survey_question / NOT NULL / question_id
SELECT count(*) violations FROM "public"."survey_question" WHERE "question_id" IS NULL;

-- public.survey_question / NOT NULL / survey_id
SELECT count(*) violations FROM "public"."survey_question" WHERE "survey_id" IS NULL;

-- public.survey_question / NOT NULL / category_code
SELECT count(*) violations FROM "public"."survey_question" WHERE "category_code" IS NULL;

-- public.survey_question / NOT NULL / display_order
SELECT count(*) violations FROM "public"."survey_question" WHERE "display_order" IS NULL;

-- public.survey_question / NOT NULL / question_text
SELECT count(*) violations FROM "public"."survey_question" WHERE "question_text" IS NULL;

-- public.survey_question / NOT NULL / question_type
SELECT count(*) violations FROM "public"."survey_question" WHERE "question_type" IS NULL;

-- public.survey_question / CHECK / ck_survey_question_display_order
SELECT count(*) violations FROM "public"."survey_question" WHERE ((display_order > 0)) IS FALSE;

-- public.survey_question / CHECK / ck_survey_question_scale
SELECT count(*) violations FROM "public"."survey_question" WHERE (((((question_type)::text = 'SCALE'::text) AND (scale_max IS NOT NULL) AND (scale_max = 5)) OR (((question_type)::text = 'TEXT'::text) AND (scale_max IS NULL)))) IS FALSE;

-- public.survey_question / CHECK / ck_survey_question_text
SELECT count(*) violations FROM "public"."survey_question" WHERE ((btrim((question_text)::text) <> ''::text)) IS FALSE;

-- public.survey_question / CHECK / ck_survey_question_type
SELECT count(*) violations FROM "public"."survey_question" WHERE (((question_type)::text = ANY ((ARRAY['SCALE'::character varying, 'TEXT'::character varying])::text[]))) IS FALSE;

-- public.survey_question / FK / fk_survey_question_category
SELECT count(*) violations FROM "public"."survey_question" s WHERE s."category_code" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."survey_question_category" p WHERE s."category_code"=p."category_code");

-- public.survey_question / FK / fk_survey_question_survey
SELECT count(*) violations FROM "public"."survey_question" s WHERE s."survey_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."survey" p WHERE s."survey_id"=p."survey_id");

-- public.survey_question / PK / pk_survey_question
SELECT count(*) violations FROM (SELECT "question_id" FROM "public"."survey_question" WHERE (true) AND ("question_id" IS NOT NULL) GROUP BY "question_id" HAVING count(*)>1) d;

-- public.survey_question / UNIQUE / uq_survey_question_order
SELECT count(*) violations FROM (SELECT "survey_id","display_order" FROM "public"."survey_question" WHERE (true) AND ("survey_id" IS NOT NULL AND "display_order" IS NOT NULL) GROUP BY "survey_id","display_order" HAVING count(*)>1) d;

-- public.survey_question_category / NOT NULL / category_code
SELECT count(*) violations FROM "public"."survey_question_category" WHERE "category_code" IS NULL;

-- public.survey_question_category / NOT NULL / category_name
SELECT count(*) violations FROM "public"."survey_question_category" WHERE "category_name" IS NULL;

-- public.survey_question_category / NOT NULL / is_active
SELECT count(*) violations FROM "public"."survey_question_category" WHERE "is_active" IS NULL;

-- public.survey_question_category / PK / survey_question_category_pkey
SELECT count(*) violations FROM (SELECT "category_code" FROM "public"."survey_question_category" WHERE (true) AND ("category_code" IS NOT NULL) GROUP BY "category_code" HAVING count(*)>1) d;

-- public.survey_response / NOT NULL / response_id
SELECT count(*) violations FROM "public"."survey_response" WHERE "response_id" IS NULL;

-- public.survey_response / NOT NULL / survey_id
SELECT count(*) violations FROM "public"."survey_response" WHERE "survey_id" IS NULL;

-- public.survey_response / NOT NULL / student_no
SELECT count(*) violations FROM "public"."survey_response" WHERE "student_no" IS NULL;

-- public.survey_response / NOT NULL / grade_at_response
SELECT count(*) violations FROM "public"."survey_response" WHERE "grade_at_response" IS NULL;

-- public.survey_response / NOT NULL / dept_code_at_response
SELECT count(*) violations FROM "public"."survey_response" WHERE "dept_code_at_response" IS NULL;

-- public.survey_response / NOT NULL / responded_at
SELECT count(*) violations FROM "public"."survey_response" WHERE "responded_at" IS NULL;

-- public.survey_response / NOT NULL / is_completed
SELECT count(*) violations FROM "public"."survey_response" WHERE "is_completed" IS NULL;

-- public.survey_response / CHECK / ck_survey_response_grade
SELECT count(*) violations FROM "public"."survey_response" WHERE (((grade_at_response >= 1) AND (grade_at_response <= 4))) IS FALSE;

-- public.survey_response / FK / fk_survey_response_department
SELECT count(*) violations FROM "public"."survey_response" s WHERE s."dept_code_at_response" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."department" p WHERE s."dept_code_at_response"=p."dept_code");

-- public.survey_response / FK / fk_survey_response_student
SELECT count(*) violations FROM "public"."survey_response" s WHERE s."student_no" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."student" p WHERE s."student_no"=p."student_no");

-- public.survey_response / FK / fk_survey_response_survey
SELECT count(*) violations FROM "public"."survey_response" s WHERE s."survey_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."survey" p WHERE s."survey_id"=p."survey_id");

-- public.survey_response / PK / pk_survey_response
SELECT count(*) violations FROM (SELECT "response_id" FROM "public"."survey_response" WHERE (true) AND ("response_id" IS NOT NULL) GROUP BY "response_id" HAVING count(*)>1) d;

-- public.survey_response_detail / NOT NULL / response_id
SELECT count(*) violations FROM "public"."survey_response_detail" WHERE "response_id" IS NULL;

-- public.survey_response_detail / NOT NULL / question_id
SELECT count(*) violations FROM "public"."survey_response_detail" WHERE "question_id" IS NULL;

-- public.survey_response_detail / CHECK / ck_survey_detail_answer
SELECT count(*) violations FROM "public"."survey_response_detail" WHERE ((((score IS NOT NULL) AND (text_answer IS NULL)) OR ((score IS NULL) AND (text_answer IS NOT NULL) AND (btrim((text_answer)::text) <> ''::text)))) IS FALSE;

-- public.survey_response_detail / CHECK / ck_survey_detail_score
SELECT count(*) violations FROM "public"."survey_response_detail" WHERE (((score IS NULL) OR ((score >= 1) AND (score <= 5)))) IS FALSE;

-- public.survey_response_detail / FK / fk_survey_detail_question
SELECT count(*) violations FROM "public"."survey_response_detail" s WHERE s."question_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."survey_question" p WHERE s."question_id"=p."question_id");

-- public.survey_response_detail / FK / fk_survey_detail_response
SELECT count(*) violations FROM "public"."survey_response_detail" s WHERE s."response_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."survey_response" p WHERE s."response_id"=p."response_id");

-- public.survey_response_detail / PK / pk_survey_response_detail
SELECT count(*) violations FROM (SELECT "response_id","question_id" FROM "public"."survey_response_detail" WHERE (true) AND ("response_id" IS NOT NULL AND "question_id" IS NOT NULL) GROUP BY "response_id","question_id" HAVING count(*)>1) d;

-- public.topcit_exam_round / NOT NULL / round_id
SELECT count(*) violations FROM "public"."topcit_exam_round" WHERE "round_id" IS NULL;

-- public.topcit_exam_round / NOT NULL / round_name
SELECT count(*) violations FROM "public"."topcit_exam_round" WHERE "round_name" IS NULL;

-- public.topcit_exam_round / NOT NULL / exam_date
SELECT count(*) violations FROM "public"."topcit_exam_round" WHERE "exam_date" IS NULL;

-- public.topcit_exam_round / PK / pk_topcit_exam_round
SELECT count(*) violations FROM (SELECT "round_id" FROM "public"."topcit_exam_round" WHERE (true) AND ("round_id" IS NOT NULL) GROUP BY "round_id" HAVING count(*)>1) d;

-- public.topcit_exam_round / UNIQUE / uq_topcit_exam_round_name
SELECT count(*) violations FROM (SELECT "round_name" FROM "public"."topcit_exam_round" WHERE (true) AND ("round_name" IS NOT NULL) GROUP BY "round_name" HAVING count(*)>1) d;

-- public.topcit_mileage_criteria / NOT NULL / criteria_id
SELECT count(*) violations FROM "public"."topcit_mileage_criteria" WHERE "criteria_id" IS NULL;

-- public.topcit_mileage_criteria / NOT NULL / min_score
SELECT count(*) violations FROM "public"."topcit_mileage_criteria" WHERE "min_score" IS NULL;

-- public.topcit_mileage_criteria / NOT NULL / mileage_awarded
SELECT count(*) violations FROM "public"."topcit_mileage_criteria" WHERE "mileage_awarded" IS NULL;

-- public.topcit_mileage_criteria / CHECK / ck_topcit_mileage_criteria_mileage_awarded
SELECT count(*) violations FROM "public"."topcit_mileage_criteria" WHERE ((mileage_awarded >= 0)) IS FALSE;

-- public.topcit_mileage_criteria / CHECK / ck_topcit_mileage_criteria_score_range
SELECT count(*) violations FROM "public"."topcit_mileage_criteria" WHERE ((((min_score >= 0) AND (min_score <= 1000)) AND ((max_score IS NULL) OR ((max_score <= 1000) AND (min_score < max_score))))) IS FALSE;

-- public.topcit_mileage_criteria / PK / pk_topcit_mileage_criteria
SELECT count(*) violations FROM (SELECT "criteria_id" FROM "public"."topcit_mileage_criteria" WHERE (true) AND ("criteria_id" IS NOT NULL) GROUP BY "criteria_id" HAVING count(*)>1) d;

-- public.topcit_score / NOT NULL / score_id
SELECT count(*) violations FROM "public"."topcit_score" WHERE "score_id" IS NULL;

-- public.topcit_score / NOT NULL / student_no
SELECT count(*) violations FROM "public"."topcit_score" WHERE "student_no" IS NULL;

-- public.topcit_score / NOT NULL / round_id
SELECT count(*) violations FROM "public"."topcit_score" WHERE "round_id" IS NULL;

-- public.topcit_score / NOT NULL / total_score
SELECT count(*) violations FROM "public"."topcit_score" WHERE "total_score" IS NULL;

-- public.topcit_score / NOT NULL / grade_at_exam
SELECT count(*) violations FROM "public"."topcit_score" WHERE "grade_at_exam" IS NULL;

-- public.topcit_score / NOT NULL / dept_code_at_exam
SELECT count(*) violations FROM "public"."topcit_score" WHERE "dept_code_at_exam" IS NULL;

-- public.topcit_score / NOT NULL / created_by
SELECT count(*) violations FROM "public"."topcit_score" WHERE "created_by" IS NULL;

-- public.topcit_score / NOT NULL / created_at
SELECT count(*) violations FROM "public"."topcit_score" WHERE "created_at" IS NULL;

-- public.topcit_score / CHECK / ck_topcit_score_grade_at_exam
SELECT count(*) violations FROM "public"."topcit_score" WHERE (((grade_at_exam >= 1) AND (grade_at_exam <= 4))) IS FALSE;

-- public.topcit_score / CHECK / ck_topcit_score_total_score
SELECT count(*) violations FROM "public"."topcit_score" WHERE (((total_score >= 0) AND (total_score <= 1000))) IS FALSE;

-- public.topcit_score / CHECK / ck_topcit_score_updated_pair
SELECT count(*) violations FROM "public"."topcit_score" WHERE (((updated_by IS NULL) = (updated_at IS NULL))) IS FALSE;

-- public.topcit_score / FK / fk_topcit_score_created_by_app_user
SELECT count(*) violations FROM "public"."topcit_score" s WHERE s."created_by" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."app_user" p WHERE s."created_by"=p."user_id");

-- public.topcit_score / FK / fk_topcit_score_department
SELECT count(*) violations FROM "public"."topcit_score" s WHERE s."dept_code_at_exam" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."department" p WHERE s."dept_code_at_exam"=p."dept_code");

-- public.topcit_score / FK / fk_topcit_score_student
SELECT count(*) violations FROM "public"."topcit_score" s WHERE s."student_no" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."student" p WHERE s."student_no"=p."student_no");

-- public.topcit_score / FK / fk_topcit_score_topcit_exam_round
SELECT count(*) violations FROM "public"."topcit_score" s WHERE s."round_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."topcit_exam_round" p WHERE s."round_id"=p."round_id");

-- public.topcit_score / FK / fk_topcit_score_updated_by_app_user
SELECT count(*) violations FROM "public"."topcit_score" s WHERE s."updated_by" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."app_user" p WHERE s."updated_by"=p."user_id");

-- public.topcit_score / PK / pk_topcit_score
SELECT count(*) violations FROM (SELECT "score_id" FROM "public"."topcit_score" WHERE (true) AND ("score_id" IS NOT NULL) GROUP BY "score_id" HAVING count(*)>1) d;

-- public.topcit_score / UNIQUE / uq_topcit_score_student_round
SELECT count(*) violations FROM (SELECT "student_no","round_id" FROM "public"."topcit_score" WHERE (true) AND ("student_no" IS NOT NULL AND "round_id" IS NOT NULL) GROUP BY "student_no","round_id" HAVING count(*)>1) d;

-- public.user_role / NOT NULL / user_id
SELECT count(*) violations FROM "public"."user_role" WHERE "user_id" IS NULL;

-- public.user_role / NOT NULL / role_id
SELECT count(*) violations FROM "public"."user_role" WHERE "role_id" IS NULL;

-- public.user_role / NOT NULL / granted_at
SELECT count(*) violations FROM "public"."user_role" WHERE "granted_at" IS NULL;

-- public.user_role / FK / fk_user_role_granted_by
SELECT count(*) violations FROM "public"."user_role" s WHERE s."granted_by" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."app_user" p WHERE s."granted_by"=p."user_id");

-- public.user_role / FK / fk_user_role_role
SELECT count(*) violations FROM "public"."user_role" s WHERE s."role_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."role" p WHERE s."role_id"=p."role_id");

-- public.user_role / FK / fk_user_role_user
SELECT count(*) violations FROM "public"."user_role" s WHERE s."user_id" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM "public"."app_user" p WHERE s."user_id"=p."user_id");

-- public.user_role / PK / pk_user_role
SELECT count(*) violations FROM (SELECT "user_id","role_id" FROM "public"."user_role" WHERE (true) AND ("user_id" IS NOT NULL AND "role_id" IS NOT NULL) GROUP BY "user_id","role_id" HAVING count(*)>1) d;
ROLLBACK;
