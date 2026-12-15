\encoding UTF8
\set ON_ERROR_STOP on
SET search_path=public,pg_temp;
-- 신규 설치와 기존 DB 마이그레이션에서 공통 사용한다.
CREATE OR REPLACE FUNCTION fn_survey_response_fill_snapshot()
RETURNS trigger AS $$
BEGIN
    -- 문항 보호와 같은 조사 행을 갱신해 REPEATABLE READ에서도 충돌을 감지한다.
    UPDATE public.survey SET survey_name=survey_name WHERE survey_id=NEW.survey_id;
    IF NEW.grade_at_response IS NULL OR NEW.dept_code_at_response IS NULL THEN
        SELECT COALESCE(NEW.grade_at_response, s.grade),
               COALESCE(NEW.dept_code_at_response, s.dept_code)
          INTO NEW.grade_at_response, NEW.dept_code_at_response
          FROM student s WHERE s.student_no = NEW.student_no;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_survey_response_fill_snapshot ON public.survey_response;
CREATE TRIGGER trg_survey_response_fill_snapshot
    BEFORE INSERT ON survey_response
    FOR EACH ROW EXECUTE FUNCTION fn_survey_response_fill_snapshot();

-- 응답의 조사·문항 유형 일치를 검사한다.
CREATE OR REPLACE FUNCTION fn_survey_detail_validate()
RETURNS trigger AS $$
DECLARE
    v_response_survey INT;
    v_question_survey INT;
    v_type VARCHAR(15);
    v_max SMALLINT;
    v_completed BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        SELECT is_completed INTO v_completed FROM survey_response WHERE response_id = OLD.response_id FOR UPDATE;
        IF v_completed THEN
            RAISE EXCEPTION '완료된 만족도 응답의 상세는 삭제할 수 없습니다';
        END IF;
        RETURN OLD;
    END IF;

    -- 완료 처리와 상세 변경을 헤더 잠금으로 직렬화한다. 응답 이동 시 원래 헤더도 검사한다.
    IF TG_OP='UPDATE' AND NEW.response_id IS DISTINCT FROM OLD.response_id THEN
        RAISE EXCEPTION '응답 상세의 소속 응답은 변경할 수 없습니다' USING ERRCODE='23514';
    END IF;
    SELECT survey_id, is_completed INTO v_response_survey, v_completed
      FROM survey_response WHERE response_id = NEW.response_id FOR UPDATE;
    SELECT survey_id, question_type, scale_max INTO v_question_survey, v_type, v_max
      FROM survey_question WHERE question_id = NEW.question_id;
    IF v_completed THEN
        RAISE EXCEPTION '완료된 만족도 응답의 상세는 수정할 수 없습니다';
    END IF;
    IF v_response_survey IS NOT NULL AND v_question_survey IS NOT NULL THEN
        IF v_response_survey <> v_question_survey THEN
            RAISE EXCEPTION '응답과 문항은 동일한 조사에 속해야 합니다' USING ERRCODE = '23514';
        END IF;
        IF (v_type = 'SCALE' AND (NEW.score IS NULL OR NEW.text_answer IS NOT NULL OR NEW.score > v_max))
           OR (v_type = 'TEXT' AND (NEW.score IS NOT NULL OR NEW.text_answer IS NULL)) THEN
            RAISE EXCEPTION '문항 유형과 답변 유형이 일치하지 않습니다' USING ERRCODE = '23514';
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_survey_detail_validate ON public.survey_response_detail;
CREATE TRIGGER trg_survey_detail_validate
    BEFORE INSERT OR UPDATE OR DELETE ON survey_response_detail
    FOR EACH ROW EXECUTE FUNCTION fn_survey_detail_validate();

-- 미완료 헤더 → 상세 입력 → 전체 문항 응답 확인 후 완료 처리한다.
CREATE OR REPLACE FUNCTION fn_survey_response_check_complete()
RETURNS trigger AS $$
DECLARE
    v_expected INT;
    v_answered INT;
BEGIN
    IF TG_OP='UPDATE' AND (OLD.is_completed OR NEW.survey_id IS DISTINCT FROM OLD.survey_id
                            OR NEW.student_no IS DISTINCT FROM OLD.student_no) THEN
        IF NEW IS DISTINCT FROM OLD THEN
            RAISE EXCEPTION '완료된 응답 또는 응답의 조사·학생은 변경할 수 없습니다' USING ERRCODE='23514';
        END IF;
    END IF;
    IF NEW.is_completed THEN
        IF TG_OP = 'INSERT' THEN
            RAISE EXCEPTION '응답 상세를 입력한 뒤 완료 처리해야 합니다' USING ERRCODE = '23514';
        END IF;
        SELECT count(*) INTO v_expected FROM survey_question WHERE survey_id = NEW.survey_id;
        SELECT count(*) INTO v_answered FROM survey_response_detail WHERE response_id = NEW.response_id;
        IF v_expected = 0 OR v_answered <> v_expected THEN
            RAISE EXCEPTION '모든 문항에 답한 후 완료할 수 있습니다: % / %', v_answered, v_expected
                USING ERRCODE = '23514';
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_survey_response_check_complete ON public.survey_response;
CREATE TRIGGER trg_survey_response_check_complete
    BEFORE INSERT OR UPDATE ON survey_response
    FOR EACH ROW EXECUTE FUNCTION fn_survey_response_check_complete();

-- 응답이 생기면 문항 집합을 고정해 조사·유형 변경과 필수 문항 추가를 막는다.
CREATE OR REPLACE FUNCTION fn_survey_question_guard()
RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_survey_id INT;
BEGIN
    v_survey_id := CASE WHEN TG_OP='DELETE' THEN OLD.survey_id ELSE NEW.survey_id END;
    UPDATE public.survey SET survey_name=survey_name WHERE survey_id=v_survey_id;
    IF TG_OP<>'INSERT' AND EXISTS(SELECT FROM public.survey_response WHERE survey_id=OLD.survey_id)
       OR EXISTS(SELECT FROM public.survey_response WHERE survey_id=v_survey_id) THEN
        RAISE EXCEPTION '응답이 있는 조사의 문항은 변경할 수 없습니다' USING ERRCODE='23514';
    END IF;
    IF TG_OP='DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_survey_question_guard ON public.survey_question;
CREATE TRIGGER trg_survey_question_guard BEFORE INSERT OR UPDATE OR DELETE ON survey_question
    FOR EACH ROW EXECUTE FUNCTION fn_survey_question_guard();

COMMENT ON TABLE survey IS '프로그램별 만족도 조사. 학기는 program.program_date로 판정';
COMMENT ON TABLE survey_response IS '중복 응답 허용. 통계에서는 학생·조사별 최신 완료 응답을 사용';
COMMENT ON COLUMN survey_response.grade_at_response IS '응답 당시 학년 스냅샷';
COMMENT ON COLUMN survey_response.dept_code_at_response IS '응답 당시 학과 스냅샷';
