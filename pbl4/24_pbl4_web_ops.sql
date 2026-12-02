\encoding UTF8
\set ON_ERROR_STOP on
-- 24_pbl4_web_ops.sql : 회원정보 수정(변경요청·승인)과 만족도 설문(온사이트) 기능
--   기존 pbl3 테이블을 그대로 쓴다: student_info_change_request, survey/survey_response/_detail/_question.
--   웹이 넣은 pbl3 행은 pbl4.web_pbl3_row 에 기록해 reset_pbl4 가 되돌린다.

-- ===========================================================================
-- 학생: 회원정보 수정 (이메일 수정 · 비밀번호 변경). 실제 사이트처럼 바로 반영된다.
--   이메일 변경은 기록용으로 pbl3.student_info_change_request 에도 남긴다(관리자 '변경 내역'에서 확인).
-- ===========================================================================
CREATE FUNCTION pbl4._field_label(p_field TEXT) RETURNS TEXT
LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE p_field WHEN 'email' THEN '이메일' WHEN 'phone_number' THEN '휴대전화'
                        WHEN 'sms_opt_in' THEN 'SMS 수신 동의' ELSE p_field END
$$;
CREATE FUNCTION pbl4._field_disp(p_field TEXT, p_val TEXT) RETURNS TEXT
LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE WHEN p_field = 'sms_opt_in' THEN CASE WHEN p_val = 'true' THEN '수신 동의' ELSE '수신 거부' END
                ELSE coalesce(p_val, '') END
$$;

CREATE FUNCTION pbl4.fn_student_profile(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    a := pbl4._auth(p_token, 'STUDENT');
    RETURN json_build_object(
      'info', (SELECT json_build_object(
                  'login', a.login_id, 'no', substr(s.student_no, 3), 'dept', d.dept_name,
                  'grade', s.grade || '학년',
                  'status', CASE s.enrollment_status WHEN 'ENROLLED' THEN '재학생' WHEN 'ON_LEAVE' THEN '휴학생'
                                                     WHEN 'GRADUATED' THEN '졸업' ELSE '제적·자퇴' END,
                  'adm', CASE s.admission_type WHEN 'TRANSFER' THEN '편입학' ELSE '신입학' END,
                  'email', c.email)
                FROM pbl3.student s JOIN pbl3.department d USING (dept_code)
                LEFT JOIN pbl4.student_contact c ON c.student_no = s.student_no
               WHERE s.student_no = a.student_no),
      'history', (SELECT coalesce(json_agg(json_build_object(
                       'field', pbl4._field_label(c.field_name), 'old', c.old_value, 'new', c.new_value,
                       'at', to_char(coalesce(c.processed_at, c.requested_at), 'YYYY.MM.DD HH24:MI'))
                       ORDER BY c.request_id DESC), '[]')
                     FROM pbl3.student_info_change_request c
                    WHERE c.student_no = a.student_no AND c.field_name = 'email' AND c.status = 'APPROVED')
    );
END $$;

-- 이메일 수정 (바로 반영)
CREATE FUNCTION pbl4.fn_student_profile_update(p_token UUID, p_email TEXT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; v_old TEXT; v_id BIGINT;
BEGIN
    a := pbl4._auth(p_token, 'STUDENT');
    p_email := nullif(btrim(coalesce(p_email, '')), '');
    IF p_email IS NULL THEN RETURN json_build_object('ok', FALSE, 'msg', '이메일을 입력하세요.'); END IF;
    IF p_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' THEN
        RETURN json_build_object('ok', FALSE, 'msg', '이메일 형식이 올바르지 않습니다.'); END IF;
    SELECT email INTO v_old FROM pbl4.student_contact WHERE student_no = a.student_no;
    IF p_email IS NOT DISTINCT FROM v_old THEN
        RETURN json_build_object('ok', FALSE, 'msg', '현재 이메일과 같습니다.'); END IF;

    UPDATE pbl4.student_contact SET email = p_email WHERE student_no = a.student_no;
    -- 변경 기록 (바로 반영이므로 APPROVED 로 남긴다). 관리자 '변경 내역'에서 여부만 확인.
    INSERT INTO pbl3.student_info_change_request (student_no, field_name, old_value, new_value, requested_at, status, processed_at)
    VALUES (a.student_no, 'email', v_old, p_email, now(), 'APPROVED', now()) RETURNING request_id INTO v_id;
    INSERT INTO pbl4.web_pbl3_row (kind, row_id) VALUES ('change', v_id);
    INSERT INTO pbl4.activity_log (account_id, action, target, detail)
    VALUES (a.account_id, 'PROFILE_EDIT', '이메일', coalesce(v_old, '') || ' → ' || p_email);
    RETURN json_build_object('ok', TRUE, 'msg', '회원정보가 수정되었습니다.');
END $$;

-- 비밀번호 변경 (현재 비밀번호 확인 후 바로 반영)
CREATE FUNCTION pbl4.fn_student_password_change(p_token UUID, p_current TEXT, p_new TEXT, p_confirm TEXT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; v_salt TEXT;
BEGIN
    a := pbl4._auth(p_token, 'STUDENT');
    IF a.pw_hash <> pbl4.fn_hash(a.pw_salt, coalesce(p_current, '')) THEN
        RETURN json_build_object('ok', FALSE, 'msg', '현재 비밀번호가 올바르지 않습니다.'); END IF;
    IF coalesce(length(p_new), 0) < 8 OR length(p_new) > 20 THEN
        RETURN json_build_object('ok', FALSE, 'msg', '비밀번호는 8~20자로 입력하세요.'); END IF;
    IF p_new <> coalesce(p_confirm, '') THEN
        RETURN json_build_object('ok', FALSE, 'msg', '새 비밀번호가 서로 일치하지 않습니다.'); END IF;
    IF p_new = p_current THEN
        RETURN json_build_object('ok', FALSE, 'msg', '현재 비밀번호와 다른 비밀번호를 입력하세요.'); END IF;

    v_salt := md5(random()::TEXT || clock_timestamp()::TEXT || a.login_id);
    UPDATE pbl4.app_account SET pw_salt = v_salt, pw_hash = pbl4.fn_hash(v_salt, p_new)
     WHERE account_id = a.account_id;
    INSERT INTO pbl4.activity_log (account_id, action, target) VALUES (a.account_id, 'PASSWORD', '비밀번호 변경');
    RETURN json_build_object('ok', TRUE, 'msg', '비밀번호가 변경되었습니다.');
END $$;

-- ===========================================================================
-- 학생: 만족도 설문 (출석한 회차 → 설문 → 마일리지 적립 대상)
-- ===========================================================================
-- 설문·마일리지 요약 + 설문 필요 목록
CREATE FUNCTION pbl4.fn_student_surveys(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    a := pbl4._auth(p_token, 'STUDENT');
    RETURN json_build_object(
      -- 프로그램별: 출석했고 설문 완료 → 마일리지 적립 대상 / 미완료 → 설문 필요
      'mileage', (SELECT json_build_object(
                     'earned', coalesce(sum(mc.participation_mileage) FILTER (WHERE x.surveyed), 0),
                     'held',   coalesce(sum(mc.participation_mileage) FILTER (WHERE NOT x.surveyed), 0),
                     'progs_done', count(*) FILTER (WHERE x.surveyed),
                     'progs_hold', count(*) FILTER (WHERE NOT x.surveyed))
                   FROM (SELECT ps.program_id,
                                bool_or(EXISTS (SELECT 1 FROM pbl3.survey sv
                                                JOIN pbl3.survey_response r ON r.survey_id = sv.survey_id
                                               WHERE sv.session_id = pp.session_id AND r.student_no = a.student_no)) AS surveyed
                           FROM pbl3.program_participant pp
                           JOIN pbl3.program_session ps USING (session_id)
                          WHERE pp.student_no = a.student_no AND pp.attendance_status = 'ATTENDED'
                          GROUP BY ps.program_id) x
                   JOIN pbl3.mileage_criteria mc USING (program_id)),
      -- 설문 필요: 출석했고 설문이 열려 있으나 아직 응답하지 않은 회차
      'pending', (SELECT coalesce(json_agg(json_build_object(
                     'sid', pp.session_id, 'name', p.program_name, 'no', ps.session_no,
                     'date', to_char(ps.session_date, 'YYYY.MM.DD'), 'mileage', coalesce(mc.participation_mileage, 0))
                     ORDER BY ps.session_date DESC), '[]')
                   FROM pbl3.program_participant pp
                   JOIN pbl3.program_session ps USING (session_id)
                   JOIN pbl3.program p USING (program_id)
                   JOIN pbl3.survey sv ON sv.session_id = pp.session_id
                   LEFT JOIN pbl3.mileage_criteria mc ON mc.program_id = p.program_id
                  WHERE pp.student_no = a.student_no AND pp.attendance_status = 'ATTENDED'
                    AND NOT EXISTS (SELECT 1 FROM pbl3.survey_response r
                                     WHERE r.survey_id = sv.survey_id AND r.student_no = a.student_no)),
      'done', (SELECT count(*) FROM pbl3.survey_response WHERE student_no = a.student_no)
    );
END $$;

-- 특정 회차 설문 양식 (문항)
CREATE FUNCTION pbl4.fn_student_survey_form(p_token UUID, p_session_id INT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; v_survey INT;
BEGIN
    a := pbl4._auth(p_token, 'STUDENT');
    SELECT sv.survey_id INTO v_survey FROM pbl3.survey sv
      JOIN pbl3.program_participant pp ON pp.session_id = sv.session_id
     WHERE sv.session_id = p_session_id AND pp.student_no = a.student_no AND pp.attendance_status = 'ATTENDED';
    IF NOT FOUND THEN RETURN json_build_object('error', '설문 대상이 아닙니다.'); END IF;
    IF EXISTS (SELECT 1 FROM pbl3.survey_response WHERE survey_id = v_survey AND student_no = a.student_no) THEN
        RETURN json_build_object('error', '이미 응답한 설문입니다.');
    END IF;
    RETURN json_build_object(
      'sid', p_session_id,
      'title', (SELECT survey_name FROM pbl3.survey WHERE survey_id = v_survey),
      'questions', (SELECT json_agg(json_build_object(
                       'qid', question_id, 'text', question_text, 'type', question_type,
                       'max', scale_max) ORDER BY display_order)
                      FROM pbl3.survey_question WHERE survey_id = v_survey));
END $$;

-- 설문 제출: p_scores = {"문항id": 점수, ...}, p_comment = 자유 의견
CREATE FUNCTION pbl4.fn_student_survey_submit(p_token UUID, p_session_id INT, p_scores JSONB, p_comment TEXT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; v_survey INT; v_resp BIGINT; v_grade SMALLINT; v_dept TEXT;
        q RECORD; v_score INT;
BEGIN
    a := pbl4._auth(p_token, 'STUDENT');
    SELECT sv.survey_id INTO v_survey FROM pbl3.survey sv
      JOIN pbl3.program_participant pp ON pp.session_id = sv.session_id
     WHERE sv.session_id = p_session_id AND pp.student_no = a.student_no AND pp.attendance_status = 'ATTENDED';
    IF NOT FOUND THEN RETURN json_build_object('ok', FALSE, 'msg', '설문 대상이 아닙니다.'); END IF;
    IF EXISTS (SELECT 1 FROM pbl3.survey_response WHERE survey_id = v_survey AND student_no = a.student_no) THEN
        RETURN json_build_object('ok', FALSE, 'msg', '이미 응답한 설문입니다.');
    END IF;

    SELECT s.dept_code, pbl3.fn_grade_at(s.admission_date, s.admission_type, current_date)
      INTO v_dept, v_grade FROM pbl3.student s WHERE s.student_no = a.student_no;
    v_grade := LEAST(GREATEST(v_grade, 1), 4);

    INSERT INTO pbl3.survey_response
        (survey_id, student_no, grade_at_response, dept_code_at_response, responded_at, started_at, is_completed)
    VALUES (v_survey, a.student_no, v_grade, v_dept, now(), now() - INTERVAL '3 minutes', TRUE)
    RETURNING response_id INTO v_resp;
    INSERT INTO pbl4.web_pbl3_row (kind, row_id) VALUES ('survey', v_resp);

    FOR q IN SELECT question_id, question_type, scale_max FROM pbl3.survey_question WHERE survey_id = v_survey LOOP
        IF q.question_type = 'SCALE' THEN
            v_score := (p_scores ->> q.question_id::TEXT)::INT;
            IF v_score IS NULL OR v_score < 1 OR v_score > q.scale_max THEN
                RAISE EXCEPTION '문항 % 점수가 올바르지 않습니다 (1~%)', q.question_id, q.scale_max
                      USING ERRCODE = 'check_violation';
            END IF;
            INSERT INTO pbl3.survey_response_detail (response_id, question_id, score)
            VALUES (v_resp, q.question_id, v_score);
        ELSIF nullif(btrim(coalesce(p_comment, '')), '') IS NOT NULL THEN
            -- 상세는 점수 또는 텍스트 중 하나만 허용. 의견이 있을 때만 TEXT 행을 넣는다.
            INSERT INTO pbl3.survey_response_detail (response_id, question_id, text_answer)
            VALUES (v_resp, q.question_id, btrim(p_comment));
        END IF;
    END LOOP;

    INSERT INTO pbl4.activity_log (account_id, action, target)
    VALUES (a.account_id, 'SURVEY', (SELECT survey_name FROM pbl3.survey WHERE survey_id = v_survey));
    RETURN json_build_object('ok', TRUE, 'msg', '만족도 설문을 제출했습니다. 마일리지 적립 대상이 됩니다.');
END $$;

-- ===========================================================================
-- 관리자: 회원정보 변경 내역 (여부만, 읽기 전용) + 학생 활동 로그
-- ===========================================================================
CREATE FUNCTION pbl4.fn_admin_changes(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    RETURN json_build_object(
      -- 학생이 바꾼 회원정보 내역 (이메일·SMS 등). 여부만 보여준다.
      'changes', (SELECT coalesce(json_agg(json_build_object(
                     'no', substr(c.student_no, 3), 'field', pbl4._field_label(c.field_name),
                     'old', pbl4._field_disp(c.field_name, c.old_value), 'new', pbl4._field_disp(c.field_name, c.new_value),
                     'status', c.status, 'at', to_char(coalesce(c.processed_at, c.requested_at), 'YYYY.MM.DD HH24:MI'))
                     ORDER BY coalesce(c.processed_at, c.requested_at) DESC NULLS LAST, c.request_id DESC), '[]')
                   FROM (SELECT * FROM pbl3.student_info_change_request
                          ORDER BY coalesce(processed_at, requested_at) DESC NULLS LAST, request_id DESC LIMIT 15) c),
      -- 학생 관련 활동 로그 (여부 수준)
      'log', (SELECT coalesce(json_agg(json_build_object(
                  'at', to_char(l.logged_at, 'MM/DD HH24:MI'), 'who', acc.login_id,
                  'action', l.action, 'target', l.target, 'detail', l.detail) ORDER BY l.logged_at DESC), '[]')
                FROM (SELECT * FROM pbl4.activity_log
                       WHERE action IN ('PROFILE_EDIT', 'PASSWORD', 'VIEW_STUDENT', 'SURVEY')
                       ORDER BY logged_at DESC LIMIT 12) l
                JOIN pbl4.app_account acc USING (account_id))
    );
END $$;

-- ===========================================================================
-- 권한
-- ===========================================================================
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA pbl4 FROM PUBLIC;
GRANT EXECUTE ON FUNCTION pbl4.fn_student_profile(UUID),
                          pbl4.fn_student_profile_update(UUID, TEXT),
                          pbl4.fn_student_password_change(UUID, TEXT, TEXT, TEXT),
                          pbl4.fn_student_surveys(UUID), pbl4.fn_student_survey_form(UUID, INT),
                          pbl4.fn_student_survey_submit(UUID, INT, JSONB, TEXT) TO web_student;
GRANT EXECUTE ON FUNCTION pbl4.fn_admin_changes(UUID) TO web_admin;
