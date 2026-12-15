\encoding UTF8
\set ON_ERROR_STOP on
-- public과 독립적이며 데이터 생성 후 적용한다. 설문은 미완료 → 상세 → 완료 순서이고 TEXT는 선택이다.
BEGIN;
SET LOCAL search_path=pg_catalog,pbl3,pg_temp;

DO $$ BEGIN
    IF NOT EXISTS(SELECT FROM pg_constraint WHERE conrelid='pbl3.generation_meta'::regclass AND contype='p') THEN
        ALTER TABLE pbl3.generation_meta ADD COLUMN singleton BOOLEAN NOT NULL DEFAULT TRUE
            CONSTRAINT ck_p3_meta_singleton CHECK(singleton);
        ALTER TABLE pbl3.generation_meta ADD CONSTRAINT pk_p3_meta PRIMARY KEY(singleton);
        ALTER TABLE pbl3_truth.coef ADD COLUMN singleton BOOLEAN NOT NULL DEFAULT TRUE
            CONSTRAINT ck_p3_coef_singleton CHECK(singleton);
        ALTER TABLE pbl3_truth.coef ADD CONSTRAINT pk_p3_coef PRIMARY KEY(singleton);
    END IF;
    IF NOT EXISTS(SELECT FROM pg_constraint WHERE conrelid='pbl3.program_session'::regclass AND conname='uq_p3_session_program') THEN
        ALTER TABLE pbl3.program_session ADD CONSTRAINT uq_p3_session_program UNIQUE(session_id,program_id);
        ALTER TABLE pbl3.survey ADD CONSTRAINT fk_p3_survey_session_program FOREIGN KEY(session_id,program_id)
            REFERENCES pbl3.program_session(session_id,program_id);
        ALTER TABLE pbl3.expenditure ADD CONSTRAINT fk_p3_exp_session_program FOREIGN KEY(session_id,program_id)
            REFERENCES pbl3.program_session(session_id,program_id);
        ALTER TABLE pbl3.survey_question DROP CONSTRAINT ck_p3_question_scale;
        ALTER TABLE pbl3.survey_question ADD CONSTRAINT ck_p3_question_scale CHECK(
            (question_type='SCALE' AND scale_max IS NOT NULL AND scale_max=5)
         OR (question_type='TEXT' AND scale_max IS NULL));
        ALTER TABLE pbl3.survey_question ADD CONSTRAINT ck_p3_question_order CHECK(display_order>0);
        ALTER TABLE pbl3.mileage_criteria ADD CONSTRAINT ck_p3_mc_positive CHECK(
            (participation_mileage IS NULL OR participation_mileage>=0)
        AND (award_mileage IS NULL OR award_mileage>=0));
        ALTER TABLE pbl3.program_participant ADD CONSTRAINT ck_p3_participant_time
            CHECK(attended_at IS NULL OR attended_at>=registered_at);
        ALTER TABLE pbl3.survey_response_detail ADD CONSTRAINT ck_p3_detail_text
            CHECK(text_answer IS NULL OR text_answer ~ '[^[:space:]]');
        ALTER TABLE pbl3_truth.type_grade_affinity ADD CONSTRAINT fk_p3t_affinity_type
            FOREIGN KEY(program_type_code) REFERENCES pbl3.program_type(program_type_code);
        ALTER TABLE pbl3_truth.type_grade_affinity ADD CONSTRAINT ck_p3t_affinity_grade CHECK(grade BETWEEN 1 AND 4);
        ALTER TABLE pbl3_truth.attendee_satisfaction ADD CONSTRAINT fk_p3t_satisfaction_participant
            FOREIGN KEY(session_id,student_no) REFERENCES pbl3.program_participant(session_id,student_no);
    END IF;
END $$;

DO $$ DECLARE r RECORD;
BEGIN
    FOR r IN SELECT table_name,column_name FROM information_schema.columns
       WHERE table_schema='pbl3' AND is_nullable='NO' AND data_type IN ('character varying','text')
         AND table_name IN (SELECT tablename FROM pg_tables WHERE schemaname='pbl3')
    LOOP
        IF NOT EXISTS(SELECT FROM pg_constraint WHERE conrelid=format('pbl3.%I',r.table_name)::regclass
                       AND conname='ck_nonblank_'||r.column_name) THEN
            EXECUTE format('ALTER TABLE pbl3.%I ADD CONSTRAINT %I CHECK(%I ~ %L)',
                r.table_name,'ck_nonblank_'||r.column_name,r.column_name,'[^[:space:]]');
        END IF;
    END LOOP;
END $$;
CREATE INDEX IF NOT EXISTS ix_p3_exp_item ON pbl3.expenditure(budget_item_code);
CREATE INDEX IF NOT EXISTS ix_p3_session_campus ON pbl3.program_session(campus_code);
CREATE INDEX IF NOT EXISTS ix_p3_response_dept ON pbl3.survey_response(dept_code_at_response);
CREATE INDEX IF NOT EXISTS ix_p2_factor_session ON pbl3.p2_session_factor(session_id);
CREATE INDEX IF NOT EXISTS ix_p2_forecast_session ON pbl3.p2_slot_forecast(session_id);
CREATE INDEX IF NOT EXISTS ix_p3_exp_session_program ON pbl3.expenditure(session_id,program_id);
DROP INDEX IF EXISTS pbl3.ix_p3_exp_session;

CREATE OR REPLACE FUNCTION pbl3.fn_survey_guard() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,pbl3,pg_temp AS $$
BEGIN
    IF TG_OP='UPDATE' AND (NEW.session_id,NEW.program_id) IS DISTINCT FROM (OLD.session_id,OLD.program_id)
       AND EXISTS(SELECT FROM pbl3.survey_response WHERE survey_id=OLD.survey_id) THEN
        RAISE EXCEPTION '응답이 있는 조사의 프로그램·회차는 변경할 수 없습니다' USING ERRCODE='23514';
    END IF;
    RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_p3_survey_guard ON pbl3.survey;
CREATE TRIGGER trg_p3_survey_guard BEFORE UPDATE ON pbl3.survey
    FOR EACH ROW EXECUTE FUNCTION pbl3.fn_survey_guard();

CREATE OR REPLACE FUNCTION pbl3.fn_participant_guard() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,pbl3,pg_temp AS $$
DECLARE se pbl3.program_session; st pbl3.student; cap INT;
BEGIN
    IF TG_OP<>'INSERT' THEN
        IF TG_OP='DELETE' OR NEW.attendance_status<>'ATTENDED' THEN
            IF EXISTS(SELECT FROM pbl3.survey_response r JOIN pbl3.survey s USING(survey_id)
                       WHERE s.session_id=OLD.session_id AND r.student_no=OLD.student_no) THEN
                RAISE EXCEPTION '응답자의 출석 기록은 삭제·변경할 수 없습니다' USING ERRCODE='23514';
            END IF;
        END IF;
        IF TG_OP='DELETE' THEN RETURN OLD; END IF;
        IF (NEW.session_id,NEW.student_no) IS DISTINCT FROM (OLD.session_id,OLD.student_no) THEN
            RAISE EXCEPTION '참여 기록의 회차·학생은 변경할 수 없습니다' USING ERRCODE='23514';
        END IF;
    END IF;
    -- 회차별 정원 경쟁을 직렬화하고 행 버전 갱신으로 오래된 스냅샷에 40001을 반환한다.
    SELECT p.capacity INTO cap FROM pbl3.program p
      JOIN pbl3.program_session s USING(program_id) WHERE s.session_id=NEW.session_id FOR SHARE OF p;
    UPDATE pbl3.program_session SET session_no=session_no WHERE session_id=NEW.session_id RETURNING * INTO se;
    IF NOT FOUND THEN RETURN NEW; END IF; -- 없는 회차는 FK가 거부한다.
    SELECT * INTO st FROM pbl3.student WHERE student_no=NEW.student_no FOR SHARE;
    IF NOT FOUND THEN RETURN NEW; END IF;
    IF se.session_status<>'COMPLETED' THEN
        RAISE EXCEPTION '예정 회차에는 참여 기록을 저장할 수 없습니다' USING ERRCODE='23514';
    END IF;
    IF pbl3.fn_grade_at(st.admission_date,st.admission_type,se.session_date) IS NULL
       OR (st.enrollment_status IN ('WITHDRAWN','ON_LEAVE') AND st.status_change_date<=se.session_date) THEN
        RAISE EXCEPTION '회차 일자가 학생 재학 기간 밖입니다' USING ERRCODE='23514';
    END IF;
    IF NEW.registered_at >= (se.session_date+se.start_time) AT TIME ZONE 'Asia/Seoul'
       OR (NEW.attended_at IS NOT NULL AND (NEW.attended_at AT TIME ZONE 'Asia/Seoul')::date<>se.session_date) THEN
        RAISE EXCEPTION '신청·출석 시각이 회차와 일치하지 않습니다' USING ERRCODE='23514';
    END IF;
    -- 생성기·검증기 기준에 따라 취소를 포함한 모든 신청 행을 정원에 반영한다.
    IF TG_OP='INSERT' AND cap IS NOT NULL
       AND (SELECT count(*) FROM pbl3.program_participant WHERE session_id=NEW.session_id)>=cap THEN
        RAISE EXCEPTION '회차 정원을 초과할 수 없습니다' USING ERRCODE='23514';
    END IF;
    RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_p3_participant_guard ON pbl3.program_participant;
CREATE TRIGGER trg_p3_participant_guard BEFORE INSERT OR UPDATE OR DELETE ON pbl3.program_participant
    FOR EACH ROW EXECUTE FUNCTION pbl3.fn_participant_guard();

CREATE OR REPLACE FUNCTION pbl3.fn_session_guard() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,pbl3,pg_temp AS $$
BEGIN
    IF NEW.program_id IS DISTINCT FROM OLD.program_id THEN
        RAISE EXCEPTION '회차의 프로그램은 변경할 수 없습니다' USING ERRCODE='23514';
    END IF;
    IF (NEW.session_date,NEW.start_time,NEW.end_time,NEW.session_status)
        IS DISTINCT FROM (OLD.session_date,OLD.start_time,OLD.end_time,OLD.session_status)
       AND (EXISTS(SELECT FROM pbl3.program_participant WHERE session_id=OLD.session_id)
         OR EXISTS(SELECT FROM pbl3.survey WHERE session_id=OLD.session_id)) THEN
        RAISE EXCEPTION '참여·조사 이력이 있는 회차의 일정·상태는 변경할 수 없습니다' USING ERRCODE='23514';
    END IF;
    RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_p3_session_guard ON pbl3.program_session;
CREATE TRIGGER trg_p3_session_guard BEFORE UPDATE ON pbl3.program_session
    FOR EACH ROW EXECUTE FUNCTION pbl3.fn_session_guard();

CREATE OR REPLACE FUNCTION pbl3.fn_capacity_guard() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,pbl3,pg_temp AS $$
BEGIN
    IF NEW.capacity IS NOT NULL AND NEW.capacity IS DISTINCT FROM OLD.capacity AND EXISTS(
        SELECT FROM pbl3.program_session s JOIN pbl3.program_participant p USING(session_id)
         WHERE s.program_id=OLD.program_id GROUP BY s.session_id HAVING count(*)>NEW.capacity) THEN
        RAISE EXCEPTION '현재 신청 인원보다 정원을 줄일 수 없습니다' USING ERRCODE='23514';
    END IF;
    RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_p3_capacity_guard ON pbl3.program;
CREATE TRIGGER trg_p3_capacity_guard BEFORE UPDATE OF capacity ON pbl3.program
    FOR EACH ROW EXECUTE FUNCTION pbl3.fn_capacity_guard();

CREATE OR REPLACE FUNCTION pbl3.fn_response_guard() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,pbl3,pg_temp AS $$
DECLARE sid INT; at_time TIMESTAMPTZ;
BEGIN
    IF TG_OP<>'INSERT' THEN
        IF OLD.is_completed AND (TG_OP='DELETE' OR NEW IS DISTINCT FROM OLD) THEN
            RAISE EXCEPTION '완료된 응답은 변경·삭제할 수 없습니다' USING ERRCODE='23514';
        END IF;
        IF TG_OP='DELETE' THEN RETURN OLD; END IF;
        IF (NEW.survey_id,NEW.student_no) IS DISTINCT FROM (OLD.survey_id,OLD.student_no) THEN
            RAISE EXCEPTION '응답의 조사·학생은 변경할 수 없습니다' USING ERRCODE='23514';
        END IF;
    END IF;
    -- 문항 보호와 같은 조사 행을 잠가 문항 집합을 고정한다.
    UPDATE pbl3.survey SET survey_name=survey_name WHERE survey_id=NEW.survey_id RETURNING session_id INTO sid;
    SELECT attended_at INTO at_time FROM pbl3.program_participant
     WHERE session_id=sid AND student_no=NEW.student_no AND attendance_status='ATTENDED' FOR SHARE;
    IF NOT FOUND OR NEW.responded_at<at_time THEN
        RAISE EXCEPTION '해당 회차 출석자만 출석 후 응답할 수 있습니다' USING ERRCODE='23514';
    END IF;
    RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_p3_response_guard ON pbl3.survey_response;
CREATE TRIGGER trg_p3_response_guard BEFORE INSERT OR UPDATE OR DELETE ON pbl3.survey_response
    FOR EACH ROW EXECUTE FUNCTION pbl3.fn_response_guard();

CREATE OR REPLACE FUNCTION pbl3.fn_detail_guard() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,pbl3,pg_temp AS $$
DECLARE r pbl3.survey_response; q pbl3.survey_question;
BEGIN
    IF TG_OP='UPDATE' AND NEW.response_id IS DISTINCT FROM OLD.response_id THEN
        RAISE EXCEPTION '상세의 응답 소속은 변경할 수 없습니다' USING ERRCODE='23514';
    END IF;
    SELECT * INTO r FROM pbl3.survey_response
     WHERE response_id=CASE WHEN TG_OP='DELETE' THEN OLD.response_id ELSE NEW.response_id END FOR UPDATE;
    IF r.is_completed THEN
        RAISE EXCEPTION '완료된 응답 상세는 변경할 수 없습니다' USING ERRCODE='23514';
    END IF;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    SELECT * INTO q FROM pbl3.survey_question WHERE question_id=NEW.question_id;
    IF r.survey_id<>q.survey_id OR (q.question_type='SCALE' AND (NEW.score IS NULL OR NEW.text_answer IS NOT NULL))
       OR (q.question_type='TEXT' AND (NEW.score IS NOT NULL OR NEW.text_answer IS NULL)) THEN
        RAISE EXCEPTION '응답·문항 조사 또는 답변 유형이 일치하지 않습니다' USING ERRCODE='23514';
    END IF;
    RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_p3_detail_guard ON pbl3.survey_response_detail;
CREATE TRIGGER trg_p3_detail_guard BEFORE INSERT OR UPDATE OR DELETE ON pbl3.survey_response_detail
    FOR EACH ROW EXECUTE FUNCTION pbl3.fn_detail_guard();

CREATE OR REPLACE FUNCTION pbl3.fn_check_complete() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,pbl3,pg_temp AS $$
DECLARE r pbl3.survey_response; expected INT; answered INT;
BEGIN
    SELECT * INTO r FROM pbl3.survey_response WHERE response_id=NEW.response_id;
    IF r.is_completed THEN
        SELECT count(*) INTO expected FROM pbl3.survey_question WHERE survey_id=r.survey_id AND question_type='SCALE';
        SELECT count(*) INTO answered FROM pbl3.survey_response_detail d JOIN pbl3.survey_question q USING(question_id)
         WHERE d.response_id=r.response_id AND q.survey_id=r.survey_id AND q.question_type='SCALE' AND d.score IS NOT NULL;
        IF expected=0 OR answered<>expected THEN
            RAISE EXCEPTION '척도 문항을 모두 답한 후 완료할 수 있습니다' USING ERRCODE='23514';
        END IF;
    END IF;
    RETURN NULL;
END $$;
DROP TRIGGER IF EXISTS trg_p3_check_complete ON pbl3.survey_response;
CREATE CONSTRAINT TRIGGER trg_p3_check_complete AFTER INSERT OR UPDATE ON pbl3.survey_response
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION pbl3.fn_check_complete();

CREATE OR REPLACE FUNCTION pbl3.fn_question_guard() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,pbl3,pg_temp AS $$
DECLARE sid INT;
BEGIN
    sid:=CASE WHEN TG_OP='DELETE' THEN OLD.survey_id ELSE NEW.survey_id END;
    UPDATE pbl3.survey SET survey_name=survey_name WHERE survey_id=sid;
    IF TG_OP<>'INSERT' AND EXISTS(SELECT FROM pbl3.survey_response WHERE survey_id=OLD.survey_id)
       OR EXISTS(SELECT FROM pbl3.survey_response WHERE survey_id=sid) THEN
        RAISE EXCEPTION '응답이 있는 조사의 문항은 변경할 수 없습니다' USING ERRCODE='23514';
    END IF;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_p3_question_guard ON pbl3.survey_question;
CREATE TRIGGER trg_p3_question_guard BEFORE INSERT OR UPDATE OR DELETE ON pbl3.survey_question
    FOR EACH ROW EXECUTE FUNCTION pbl3.fn_question_guard();

-- 분석 계정의 합성 데이터 조회는 유지하고 쓰기 권한은 회수한다.
REVOKE ALL ON SCHEMA pbl3_truth FROM PUBLIC,analytics_reader;
REVOKE ALL ON ALL TABLES IN SCHEMA pbl3_truth FROM PUBLIC,analytics_reader;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA pbl3_truth FROM PUBLIC,analytics_reader;
REVOKE INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER ON ALL TABLES IN SCHEMA pbl3 FROM analytics_reader;
COMMIT;
