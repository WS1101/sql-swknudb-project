\encoding UTF8
SET search_path=public,pg_temp;
-- 승인·반려 처리 함수
-- 처리자 권한 확인 → 대상 행 잠금 → 상태·업무 조건 검사 → 변경 및 로그 기록
-- 함수 실행 중 오류가 발생하면 해당 작업과 로그가 함께 취소된다.

-- 공통 감사 로그 기록

CREATE OR REPLACE FUNCTION fn_write_change_log(
    p_target_type   TEXT,
    p_target_id     TEXT,
    p_action_type   TEXT,
    p_before_value  JSONB,
    p_after_value   JSONB,
    p_processed_by  TEXT,
    p_reason        TEXT        DEFAULT NULL,
    p_processed_at  TIMESTAMPTZ DEFAULT NULL
)
RETURNS BIGINT AS $$
DECLARE
    v_log_id BIGINT;
BEGIN
    IF to_regclass('public.' || p_target_type) IS NULL THEN
        RAISE EXCEPTION 'change_log: 존재하지 않는 테이블명입니다 (%)', p_target_type;
    END IF;

    INSERT INTO change_log (target_type, target_id, action_type,
                            before_value, after_value, processed_by,
                            processed_at, reason)
    VALUES (p_target_type, p_target_id, p_action_type,
            p_before_value, p_after_value, p_processed_by,
            COALESCE(p_processed_at, now()), p_reason)
    RETURNING log_id INTO v_log_id;

    RETURN v_log_id;
END;
$$ LANGUAGE plpgsql;

-- 활성 관리자 여부 검사
CREATE OR REPLACE FUNCTION fn_assert_admin(p_user_id TEXT)
RETURNS VOID AS $$
BEGIN
    PERFORM fn_assert_actor(p_user_id);
    IF NOT EXISTS (
        SELECT 1
          FROM admin a
          JOIN app_user u ON u.user_id = a.staff_no
         WHERE a.staff_no = p_user_id
           AND u.is_active
    ) THEN
        RAISE EXCEPTION '활성 관리자만 처리할 수 있습니다 (%)', p_user_id
            USING ERRCODE = '42501';   -- insufficient_privilege
    END IF;
END;
$$ LANGUAGE plpgsql;
-- 활성 사용자의 업무 권한 검사. 권한 코드는 seed/01_common.sql과 맞춘다.
CREATE OR REPLACE FUNCTION fn_assert_permission(
    p_user_id         TEXT,
    p_permission_code TEXT
)
RETURNS VOID AS $$
BEGIN
    PERFORM fn_assert_actor(p_user_id);
    IF NOT EXISTS (
        SELECT 1
          FROM app_user u
          JOIN user_role ur       ON ur.user_id = u.user_id
          JOIN role_permission rp ON rp.role_id = ur.role_id
          JOIN permission p       ON p.permission_id = rp.permission_id
         WHERE u.user_id = p_user_id
           AND u.is_active
           AND p.permission_code = p_permission_code
    ) THEN
        RAISE EXCEPTION '해당 업무를 처리할 권한이 없습니다 (사용자 %, 권한 %)',
            p_user_id, p_permission_code
            USING ERRCODE = '42501';   -- insufficient_privilege
    END IF;
END;
$$ LANGUAGE plpgsql;

-- 학생정보 변경 요청·승인·반려

-- 기존 값은 student에서 가져오고, 같은 값·동일 항목 대기 요청은 거부한다.
CREATE OR REPLACE FUNCTION fn_create_student_info_change_request(
    p_student_no    TEXT,
    p_field_name    TEXT,
    p_new_value     TEXT,
    p_requested_at  TIMESTAMPTZ DEFAULT NULL
)
RETURNS BIGINT AS $$
DECLARE
    v_student   student%ROWTYPE;
    v_req       student_info_change_request%ROWTYPE;
    v_new_value TEXT := p_new_value;
    v_old_value TEXT;
BEGIN
    PERFORM fn_assert_actor(p_student_no);
    -- 시드용 슈퍼유저 세션을 제외한 로그인은 변경 요청 권한이 필요하다.
    IF NOT EXISTS(SELECT FROM pg_roles WHERE rolname=session_user AND rolsuper) THEN
        PERFORM fn_assert_permission(p_student_no,'STUDENT_CHANGE_REQUEST');
    END IF;
    SELECT * INTO v_student FROM student WHERE student_no = p_student_no;
    IF NOT FOUND THEN
        RAISE EXCEPTION '존재하지 않는 학생입니다 (%)', p_student_no;
    END IF;

    IF p_field_name NOT IN ('phone_number', 'email', 'sms_opt_in') THEN
        RAISE EXCEPTION '변경 요청할 수 없는 항목입니다 (%)', p_field_name;
    END IF;

    -- SMS 수신여부는 'true' / 'false' 로 통일
    IF p_field_name = 'sms_opt_in' THEN
        v_new_value := lower(btrim(p_new_value));
        IF v_new_value NOT IN ('true', 'false') THEN
            RAISE EXCEPTION 'sms_opt_in 값은 true 또는 false 여야 합니다 (%)', p_new_value;
        END IF;
    END IF;

    v_old_value := to_jsonb(v_student) ->> p_field_name;

    IF v_old_value IS NOT DISTINCT FROM v_new_value THEN
        RAISE EXCEPTION '현재 값과 같은 값으로는 변경 요청할 수 없습니다';
    END IF;

    INSERT INTO student_info_change_request
        (student_no, field_name, old_value, new_value, requested_at)
    VALUES
        (p_student_no, p_field_name, v_old_value, v_new_value,
         COALESCE(p_requested_at, now()))
    RETURNING * INTO v_req;

    PERFORM fn_write_change_log(
        'student_info_change_request', v_req.request_id::text, 'CREATE',
        NULL, to_jsonb(v_req),
        p_student_no, '학생정보 변경 요청', v_req.requested_at);

    RETURN v_req.request_id;
END;
$$ LANGUAGE plpgsql;

-- 승인 시 학생 정보와 로그를 함께 갱신한다. 요청 이후 값이 바뀌었으면 거부한다.
CREATE OR REPLACE FUNCTION fn_approve_student_info_change(
    p_request_id    BIGINT,
    p_admin         TEXT,
    p_comment       TEXT        DEFAULT NULL,
    p_processed_at  TIMESTAMPTZ DEFAULT NULL
)
RETURNS VOID AS $$
DECLARE
    v_req      student_info_change_request%ROWTYPE;
    v_before   student%ROWTYPE;
    v_after    student%ROWTYPE;
    v_field    TEXT;
    v_at       TIMESTAMPTZ := COALESCE(p_processed_at, now());
BEGIN
    PERFORM fn_assert_admin(p_admin);
    PERFORM fn_assert_permission(p_admin, 'STUDENT_CHANGE_PROCESS');

    SELECT * INTO v_req
      FROM student_info_change_request
     WHERE request_id = p_request_id
       FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION '존재하지 않는 요청입니다 (%)', p_request_id;
    END IF;

    IF v_req.status <> 'PENDING' THEN
        RAISE EXCEPTION '대기 중인 요청만 승인할 수 있습니다 (현재 상태: %)', v_req.status;
    END IF;

    IF v_at < v_req.requested_at THEN
        RAISE EXCEPTION '처리일시가 요청일시보다 빠를 수 없습니다';
    END IF;

    v_field := v_req.field_name;

    SELECT * INTO v_before FROM student
     WHERE student_no = v_req.student_no
       FOR UPDATE;

    IF (to_jsonb(v_before) ->> v_field) IS DISTINCT FROM v_req.old_value THEN
        RAISE EXCEPTION '요청 이후 학생 정보가 변경되었습니다. 요청을 반려하고 다시 요청해야 합니다';
    END IF;

    -- 컬럼 타입이 달라 항목별로 갱신한다.
    IF v_field = 'phone_number' THEN
        UPDATE student SET phone_number = v_req.new_value
         WHERE student_no = v_req.student_no
        RETURNING * INTO v_after;
    ELSIF v_field = 'email' THEN
        UPDATE student SET email = v_req.new_value
         WHERE student_no = v_req.student_no
        RETURNING * INTO v_after;
    ELSIF v_field = 'sms_opt_in' THEN
        UPDATE student SET sms_opt_in = v_req.new_value::boolean
         WHERE student_no = v_req.student_no
        RETURNING * INTO v_after;
    END IF;

    UPDATE student_info_change_request
       SET status       = 'APPROVED',
           processed_by = p_admin,
           processed_at = v_at,
           comment      = p_comment
     WHERE request_id = p_request_id;

    PERFORM fn_write_change_log(
        'student_info_change_request', p_request_id::text, 'APPROVE',
        jsonb_build_object('status', 'PENDING'),
        jsonb_strip_nulls(jsonb_build_object(
            'status', 'APPROVED', 'processed_by', p_admin,
            'processed_at', v_at, 'comment', p_comment)),
        p_admin, p_comment, v_at);

    PERFORM fn_write_change_log(
        'student', v_req.student_no, 'UPDATE',
        jsonb_build_object(v_field, to_jsonb(v_before) -> v_field),
        jsonb_build_object(v_field, to_jsonb(v_after)  -> v_field),
        p_admin, '변경 요청 ' || p_request_id || ' 승인 반영', v_at);
END;
$$ LANGUAGE plpgsql;

-- 변경 요청 반려. 사유는 필수이며 학생 정보는 유지한다.
CREATE OR REPLACE FUNCTION fn_reject_student_info_change(
    p_request_id    BIGINT,
    p_admin         TEXT,
    p_comment       TEXT,
    p_processed_at  TIMESTAMPTZ DEFAULT NULL
)
RETURNS VOID AS $$
DECLARE
    v_req  student_info_change_request%ROWTYPE;
    v_at   TIMESTAMPTZ := COALESCE(p_processed_at, now());
BEGIN
    PERFORM fn_assert_admin(p_admin);
    PERFORM fn_assert_permission(p_admin, 'STUDENT_CHANGE_PROCESS');

    SELECT * INTO v_req
      FROM student_info_change_request
     WHERE request_id = p_request_id
       FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION '존재하지 않는 요청입니다 (%)', p_request_id;
    END IF;

    IF v_req.status <> 'PENDING' THEN
        RAISE EXCEPTION '대기 중인 요청만 반려할 수 있습니다 (현재 상태: %)', v_req.status;
    END IF;

    IF p_comment IS NULL OR btrim(p_comment) = '' THEN
        RAISE EXCEPTION '반려 사유를 입력해야 합니다';
    END IF;

    IF v_at < v_req.requested_at THEN
        RAISE EXCEPTION '처리일시가 요청일시보다 빠를 수 없습니다';
    END IF;

    UPDATE student_info_change_request
       SET status       = 'REJECTED',
           processed_by = p_admin,
           processed_at = v_at,
           comment      = p_comment
     WHERE request_id = p_request_id;

    PERFORM fn_write_change_log(
        'student_info_change_request', p_request_id::text, 'REJECT',
        jsonb_build_object('status', 'PENDING'),
        jsonb_build_object(
            'status', 'REJECTED', 'processed_by', p_admin,
            'processed_at', v_at, 'comment', p_comment),
        p_admin, p_comment, v_at);
END;
$$ LANGUAGE plpgsql;


-- 마일리지 승인

-- 지급 근거·현재 기준을 확인하되 실제 적립액은 신청 시점 값을 사용한다.
CREATE OR REPLACE FUNCTION fn_approve_mileage_application(
    p_application_id BIGINT,
    p_admin          TEXT,
    p_comment        TEXT        DEFAULT NULL,
    p_processed_at   TIMESTAMPTZ DEFAULT NULL
)
RETURNS VOID AS $$
DECLARE
    v_application       mileage_application%ROWTYPE;
    v_student           student%ROWTYPE;
    v_student_after     student%ROWTYPE;
    v_expected_mileage  INT;
    v_source_student_no TEXT;
    v_at                TIMESTAMPTZ := COALESCE(p_processed_at, now());
BEGIN
    PERFORM fn_assert_admin(p_admin);
    PERFORM fn_assert_permission(p_admin, 'MILEAGE_MANAGE');
    SELECT * INTO v_application
      FROM mileage_application
     WHERE application_id = p_application_id
       FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION '존재하지 않는 마일리지 신청입니다 (%)', p_application_id;
    END IF;

    IF v_application.status <> 'PENDING' THEN
        RAISE EXCEPTION
            '대기 중인 마일리지 신청만 승인할 수 있습니다 (현재 상태: %)',
            v_application.status;
    END IF;

    IF v_at < v_application.applied_at THEN
        RAISE EXCEPTION '처리일시가 신청일시보다 빠를 수 없습니다';
    END IF;

    IF v_application.requested_mileage <= 0 THEN
        RAISE EXCEPTION '신청 마일리지는 0보다 커야 합니다';
    END IF;

    IF v_application.source_type = 'PROGRAM' THEN
        SELECT CASE v_application.participation_type
                   WHEN 'PARTICIPATION' THEN mc.participation_mileage
                   WHEN 'AWARD' THEN mc.award_mileage
               END
          INTO v_expected_mileage
          FROM program p
          JOIN mileage_criteria mc ON mc.program_id = p.program_id
         WHERE p.program_id = v_application.program_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                '연결된 프로그램 또는 마일리지 지급 기준이 없습니다 (%)',
                v_application.program_id;
        END IF;

        IF v_expected_mileage IS NULL THEN
            RAISE EXCEPTION
                '선택한 참여 구분의 마일리지 지급 기준이 없습니다 (%)',
                v_application.participation_type;
        END IF;
    ELSIF v_application.source_type = 'TOPCIT' THEN
        SELECT ts.student_no, tmc.mileage_awarded
          INTO v_source_student_no, v_expected_mileage
          FROM topcit_score ts
          JOIN topcit_mileage_criteria tmc
            ON int4range(tmc.min_score, tmc.max_score, '[)') @> ts.total_score
         WHERE ts.score_id = v_application.topcit_score_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                '연결된 TOPCIT 점수 또는 마일리지 지급 기준이 없습니다 (%)',
                v_application.topcit_score_id;
        END IF;

        IF v_source_student_no IS DISTINCT FROM v_application.student_no THEN
            RAISE EXCEPTION
                'TOPCIT 점수의 학생과 마일리지 신청 학생이 일치하지 않습니다';
        END IF;
    ELSE
        RAISE EXCEPTION '지원하지 않는 마일리지 적립 근거입니다 (%)',
            v_application.source_type;
    END IF;

    IF v_expected_mileage <= 0 THEN
        RAISE EXCEPTION '지급 기준 마일리지는 0보다 커야 합니다 (%)',
            v_expected_mileage;
    END IF;

    IF v_application.requested_mileage <> v_expected_mileage THEN
        RAISE NOTICE '신청 이후 지급 기준이 변경되었습니다 (신청 시점 %, 현재 %). 신청 시점 값으로 승인합니다',
            v_application.requested_mileage, v_expected_mileage;
    END IF;
    -- 학생 행을 잠근 뒤 신청 승인과 누적 마일리지를 함께 갱신
    SELECT * INTO v_student
      FROM student
     WHERE student_no = v_application.student_no
       FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION '존재하지 않는 학생입니다 (%)', v_application.student_no;
    END IF;

    UPDATE mileage_application
       SET status      = 'APPROVED',
           approved_by = p_admin,
           approved_at = v_at,
           comment     = p_comment
     WHERE application_id = p_application_id;

    UPDATE student
       SET cumulative_mileage = cumulative_mileage + v_application.requested_mileage
     WHERE student_no = v_application.student_no
    RETURNING * INTO v_student_after;

    PERFORM fn_write_change_log(
        'mileage_application', p_application_id::text, 'APPROVE',
        jsonb_build_object('status', 'PENDING'),
        jsonb_strip_nulls(jsonb_build_object(
            'status', 'APPROVED', 'approved_by', p_admin,
            'approved_at', v_at, 'comment', p_comment)),
        p_admin, p_comment, v_at);

    PERFORM fn_write_change_log(
        'student', v_application.student_no, 'UPDATE',
        jsonb_build_object('cumulative_mileage', v_student.cumulative_mileage),
        jsonb_build_object('cumulative_mileage', v_student_after.cumulative_mileage),
        p_admin, '마일리지 신청 ' || p_application_id || ' 승인 반영', v_at);
END;
$$ LANGUAGE plpgsql;

-- 마일리지 신청 반려. 사유는 필수이며 누적 마일리지는 유지한다.
CREATE OR REPLACE FUNCTION fn_reject_mileage_application(
    p_application_id BIGINT,
    p_admin          TEXT,
    p_comment        TEXT,
    p_processed_at   TIMESTAMPTZ DEFAULT NULL
)
RETURNS VOID AS $$
DECLARE
    v_application mileage_application%ROWTYPE;
    v_at          TIMESTAMPTZ := COALESCE(p_processed_at, now());
BEGIN
    PERFORM fn_assert_admin(p_admin);
    PERFORM fn_assert_permission(p_admin, 'MILEAGE_MANAGE');
    SELECT * INTO v_application
      FROM mileage_application
     WHERE application_id = p_application_id
       FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION '존재하지 않는 마일리지 신청입니다 (%)', p_application_id;
    END IF;

    IF v_application.status <> 'PENDING' THEN
        RAISE EXCEPTION
            '대기 중인 마일리지 신청만 반려할 수 있습니다 (현재 상태: %)',
            v_application.status;
    END IF;

    IF p_comment IS NULL OR btrim(p_comment) = '' THEN
        RAISE EXCEPTION '반려 사유를 입력해야 합니다';
    END IF;

    IF v_at < v_application.applied_at THEN
        RAISE EXCEPTION '처리일시가 신청일시보다 빠를 수 없습니다';
    END IF;

    UPDATE mileage_application
       SET status      = 'REJECTED',
           approved_by = p_admin,
           approved_at = v_at,
           comment     = p_comment
     WHERE application_id = p_application_id;

    PERFORM fn_write_change_log(
        'mileage_application', p_application_id::text, 'REJECT',
        jsonb_build_object('status', 'PENDING'),
        jsonb_build_object(
            'status', 'REJECTED', 'approved_by', p_admin,
            'approved_at', v_at, 'comment', p_comment),
        p_admin, p_comment, v_at);
END;
$$ LANGUAGE plpgsql;


-- 지급 기준으로 신청 등록. 관리자 직권등록은 즉시 승인한다.
CREATE OR REPLACE FUNCTION fn_create_mileage_application(
    p_student_no         TEXT,
    p_source_type        TEXT,
    p_registered_by      TEXT,
    p_registration_path  TEXT        DEFAULT 'STUDENT_REQUEST',
    p_program_id         INT         DEFAULT NULL,
    p_topcit_score_id    BIGINT      DEFAULT NULL,
    p_participation_type TEXT        DEFAULT NULL,
    p_memo               TEXT        DEFAULT NULL,
    p_applied_at         TIMESTAMPTZ DEFAULT NULL
)
RETURNS BIGINT AS $$
DECLARE
    v_application       mileage_application%ROWTYPE;
    v_expected_mileage  INT;
    v_source_student_no TEXT;
    v_at                TIMESTAMPTZ := COALESCE(p_applied_at, now());
BEGIN
    PERFORM fn_assert_actor(p_registered_by);
    IF NOT EXISTS (SELECT 1 FROM student WHERE student_no = p_student_no) THEN
        RAISE EXCEPTION '존재하지 않는 학생입니다 (%)', p_student_no;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM app_user WHERE user_id = p_registered_by AND is_active
    ) THEN
        RAISE EXCEPTION '활성 사용자만 신청을 등록할 수 있습니다 (%)', p_registered_by
            USING ERRCODE = '42501';
    END IF;

    IF p_registration_path = 'ADMIN_DIRECT' THEN
        PERFORM fn_assert_admin(p_registered_by);
        PERFORM fn_assert_permission(p_registered_by, 'MILEAGE_MANAGE');
    ELSIF p_registration_path = 'STUDENT_REQUEST' THEN
        IF NOT EXISTS(SELECT FROM pg_roles WHERE rolname=session_user AND rolsuper) THEN
            PERFORM fn_assert_permission(p_registered_by,'MILEAGE_APPLY');
        END IF;
        IF p_registered_by IS DISTINCT FROM p_student_no THEN
            RAISE EXCEPTION '학생은 본인 명의로만 신청할 수 있습니다'
                USING ERRCODE = '42501';
        END IF;
    ELSE
        RAISE EXCEPTION '지원하지 않는 신청 등록 경로입니다 (%)', p_registration_path;
    END IF;

    -- 지급 근거와 기준을 잠가 즉시 승인까지 같은 기준을 사용한다.
    IF p_source_type = 'PROGRAM' THEN
        IF p_program_id IS NULL OR p_topcit_score_id IS NOT NULL
           OR p_participation_type IS NULL
           OR p_participation_type NOT IN ('PARTICIPATION', 'AWARD') THEN
            RAISE EXCEPTION '프로그램 신청은 프로그램 ID와 참여·입상 구분이 필요합니다';
        END IF;

        SELECT CASE p_participation_type
                   WHEN 'PARTICIPATION' THEN mc.participation_mileage
                   WHEN 'AWARD' THEN mc.award_mileage
               END
          INTO v_expected_mileage
          FROM program pg
          JOIN mileage_criteria mc ON mc.program_id = pg.program_id
         WHERE pg.program_id = p_program_id
           FOR SHARE OF pg, mc;
        IF NOT FOUND THEN
            RAISE EXCEPTION '연결된 프로그램 또는 마일리지 지급 기준이 없습니다 (%)',
                p_program_id;
        END IF;

        IF EXISTS (
            SELECT 1 FROM mileage_application
             WHERE student_no = p_student_no AND program_id = p_program_id
               AND source_type = 'PROGRAM' AND status IN ('PENDING', 'APPROVED')
        ) THEN
            RAISE EXCEPTION '이미 대기 중이거나 승인된 프로그램 신청이 있습니다';
        END IF;
    ELSIF p_source_type = 'TOPCIT' THEN
        IF p_topcit_score_id IS NULL OR p_program_id IS NOT NULL
           OR p_participation_type IS NOT NULL THEN
            RAISE EXCEPTION 'TOPCIT 신청은 TOPCIT 점수 ID만 지급 근거로 사용합니다';
        END IF;

        SELECT ts.student_no, tmc.mileage_awarded
          INTO v_source_student_no, v_expected_mileage
          FROM topcit_score ts
          JOIN topcit_mileage_criteria tmc
            ON int4range(tmc.min_score, tmc.max_score, '[)') @> ts.total_score
         WHERE ts.score_id = p_topcit_score_id
           FOR SHARE OF ts, tmc;
        IF NOT FOUND THEN
            RAISE EXCEPTION '연결된 TOPCIT 점수 또는 마일리지 지급 기준이 없습니다 (%)',
                p_topcit_score_id;
        END IF;

        IF v_source_student_no IS DISTINCT FROM p_student_no THEN
            RAISE EXCEPTION 'TOPCIT 점수의 학생과 마일리지 신청 학생이 일치하지 않습니다';
        END IF;

        IF EXISTS (
            SELECT 1 FROM mileage_application
             WHERE topcit_score_id = p_topcit_score_id
               AND source_type = 'TOPCIT' AND status IN ('PENDING', 'APPROVED')
        ) THEN
            RAISE EXCEPTION '이미 대기 중이거나 승인된 TOPCIT 신청이 있습니다';
        END IF;
    ELSE
        RAISE EXCEPTION '지원하지 않는 마일리지 적립 근거입니다 (%)', p_source_type;
    END IF;

    IF v_expected_mileage IS NULL OR v_expected_mileage <= 0 THEN
        RAISE EXCEPTION '선택한 유형의 양수 마일리지 지급 기준이 없습니다';
    END IF;

    -- FK 잠금 전에 학생 행을 잠가 동시 직권등록의 잠금 승격 교착을 막는다.
    IF p_registration_path = 'ADMIN_DIRECT' THEN
        PERFORM 1 FROM student WHERE student_no = p_student_no FOR UPDATE;
    END IF;

    INSERT INTO mileage_application
        (student_no, source_type, program_id, topcit_score_id,
         registration_path, registered_by, participation_type,
         requested_mileage, applied_at, status, memo)
    VALUES
        (p_student_no, p_source_type, p_program_id, p_topcit_score_id,
         p_registration_path, p_registered_by, p_participation_type,
         v_expected_mileage, v_at, 'PENDING', p_memo)
    RETURNING * INTO v_application;

    PERFORM fn_write_change_log(
        'mileage_application', v_application.application_id::text, 'CREATE',
        NULL, to_jsonb(v_application), p_registered_by, '마일리지 신청 등록', v_at);

    -- 승인 실패는 등록·로그까지 함께 롤백한다.
    IF p_registration_path = 'ADMIN_DIRECT' THEN
        PERFORM fn_approve_mileage_application(
            v_application.application_id, p_registered_by, p_memo, v_at);
    END IF;

    RETURN v_application.application_id;
END;
$$ LANGUAGE plpgsql;

-- 승인된 마일리지 회수
CREATE OR REPLACE FUNCTION fn_revoke_mileage_application(
    p_application_id BIGINT,
    p_admin          TEXT,
    p_comment        TEXT,
    p_processed_at   TIMESTAMPTZ DEFAULT NULL
)
RETURNS VOID AS $$
DECLARE
    v_application   mileage_application%ROWTYPE;
    v_student       student%ROWTYPE;
    v_student_after student%ROWTYPE;
    v_at            TIMESTAMPTZ := COALESCE(p_processed_at, now());
BEGIN
    PERFORM fn_assert_admin(p_admin);
    PERFORM fn_assert_permission(p_admin, 'MILEAGE_MANAGE');

    SELECT * INTO v_application
      FROM mileage_application
     WHERE application_id = p_application_id
       FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION '존재하지 않는 마일리지 신청입니다 (%)', p_application_id;
    END IF;

    IF v_application.status <> 'APPROVED' THEN
        RAISE EXCEPTION '승인된 마일리지 신청만 회수할 수 있습니다 (현재 상태: %)',
            v_application.status;
    END IF;

    IF p_comment IS NULL OR p_comment !~ '[^[:space:]]' THEN
        RAISE EXCEPTION '회수 사유를 입력해야 합니다';
    END IF;

    IF v_at < v_application.approved_at THEN
        RAISE EXCEPTION '회수일시가 승인일시보다 빠를 수 없습니다';
    END IF;

    -- 기존 승인 함수와 같은 순서로 신청 → 학생 행을 잠근다.
    SELECT * INTO v_student
      FROM student
     WHERE student_no = v_application.student_no
       FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION '존재하지 않는 학생입니다 (%)', v_application.student_no;
    END IF;

    IF v_student.cumulative_mileage < v_application.requested_mileage THEN
        RAISE EXCEPTION '누적 마일리지가 기존 지급액보다 작아 회수할 수 없습니다';
    END IF;

    -- 회수액은 현재 기준이 아닌 실제 지급액(requested_mileage)을 사용한다.
    UPDATE mileage_application
       SET status      = 'REVOKED',
           approved_by = p_admin,
           approved_at = v_at,
           comment     = p_comment
     WHERE application_id = p_application_id;

    UPDATE student
       SET cumulative_mileage = cumulative_mileage - v_application.requested_mileage
     WHERE student_no = v_application.student_no
    RETURNING * INTO v_student_after;

    -- 회수 전 승인자·승인일시를 로그에 보존한다.
    PERFORM fn_write_change_log(
        'mileage_application', p_application_id::text, 'REVOKE',
        jsonb_build_object(
            'status', v_application.status, 'approved_by', v_application.approved_by,
            'approved_at', v_application.approved_at,
            'requested_mileage', v_application.requested_mileage,
            'comment', v_application.comment),
        jsonb_build_object(
            'status', 'REVOKED', 'approved_by', p_admin, 'approved_at', v_at,
            'requested_mileage', v_application.requested_mileage, 'comment', p_comment),
        p_admin, p_comment, v_at);

    PERFORM fn_write_change_log(
        'student', v_application.student_no, 'UPDATE',
        jsonb_build_object('cumulative_mileage', v_student.cumulative_mileage),
        jsonb_build_object('cumulative_mileage', v_student_after.cumulative_mileage),
        p_admin, '마일리지 신청 ' || p_application_id || ' 회수 반영', v_at);
END;
$$ LANGUAGE plpgsql;

-- 본인 또는 처리 권한 관리자가 대기 신청 취소
CREATE OR REPLACE FUNCTION fn_cancel_mileage_application(
    p_application_id BIGINT,
    p_processed_by   TEXT,
    p_comment        TEXT        DEFAULT NULL,
    p_processed_at   TIMESTAMPTZ DEFAULT NULL
)
RETURNS VOID AS $$
DECLARE
    v_application mileage_application%ROWTYPE;
    v_at          TIMESTAMPTZ := COALESCE(p_processed_at, now());
BEGIN
    PERFORM fn_assert_actor(p_processed_by);
    SELECT * INTO v_application
      FROM mileage_application
     WHERE application_id = p_application_id
       FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION '존재하지 않는 마일리지 신청입니다 (%)', p_application_id;
    END IF;

    IF v_application.status <> 'PENDING' THEN
        RAISE EXCEPTION '대기 중인 마일리지 신청만 취소할 수 있습니다 (현재 상태: %)',
            v_application.status;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM app_user WHERE user_id = p_processed_by AND is_active
    ) THEN
        RAISE EXCEPTION '활성 사용자만 신청을 취소할 수 있습니다 (%)', p_processed_by
            USING ERRCODE = '42501';
    END IF;

    IF p_processed_by IS DISTINCT FROM v_application.student_no THEN
        PERFORM fn_assert_admin(p_processed_by);
        PERFORM fn_assert_permission(p_processed_by, 'MILEAGE_MANAGE');
    END IF;

    IF v_at < v_application.applied_at THEN
        RAISE EXCEPTION '취소일시가 신청일시보다 빠를 수 없습니다';
    END IF;

    UPDATE mileage_application
       SET status = 'CANCELLED', comment = p_comment
     WHERE application_id = p_application_id;

    -- 취소 전용 컬럼이 없으므로 처리자·일시는 공통 로그에 기록한다.
    PERFORM fn_write_change_log(
        'mileage_application', p_application_id::text, 'CANCEL',
        jsonb_build_object('status', v_application.status, 'comment', v_application.comment),
        jsonb_build_object('status', 'CANCELLED', 'comment', p_comment),
        p_processed_by, p_comment, v_at);
END;
$$ LANGUAGE plpgsql;


-- 지출 승인

-- 지출 등록
CREATE OR REPLACE FUNCTION fn_create_expenditure(
    p_project_id INT,
    p_budget_item_id INT,
    p_expenditure_date DATE,
    p_subject_type_code TEXT,
    p_professor_id TEXT,
    p_amount BIGINT,
    p_description TEXT,
    p_admin TEXT,
    p_program_id INT DEFAULT NULL,
    p_created_at TIMESTAMPTZ DEFAULT NULL
)
RETURNS BIGINT AS $$
DECLARE
    v_exp expenditure%ROWTYPE;
    v_start_date DATE;
    v_end_date DATE;
BEGIN
    PERFORM fn_assert_admin(p_admin);
    PERFORM fn_assert_permission(
        p_admin, 'EXPENDITURE_MANAGE'
    );

    IF p_expenditure_date IS NULL THEN
        RAISE EXCEPTION '지출일자를 입력해야 합니다';
    END IF;

    IF p_amount IS NULL OR p_amount <= 0 THEN
        RAISE EXCEPTION '지출금액은 0보다 커야 합니다';
    END IF;

    IF p_description IS NULL OR btrim(p_description) = '' THEN
        RAISE EXCEPTION '지출 내용을 입력해야 합니다';
    END IF;

    SELECT bp.start_date, bp.end_date
    INTO v_start_date, v_end_date
    FROM budget_project bp
    JOIN initial_budget ib
      ON ib.project_id = bp.project_id
    WHERE bp.project_id = p_project_id
      AND ib.budget_item_id = p_budget_item_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            '등록된 사업·예산항목 조합이 없습니다 (사업 %, 예산항목 %)',
            p_project_id, p_budget_item_id;
    END IF;

    IF p_expenditure_date NOT BETWEEN v_start_date AND v_end_date THEN
        RAISE EXCEPTION
            '지출일자가 사업 기간을 벗어났습니다 (%)',
            p_expenditure_date;
    END IF;

    INSERT INTO expenditure (
        project_id,
        budget_item_id,
        program_id,
        expenditure_date,
        subject_type_code,
        professor_id,
        amount,
        description,
        status,
        created_by,
        created_at
    )
    VALUES (
        p_project_id,
        p_budget_item_id,
        p_program_id,
        p_expenditure_date,
        p_subject_type_code,
        p_professor_id,
        p_amount,
        p_description,
        'PENDING',
        p_admin,
        COALESCE(p_created_at, now())
    )
    RETURNING * INTO v_exp;

    PERFORM fn_write_change_log(
        'expenditure',
        v_exp.expenditure_id::text,
        'CREATE',
        NULL,
        to_jsonb(v_exp),
        p_admin,
        '지출 등록',
        v_exp.created_at
    );

    RETURN v_exp.expenditure_id;
END;
$$ LANGUAGE plpgsql;


-- 최초예산 확정
CREATE OR REPLACE FUNCTION fn_confirm_initial_budget(
    p_project_id INT,
    p_budget_item_id INT,
    p_admin TEXT,
    p_comment TEXT DEFAULT NULL,
    p_processed_at TIMESTAMPTZ DEFAULT NULL
)
RETURNS VOID AS $$
DECLARE
    v_budget initial_budget%ROWTYPE;
    v_at TIMESTAMPTZ := COALESCE(p_processed_at, now());
BEGIN
    PERFORM fn_assert_admin(p_admin);
    PERFORM fn_assert_permission(
        p_admin, 'BUDGET_MANAGE'
    );

    SELECT * INTO v_budget
    FROM initial_budget
    WHERE project_id = p_project_id
      AND budget_item_id = p_budget_item_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            '존재하지 않는 최초예산입니다 (사업 %, 예산항목 %)',
            p_project_id, p_budget_item_id;
    END IF;

    IF v_budget.status <> 'UNCONFIRMED' THEN
        RAISE EXCEPTION
            '미확정 예산만 확정할 수 있습니다 (현재 상태: %)',
            v_budget.status;
    END IF;

    IF v_at < v_budget.created_at THEN
        RAISE EXCEPTION
            '확정일시가 예산 등록일시보다 빠를 수 없습니다';
    END IF;

    UPDATE initial_budget
    SET status = 'CONFIRMED'
    WHERE project_id = p_project_id
      AND budget_item_id = p_budget_item_id;

    PERFORM fn_write_change_log(
        'initial_budget',
        p_project_id::text || ':' || p_budget_item_id::text,
        'APPROVE',
        jsonb_build_object('status', 'UNCONFIRMED'),
        jsonb_build_object('status', 'CONFIRMED'),
        p_admin,
        COALESCE(p_comment, '최초예산 확정'),
        v_at
    );
END;
$$ LANGUAGE plpgsql;


-- 지출 승인: 사업 기간·누적 한도를 확인하고 한도 사용률 90% 이상이면 경고한다.
CREATE OR REPLACE FUNCTION fn_approve_expenditure(
    p_expenditure_id BIGINT,
    p_admin TEXT,
    p_comment TEXT DEFAULT NULL,
    p_processed_at TIMESTAMPTZ DEFAULT NULL
)
RETURNS VOID AS $$
DECLARE
    v_exp expenditure%ROWTYPE;
    v_budget initial_budget%ROWTYPE;
    v_used NUMERIC;
    v_at TIMESTAMPTZ := COALESCE(p_processed_at, now());
BEGIN
    PERFORM fn_assert_admin(p_admin);
    PERFORM fn_assert_permission(
        p_admin, 'EXPENDITURE_MANAGE'
    );

    SELECT * INTO v_exp
    FROM expenditure
    WHERE expenditure_id = p_expenditure_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            '존재하지 않는 지출입니다 (%)',
            p_expenditure_id;
    END IF;

    IF v_exp.status <> 'PENDING' THEN
        RAISE EXCEPTION
            '대기 중인 지출만 승인할 수 있습니다 (현재 상태: %)',
            v_exp.status;
    END IF;

    IF v_at < v_exp.created_at THEN
        RAISE EXCEPTION
            '처리일시가 지출 등록일시보다 빠를 수 없습니다';
    END IF;

    -- 예산 행 버전을 갱신해 REPEATABLE READ의 오래된 스냅샷에는 40001을 반환한다.
    UPDATE initial_budget SET expenditure_limit=expenditure_limit
     WHERE project_id=v_exp.project_id AND budget_item_id=v_exp.budget_item_id
     RETURNING * INTO v_budget;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            '연결된 최초예산이 없습니다 (사업 %, 예산항목 %)',
            v_exp.project_id, v_exp.budget_item_id;
    END IF;

    IF v_budget.status <> 'CONFIRMED' THEN
        RAISE EXCEPTION
            '확정된 예산항목만 지출 승인할 수 있습니다 (현재 상태: %)',
            v_budget.status;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM budget_project
        WHERE project_id = v_exp.project_id
          AND v_exp.expenditure_date BETWEEN start_date AND end_date
    ) THEN
        RAISE EXCEPTION
            '지출일자가 사업 기간을 벗어났습니다 (%)',
            v_exp.expenditure_date;
    END IF;

    SELECT COALESCE(SUM(amount), 0)
    INTO v_used
    FROM expenditure
    WHERE project_id = v_exp.project_id
      AND budget_item_id = v_exp.budget_item_id
      AND status = 'APPROVED';

    IF v_used + v_exp.amount > v_budget.expenditure_limit THEN
        RAISE EXCEPTION
            '지출한도 초과 (기승인 %, 신청 %, 한도 %)',
            v_used,
            v_exp.amount,
            v_budget.expenditure_limit;
    END IF;

    UPDATE expenditure
    SET status = 'APPROVED',
        approved_by = p_admin,
        approved_at = v_at,
        comment = p_comment
    WHERE expenditure_id = p_expenditure_id;

    IF (v_used + v_exp.amount) * 10
       >= v_budget.expenditure_limit::NUMERIC * 9 THEN

        RAISE NOTICE
            '지출한도의 90%% 이상을 사용했습니다 (누적 %, 한도 %)',
            v_used + v_exp.amount,
            v_budget.expenditure_limit;
    END IF;

    PERFORM fn_write_change_log(
        'expenditure',
        p_expenditure_id::text,
        'APPROVE',
        jsonb_strip_nulls(
            jsonb_build_object(
                'status', v_exp.status,
                'approved_by', v_exp.approved_by,
                'approved_at', v_exp.approved_at,
                'comment', v_exp.comment
            )
        ),
        jsonb_strip_nulls(
            jsonb_build_object(
                'status', 'APPROVED',
                'approved_by', p_admin,
                'approved_at', v_at,
                'comment', p_comment
            )
        ),
        p_admin,
        p_comment,
        v_at
    );
END;
$$ LANGUAGE plpgsql;


-- 지출 반려. 사유는 필수이며 승인 합계에서 제외한다.
CREATE OR REPLACE FUNCTION fn_reject_expenditure(
    p_expenditure_id BIGINT,
    p_admin TEXT,
    p_comment TEXT,
    p_processed_at TIMESTAMPTZ DEFAULT NULL
)
RETURNS VOID AS $$
DECLARE
    v_exp expenditure%ROWTYPE;
    v_at TIMESTAMPTZ := COALESCE(p_processed_at, now());
BEGIN
    PERFORM fn_assert_admin(p_admin);
    PERFORM fn_assert_permission(
        p_admin, 'EXPENDITURE_MANAGE'
    );

    SELECT * INTO v_exp
    FROM expenditure
    WHERE expenditure_id = p_expenditure_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            '존재하지 않는 지출입니다 (%)',
            p_expenditure_id;
    END IF;

    IF v_exp.status <> 'PENDING' THEN
        RAISE EXCEPTION
            '대기 중인 지출만 반려할 수 있습니다 (현재 상태: %)',
            v_exp.status;
    END IF;

    IF p_comment IS NULL OR btrim(p_comment) = '' THEN
        RAISE EXCEPTION
            '반려 사유를 입력해야 합니다';
    END IF;

    IF v_at < v_exp.created_at THEN
        RAISE EXCEPTION
            '처리일시가 지출 등록일시보다 빠를 수 없습니다';
    END IF;

    UPDATE expenditure
    SET status = 'REJECTED',
        approved_by = p_admin,
        approved_at = v_at,
        comment = p_comment
    WHERE expenditure_id = p_expenditure_id;

    PERFORM fn_write_change_log(
        'expenditure',
        p_expenditure_id::text,
        'REJECT',
        jsonb_strip_nulls(
            jsonb_build_object(
                'status', v_exp.status,
                'approved_by', v_exp.approved_by,
                'approved_at', v_exp.approved_at,
                'comment', v_exp.comment
            )
        ),
        jsonb_strip_nulls(
            jsonb_build_object(
                'status', 'REJECTED',
                'approved_by', p_admin,
                'approved_at', v_at,
                'comment', p_comment
            )
        ),
        p_admin,
        p_comment,
        v_at
    );
END;
$$ LANGUAGE plpgsql;
