\encoding UTF8
\set ON_ERROR_STOP on
-- TEST DATABASE ONLY. Creates fixtures in a transaction and always rolls back.
-- Sequence increments are not rolled back; never run against an existing database.
-- Example: psql -X -h 127.0.0.1 -p 55461 -U audit_owner -d swknu_audit_business -f tests/db_integrity/90_sandbox_regressions.sql
BEGIN;
SET LOCAL statement_timeout = '30s';
DO $$
BEGIN
  IF current_database() <> 'swknu_audit_business' THEN
    RAISE EXCEPTION 'Sandbox guard: expected swknu_audit_business, got %', current_database();
  END IF;
END $$;

-- B01: Moving a detail validates NEW.response_id but not the completed OLD header.
DO $$
DECLARE
  v_program integer; v_student text; v_category text;
  v_survey integer; v_question integer; v_done bigint; v_draft bigint; v_bad bigint;
BEGIN
  SELECT min(program_id) INTO STRICT v_program FROM public.program;
  SELECT min(student_no) INTO STRICT v_student FROM public.student;
  SELECT min(category_code) INTO STRICT v_category FROM public.survey_question_category;
  IF v_program IS NULL OR v_student IS NULL OR v_category IS NULL THEN RAISE EXCEPTION 'Seed prerequisites missing'; END IF;
  INSERT INTO public.survey(program_id,survey_name,start_date,end_date,status)
    VALUES(v_program,'AUDIT_B01_' || txid_current(),CURRENT_DATE,CURRENT_DATE,'OPEN') RETURNING survey_id INTO v_survey;
  INSERT INTO public.survey_question(survey_id,category_code,display_order,question_text,question_type,scale_max)
    VALUES(v_survey,v_category,1,'Audit one scale question','SCALE',5) RETURNING question_id INTO v_question;
  INSERT INTO public.survey_response(survey_id,student_no) VALUES(v_survey,v_student) RETURNING response_id INTO v_done;
  INSERT INTO public.survey_response_detail(response_id,question_id,score) VALUES(v_done,v_question,5);
  UPDATE public.survey_response SET is_completed=true WHERE response_id=v_done;
  INSERT INTO public.survey_response(survey_id,student_no) VALUES(v_survey,v_student) RETURNING response_id INTO v_draft;
  UPDATE public.survey_response_detail SET response_id=v_draft WHERE response_id=v_done AND question_id=v_question;
  SELECT count(*) INTO v_bad FROM public.survey_response r WHERE r.response_id=v_done AND r.is_completed
    AND NOT EXISTS(SELECT 1 FROM public.survey_response_detail d WHERE d.response_id=r.response_id);
  RAISE NOTICE 'B01 completed header without answers: expected=0 actual=%',v_bad;
  IF v_bad <> 1 THEN RAISE EXCEPTION 'B01 expected reproduction changed'; END IF;
END $$;

-- B02: A completed header can be reassigned to a different survey of equal size.
DO $$
DECLARE
  v_program integer; v_student text; v_category text;
  v_survey integer; v_other integer; v_question integer; v_response bigint; v_bad bigint;
BEGIN
  SELECT min(program_id) INTO v_program FROM public.program;
  SELECT min(student_no) INTO v_student FROM public.student;
  SELECT min(category_code) INTO v_category FROM public.survey_question_category;
  INSERT INTO public.survey(program_id,survey_name,start_date,end_date,status)
    VALUES(v_program,'AUDIT_B02_A_' || txid_current(),CURRENT_DATE,CURRENT_DATE,'OPEN') RETURNING survey_id INTO v_survey;
  INSERT INTO public.survey(program_id,survey_name,start_date,end_date,status)
    VALUES(v_program,'AUDIT_B02_B_' || txid_current(),CURRENT_DATE,CURRENT_DATE,'OPEN') RETURNING survey_id INTO v_other;
  INSERT INTO public.survey_question(survey_id,category_code,display_order,question_text,question_type,scale_max)
    VALUES(v_survey,v_category,1,'Audit original question','SCALE',5) RETURNING question_id INTO v_question;
  INSERT INTO public.survey_question(survey_id,category_code,display_order,question_text,question_type,scale_max)
    VALUES(v_other,v_category,1,'Audit other survey question','SCALE',5);
  INSERT INTO public.survey_response(survey_id,student_no) VALUES(v_survey,v_student) RETURNING response_id INTO v_response;
  INSERT INTO public.survey_response_detail(response_id,question_id,score) VALUES(v_response,v_question,5);
  UPDATE public.survey_response SET is_completed=true WHERE response_id=v_response;
  UPDATE public.survey_response SET survey_id=v_other WHERE response_id=v_response;
  SELECT count(*) INTO v_bad FROM public.survey_response_detail d JOIN public.survey_response r USING(response_id)
    JOIN public.survey_question q USING(question_id) WHERE d.response_id=v_response AND r.survey_id<>q.survey_id;
  RAISE NOTICE 'B02 completed detail belongs to another survey: expected=0 actual=%',v_bad;
  IF v_bad <> 1 THEN RAISE EXCEPTION 'B02 expected reproduction changed'; END IF;
END $$;

-- B03: Changing a question type does not revalidate existing completed answers.
DO $$
DECLARE
  v_program integer; v_student text; v_category text;
  v_survey integer; v_question integer; v_response bigint; v_bad bigint;
BEGIN
  SELECT min(program_id) INTO v_program FROM public.program;
  SELECT min(student_no) INTO v_student FROM public.student;
  SELECT min(category_code) INTO v_category FROM public.survey_question_category;
  INSERT INTO public.survey(program_id,survey_name,start_date,end_date,status)
    VALUES(v_program,'AUDIT_B03_' || txid_current(),CURRENT_DATE,CURRENT_DATE,'OPEN') RETURNING survey_id INTO v_survey;
  INSERT INTO public.survey_question(survey_id,category_code,display_order,question_text,question_type,scale_max)
    VALUES(v_survey,v_category,1,'Audit mutable question','SCALE',5) RETURNING question_id INTO v_question;
  INSERT INTO public.survey_response(survey_id,student_no) VALUES(v_survey,v_student) RETURNING response_id INTO v_response;
  INSERT INTO public.survey_response_detail(response_id,question_id,score) VALUES(v_response,v_question,5);
  UPDATE public.survey_response SET is_completed=true WHERE response_id=v_response;
  UPDATE public.survey_question SET question_type='TEXT',scale_max=NULL WHERE question_id=v_question;
  SELECT count(*) INTO v_bad FROM public.survey_response_detail d JOIN public.survey_question q USING(question_id)
    WHERE d.response_id=v_response AND q.question_type='TEXT' AND d.score IS NOT NULL;
  RAISE NOTICE 'B03 TEXT question retaining numeric completed answer: expected=0 actual=%',v_bad;
  IF v_bad <> 1 THEN RAISE EXCEPTION 'B03 expected reproduction changed'; END IF;
END $$;

-- These fixtures are NEVER committed. Notices are evidence about the reconstructed schema only.
ROLLBACK;

-- B04: The session search_path left by the PBL3 setup resolves Mission 2
-- unqualified names to the synthetic tables. This part is read-only.
BEGIN READ ONLY;
SET LOCAL statement_timeout = '30s';
SET LOCAL search_path = pbl3, public;
DO $$
DECLARE v_shadow boolean; v_failed boolean := false;
BEGIN
  IF current_database() <> 'swknu_audit_business' THEN RAISE EXCEPTION 'Sandbox guard failed'; END IF;
  v_shadow := to_regclass('student') = to_regclass('pbl3.student');
  BEGIN
    EXECUTE 'SELECT s.phone_number FROM student s LIMIT 0';
  EXCEPTION WHEN undefined_column THEN
    v_failed := true;
  END;
  RAISE NOTICE 'B04 unqualified Mission 2 student resolves PBL3=%, missing phone column=%',v_shadow,v_failed;
  IF NOT v_shadow OR NOT v_failed THEN RAISE EXCEPTION 'B04 expected reproduction changed'; END IF;
END $$;
ROLLBACK;

-- B09-B10: docs/설계보완.md section 8 explicitly forbids reverting a
-- completed response and changing its survey/student identity.
BEGIN;
SET LOCAL statement_timeout = '30s';
DO $$
DECLARE v_response bigint; v_old_student text; v_other_student text; v_bad bigint;
BEGIN
  IF current_database() <> 'swknu_audit_business' THEN RAISE EXCEPTION 'Sandbox guard failed'; END IF;
  SELECT response_id INTO STRICT v_response FROM public.survey_response
    WHERE is_completed ORDER BY response_id LIMIT 1;
  IF v_response IS NULL THEN RAISE EXCEPTION 'Completed response required'; END IF;
  UPDATE public.survey_response SET is_completed=false WHERE response_id=v_response;
  SELECT count(*) INTO v_bad FROM public.survey_response WHERE response_id=v_response AND NOT is_completed;
  RAISE NOTICE 'B09 completed response reverted to draft: expected=0 actual=%',v_bad;
  IF v_bad<>1 THEN RAISE EXCEPTION 'B09 expected reproduction changed'; END IF;

  SELECT response_id,student_no INTO STRICT v_response,v_old_student FROM public.survey_response
    WHERE is_completed ORDER BY response_id LIMIT 1;
  SELECT min(student_no) INTO v_other_student FROM public.student WHERE student_no<>v_old_student;
  IF v_other_student IS NULL THEN RAISE EXCEPTION 'Another student required'; END IF;
  UPDATE public.survey_response SET student_no=v_other_student WHERE response_id=v_response;
  SELECT count(*) INTO v_bad FROM public.survey_response WHERE response_id=v_response AND student_no<>v_old_student;
  RAISE NOTICE 'B10 completed response reassigned to another student: expected=0 actual=%',v_bad;
  IF v_bad<>1 THEN RAISE EXCEPTION 'B10 expected reproduction changed'; END IF;
END $$;
ROLLBACK;

-- B05-B08: Mission 3 has individual FKs but weaker business constraints.
-- Existing rows in this disposable clone are changed only within ROLLBACK.
BEGIN;
SET LOCAL statement_timeout = '30s';
DO $$
DECLARE
  v_survey integer; v_session integer; v_program integer; v_other integer;
  v_exp bigint; v_response bigint; v_question integer; v_new_question integer;
  v_bad bigint;
BEGIN
  IF current_database() <> 'swknu_audit_business' THEN RAISE EXCEPTION 'Sandbox guard failed'; END IF;

  SELECT s.survey_id,s.session_id,se.program_id INTO STRICT v_survey,v_session,v_program
    FROM pbl3.survey s JOIN pbl3.program_session se USING(session_id) ORDER BY s.survey_id LIMIT 1;
  SELECT min(program_id) INTO v_other FROM pbl3.program WHERE program_id<>v_program;
  IF v_other IS NULL THEN RAISE EXCEPTION 'At least two programs required'; END IF;
  UPDATE pbl3.survey SET program_id=v_other WHERE survey_id=v_survey;
  SELECT count(*) INTO v_bad FROM pbl3.survey s JOIN pbl3.program_session se USING(session_id)
    WHERE s.survey_id=v_survey AND s.program_id<>se.program_id;
  RAISE NOTICE 'B05 PBL3 survey/session program mismatch: expected=0 actual=%',v_bad;
  IF v_bad<>1 THEN RAISE EXCEPTION 'B05 expected reproduction changed'; END IF;

  SELECT e.expenditure_id,se.program_id INTO STRICT v_exp,v_program
    FROM pbl3.expenditure e JOIN pbl3.program_session se USING(session_id) ORDER BY e.expenditure_id LIMIT 1;
  SELECT min(program_id) INTO v_other FROM pbl3.program WHERE program_id<>v_program;
  UPDATE pbl3.expenditure SET program_id=v_other WHERE expenditure_id=v_exp;
  SELECT count(*) INTO v_bad FROM pbl3.expenditure e JOIN pbl3.program_session se USING(session_id)
    WHERE e.expenditure_id=v_exp AND e.program_id<>se.program_id;
  RAISE NOTICE 'B06 PBL3 expenditure/session program mismatch: expected=0 actual=%',v_bad;
  IF v_bad<>1 THEN RAISE EXCEPTION 'B06 expected reproduction changed'; END IF;

  SELECT d.response_id,d.question_id,r.survey_id INTO STRICT v_response,v_question,v_survey
    FROM pbl3.survey_response_detail d JOIN pbl3.survey_response r USING(response_id)
    WHERE d.score IS NOT NULL ORDER BY d.response_id,d.question_id LIMIT 1;
  SELECT min(q.question_id) INTO v_new_question FROM pbl3.survey_question q
    WHERE q.survey_id<>v_survey AND q.question_type='SCALE'
      AND NOT EXISTS(SELECT 1 FROM pbl3.survey_response_detail d WHERE d.response_id=v_response AND d.question_id=q.question_id);
  IF v_new_question IS NULL THEN RAISE EXCEPTION 'Another survey SCALE question required'; END IF;
  UPDATE pbl3.survey_response_detail SET question_id=v_new_question WHERE response_id=v_response AND question_id=v_question;
  SELECT count(*) INTO v_bad FROM pbl3.survey_response_detail d JOIN pbl3.survey_response r USING(response_id)
    JOIN pbl3.survey_question q USING(question_id)
    WHERE d.response_id=v_response AND d.question_id=v_new_question AND r.survey_id<>q.survey_id;
  RAISE NOTICE 'B07 PBL3 response/detail survey mismatch: expected=0 actual=%',v_bad;
  IF v_bad<>1 THEN RAISE EXCEPTION 'B07 expected reproduction changed'; END IF;

  SELECT min(program_id) INTO v_program FROM pbl3.mileage_criteria;
  IF v_program IS NULL THEN RAISE EXCEPTION 'Mileage criteria prerequisite missing'; END IF;
  UPDATE pbl3.mileage_criteria SET participation_mileage=-1 WHERE program_id=v_program;
  SELECT count(*) INTO v_bad FROM pbl3.mileage_criteria WHERE program_id=v_program AND participation_mileage<0;
  RAISE NOTICE 'B08 PBL3 negative participation mileage: expected=0 actual=%',v_bad;
  IF v_bad<>1 THEN RAISE EXCEPTION 'B08 expected reproduction changed'; END IF;
END $$;
ROLLBACK;
