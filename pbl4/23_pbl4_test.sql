\encoding UTF8
\set ON_ERROR_STOP on
-- 23_pbl4_test.sql : 역할별 접근 제어 검사. 실패하면 예외로 멈춘다.
--   psql -d swknu_db -f pbl4/23_pbl4_test.sql
--   모든 검사는 트랜잭션 안에서 하고 마지막에 ROLLBACK 하므로 데이터가 남지 않는다.
BEGIN;

-- T0 reset_pbl4.sql 이 끝까지 실행됐는지 (권한 부여는 마지막 단계라 중간 실패 시 여기서 걸린다)
DO $$ BEGIN
    IF NOT has_schema_privilege('web_student', 'pbl4', 'USAGE')
       OR to_regprocedure('pbl4.fn_admin_refresh(uuid)') IS NULL
       OR NOT has_function_privilege('web_student', 'pbl4.fn_student_home(uuid)', 'EXECUTE') THEN
        RAISE EXCEPTION 'T0 실패: pbl4/reset_pbl4.sql 이 끝까지 실행되지 않았습니다. 그 출력의 첫 ERROR를 먼저 해결하세요.';
    END IF;
    RAISE NOTICE 'T0 통과: pbl4 함수·권한 준비 완료';
END $$;

CREATE TEMP TABLE t_tok (role_code TEXT PRIMARY KEY, token UUID);
GRANT ALL ON t_tok TO web_guest, web_student, web_professor, web_admin;

DO $$
DECLARE r JSON;
BEGIN
    -- T1 잘못된 비밀번호는 거부, 맞는 비밀번호는 토큰 발급
    r := pbl4.fn_login('admin', 'wrong');
    IF (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T1 실패: 틀린 비밀번호로 로그인됨'; END IF;
    INSERT INTO t_tok SELECT 'ADMIN',     (pbl4.fn_login('admin', 'demo1234')->>'token')::UUID;
    INSERT INTO t_tok SELECT 'STUDENT',   (pbl4.fn_login('202408015', 'demo1234')->>'token')::UUID;
    INSERT INTO t_tok SELECT 'PROFESSOR', (pbl4.fn_login('prof.swe', 'demo1234')->>'token')::UUID;
    IF (SELECT count(token) FROM t_tok) <> 3 THEN RAISE EXCEPTION 'T1 실패: 토큰 발급'; END IF;
    RAISE NOTICE 'T1 통과: 로그인·토큰 발급';
END $$;

-- T2 학생 역할은 pbl3 원본 테이블을 직접 읽을 수 없다
SET ROLE web_student;
DO $$ BEGIN
    PERFORM 1 FROM pbl3.student LIMIT 1;
    RAISE EXCEPTION 'T2 실패: 학생 역할이 pbl3.student를 읽음';
EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'T2 통과: 학생 역할 → pbl3 직접 조회 차단';
END $$;

-- T3 학생 역할은 관리자 함수를 실행할 수 없다 (DB 권한)
DO $$ BEGIN
    PERFORM pbl4.fn_admin_outcome((SELECT token FROM t_tok WHERE role_code = 'ADMIN'));
    RAISE EXCEPTION 'T3 실패: 학생 역할이 관리자 함수 실행';
EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'T3 통과: 학생 역할 → 관리자 함수 실행 차단';
END $$;

-- T4 학생 화면은 본인 데이터만 (토큰으로 학번이 정해짐)
DO $$ DECLARE r JSON; BEGIN
    r := pbl4.fn_student_home((SELECT token FROM t_tok WHERE role_code = 'STUDENT'));
    IF r->'info'->>'no' <> '202408015' THEN RAISE EXCEPTION 'T4 실패: %', r->'info'->>'no'; END IF;
    RAISE NOTICE 'T4 통과: 학생 화면 = 토큰 주인(202408015)';
END $$;

-- T5 다른 역할의 토큰으로는 학생 함수가 거부된다
DO $$ BEGIN
    PERFORM pbl4.fn_student_home((SELECT token FROM t_tok WHERE role_code = 'ADMIN'));
    RAISE EXCEPTION 'T5 실패';
EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'T5 통과: 관리자 토큰 → 학생 함수 거부';
END $$;

-- T6 신청: 중복 신청 거부, 취소 후 재신청 가능
DO $$ DECLARE t UUID := (SELECT token FROM t_tok WHERE role_code = 'STUDENT'); sid INT; r JSON; BEGIN
    sid := (pbl4.fn_student_home(t)->'upcoming'->0->>'sid')::INT;
    r := pbl4.fn_student_apply(t, sid);
    IF NOT (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T6 실패: 첫 신청 %', r->>'msg'; END IF;
    r := pbl4.fn_student_apply(t, sid);
    IF (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T6 실패: 중복 신청 허용'; END IF;
    r := pbl4.fn_student_cancel(t, sid);
    r := pbl4.fn_student_apply(t, sid);
    IF NOT (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T6 실패: 재신청 %', r->>'msg'; END IF;
    RAISE NOTICE 'T6 통과: 신청·중복 거부·취소·재신청';
END $$;
RESET ROLE;

-- T7 교수는 예산 현황만 볼 수 있고, 관리자 함수(학생 조회 등)는 거부된다
SET ROLE web_professor;
DO $$ DECLARE t UUID := (SELECT token FROM t_tok WHERE role_code = 'PROFESSOR'); r JSON; BEGIN
    r := pbl4.fn_prof_budget(t);
    IF (r->'total'->>'alloc')::BIGINT <= 0 THEN RAISE EXCEPTION 'T7 실패: 배정 예산 없음'; END IF;
    IF (r->'total'->>'used')::BIGINT
         <> (r->'total'->>'alloc')::BIGINT - (r->'total'->>'remain')::BIGINT THEN
        RAISE EXCEPTION 'T7 실패: 배정-집행=잔액 불일치';
    END IF;
    RAISE NOTICE 'T7 통과: 교수 내 예산 (배정 % · 집행 % · 잔액 %)',
        r->'total'->>'alloc', r->'total'->>'used', r->'total'->>'remain';
END $$;
DO $$ BEGIN
    PERFORM pbl4.fn_admin_student((SELECT token FROM t_tok WHERE role_code = 'ADMIN'), '202408015');
    RAISE EXCEPTION 'T7 실패: 교수 역할이 관리자 학생 조회 실행';
EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'T7 통과: 교수 → 관리자 학생 조회 함수 차단';
END $$;
RESET ROLE;

-- T7b 관리자는 프로그램을 등록할 수 있고 pbl3.program 에 반영된다
DO $$ DECLARE t UUID := (SELECT token FROM t_tok WHERE role_code = 'ADMIN'); r JSON; n0 INT; BEGIN
    SELECT count(*) INTO n0 FROM pbl3.program;
    r := pbl4.fn_admin_create_program(t, '테스트 등록 특강', 'LECTURE', 40, 'SW중심대학사업단');
    IF NOT (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7b 실패: %', r->>'msg'; END IF;
    IF (SELECT count(*) FROM pbl3.program) <> n0 + 1 THEN RAISE EXCEPTION 'T7b 실패: program 미반영'; END IF;
    r := pbl4.fn_admin_create_program(t, '  ', 'LECTURE', 40, NULL);
    IF (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7b 실패: 빈 이름 허용'; END IF;
    RAISE NOTICE 'T7b 통과: 관리자 프로그램 등록·검증';
END $$;

-- T7c 지출 등록 → 승인 시 세목 집행액이 늘고, 전임교원은 지출교수가 필수
DO $$ DECLARE t UUID := (SELECT token FROM t_tok WHERE role_code = 'ADMIN'); r JSON;
      used0 BIGINT; used1 BIGINT; pid INT; aid INT; BEGIN
    aid := (SELECT account_id FROM pbl4.app_account WHERE login_id = 'prof.swe');
    used0 := pbl4._item_used('MATERIAL', 2026);
    r := pbl4.fn_admin_expense_create(t, current_date, '전임교원', 'MATERIAL', NULL, 500000, '지출교수 없음');
    IF (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7c 실패: 전임교원 지출교수 없이 허용'; END IF;
    r := pbl4.fn_admin_expense_create(t, current_date, '전임교원', 'MATERIAL', aid, 500000, '테스트 교구');
    IF NOT (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7c 실패: 등록 %', r->>'msg'; END IF;
    pid := (SELECT max(request_id) FROM pbl4.expense_request);
    IF pbl4._item_used('MATERIAL', 2026) <> used0 THEN RAISE EXCEPTION 'T7c 실패: 승인 전 집행 반영됨'; END IF;
    r := pbl4.fn_admin_expense_decide(t, pid, TRUE, '확인');
    IF NOT (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7c 실패: 승인 %', r->>'msg'; END IF;
    IF pbl4._item_used('MATERIAL', 2026) <> used0 + 500000 THEN RAISE EXCEPTION 'T7c 실패: 승인 후 집행 미반영'; END IF;
    r := pbl4.fn_admin_expense_decide(t, pid, FALSE, '중복');
    IF (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7c 실패: 이미 처리된 지출 재처리 허용'; END IF;
    RAISE NOTICE 'T7c 통과: 지출 등록·승인·집행 반영 (% → %)', used0, used0 + 500000;
END $$;

-- T7d 이메일 수정(바로 반영) + 형식 검증 + 변경 내역 기록
DO $$ DECLARE ts UUID := (SELECT token FROM t_tok WHERE role_code = 'STUDENT'); r JSON; BEGIN
    r := pbl4.fn_student_profile_update(ts, '나쁜이메일');
    IF (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7d 실패: 잘못된 이메일 허용'; END IF;
    r := pbl4.fn_student_profile_update(ts, (SELECT email FROM pbl4.student_contact WHERE student_no='P3202408015'));
    IF (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7d 실패: 동일 이메일 허용'; END IF;
    r := pbl4.fn_student_profile_update(ts, 'new.addr@swknu.ac.kr');
    IF NOT (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7d 실패: 수정 %', r->>'msg'; END IF;
    IF (SELECT email FROM pbl4.student_contact WHERE student_no = 'P3202408015') <> 'new.addr@swknu.ac.kr' THEN
        RAISE EXCEPTION 'T7d 실패: 이메일 미반영'; END IF;
    IF NOT EXISTS (SELECT 1 FROM pbl3.student_info_change_request c
                    WHERE c.student_no = 'P3202408015' AND c.field_name = 'email' AND c.status = 'APPROVED'
                      AND c.new_value = 'new.addr@swknu.ac.kr') THEN
        RAISE EXCEPTION 'T7d 실패: 변경 내역 미기록'; END IF;
    RAISE NOTICE 'T7d 통과: 이메일 수정·형식검증·반영·내역기록';
END $$;

-- T7f 비밀번호 변경: 현재 비밀번호 확인·길이·일치 검사 후 바로 반영
DO $$ DECLARE ts UUID := (SELECT token FROM t_tok WHERE role_code = 'STUDENT'); r JSON; BEGIN
    r := pbl4.fn_student_password_change(ts, 'wrong', 'newpass123', 'newpass123');
    IF (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7f 실패: 틀린 현재 비밀번호 허용'; END IF;
    r := pbl4.fn_student_password_change(ts, 'demo1234', 'short', 'short');
    IF (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7f 실패: 짧은 비밀번호 허용'; END IF;
    r := pbl4.fn_student_password_change(ts, 'demo1234', 'newpass123', 'different');
    IF (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7f 실패: 불일치 허용'; END IF;
    r := pbl4.fn_student_password_change(ts, 'demo1234', 'newpass123', 'newpass123');
    IF NOT (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7f 실패: 변경 %', r->>'msg'; END IF;
    IF NOT (pbl4.fn_login('202408015', 'newpass123')->>'ok')::BOOLEAN THEN
        RAISE EXCEPTION 'T7f 실패: 새 비밀번호로 로그인 불가'; END IF;
    IF (pbl4.fn_login('202408015', 'demo1234')->>'ok')::BOOLEAN THEN
        RAISE EXCEPTION 'T7f 실패: 옛 비밀번호가 여전히 유효'; END IF;
    RAISE NOTICE 'T7f 통과: 비밀번호 변경·검증·로그인 반영';
END $$;

-- T7e 만족도 설문 제출 → survey_response 생성, 중복 제출 거부, web 행 추적
DO $$ DECLARE t UUID := (SELECT token FROM t_tok WHERE role_code = 'STUDENT'); r JSON; sid INT; sc JSONB; BEGIN
    sid := (pbl4.fn_student_surveys(t)->'pending'->0->>'sid')::INT;
    SELECT jsonb_object_agg(question_id::TEXT, 4) INTO sc
      FROM pbl3.survey_question q JOIN pbl3.survey sv USING (survey_id)
     WHERE sv.session_id = sid AND q.question_type = 'SCALE';
    r := pbl4.fn_student_survey_submit(t, sid, sc, '좋았습니다');
    IF NOT (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7e 실패: 제출 %', r->>'msg'; END IF;
    r := pbl4.fn_student_survey_submit(t, sid, sc, '다시');
    IF (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T7e 실패: 중복 제출 허용'; END IF;
    IF (SELECT count(*) FROM pbl4.web_pbl3_row WHERE kind = 'survey') < 1 THEN
        RAISE EXCEPTION 'T7e 실패: web 행 미추적'; END IF;
    RAISE NOTICE 'T7e 통과: 설문 제출·중복 거부·추적';
END $$;

-- T7g 관리자 프로그램 성과: 프로그램마다 1·2·최종 3단계, 판정(유지/검토)이 delta와 일치한다
DO $$ DECLARE t UUID := (SELECT token FROM t_tok WHERE role_code = 'ADMIN');
       r JSON; p JSON; keep INT := 0; review INT := 0; d NUMERIC; v TEXT; BEGIN
    r := pbl4.fn_admin_outcome(t);
    IF json_array_length(r->'programs') < 1 THEN RAISE EXCEPTION 'T7g 실패: 성과 프로그램이 없음'; END IF;
    FOR p IN SELECT value FROM json_array_elements(r->'programs') LOOP
        IF json_array_length(p->'stages') <> 3 THEN
            RAISE EXCEPTION 'T7g 실패: % 단계 수 %', p->>'name', json_array_length(p->'stages');
        END IF;
        d := (p->>'delta')::NUMERIC; v := p->>'verdict';
        IF d >= 4 AND v <> '유지' THEN RAISE EXCEPTION 'T7g 실패: delta=% 인데 판정=%', d, v; END IF;
        IF d < 4  AND v <> '검토' THEN RAISE EXCEPTION 'T7g 실패: delta=% 인데 판정=%', d, v; END IF;
        IF v = '유지' THEN keep := keep + 1; ELSE review := review + 1; END IF;
    END LOOP;
    IF keep = 0 OR review = 0 THEN
        RAISE EXCEPTION 'T7g 실패: 유지·검토 사례가 모두 있어야 함 (유지 % · 검토 %)', keep, review;
    END IF;
    RAISE NOTICE 'T7g 통과: 프로그램 성과 (유지 % · 검토 % · 단계별 평균·표준편차)', keep, review;
END $$;

-- T8 정원 초과 신청은 DB가 막는다 (정원을 현재 신청 인원으로 임시 축소)
DO $$ DECLARE t UUID := (SELECT token FROM t_tok WHERE role_code = 'STUDENT'); sid INT; r JSON; BEGIN
    sid := (pbl4.fn_student_home(t)->'upcoming'->1->>'sid')::INT;
    UPDATE pbl3.program SET capacity = GREATEST(1, (SELECT count(*) FROM pbl4.session_registration
                                                     WHERE session_id = sid AND status = 'REGISTERED'))
     WHERE program_id = (SELECT program_id FROM pbl3.program_session WHERE session_id = sid);
    r := pbl4.fn_student_apply(t, sid);
    IF (r->>'ok')::BOOLEAN THEN RAISE EXCEPTION 'T8 실패: 정원 초과 신청 허용'; END IF;
    RAISE NOTICE 'T8 통과: 정원 초과 거부 (%)', r->>'msg';
END $$;

-- T9 로그아웃한 토큰은 다시 쓸 수 없다
DO $$ DECLARE t UUID := (SELECT token FROM t_tok WHERE role_code = 'ADMIN'); BEGIN
    PERFORM pbl4.fn_logout(t);
    PERFORM pbl4.fn_admin_overview(t);
    RAISE EXCEPTION 'T9 실패';
EXCEPTION WHEN invalid_authorization_specification THEN RAISE NOTICE 'T9 통과: 로그아웃 토큰 거부';
END $$;

-- T10 웹 신청은 pbl3 원본을 건드리지 않는다 (예정 회차 참여 기록 0건 = 13_pbl3_verify 조건)
DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM pbl3.program_participant pp JOIN pbl3.program_session ps USING (session_id)
                WHERE ps.session_status = 'SCHEDULED') THEN
        RAISE EXCEPTION 'T10 실패: 예정 회차에 pbl3 참여 기록이 있음';
    END IF;
    RAISE NOTICE 'T10 통과: 신청은 pbl4.session_registration 에만 기록';
END $$;

\echo '===== pbl4 접근 제어 검사 T0~T10 모두 통과 (T7d·T7e·T7f·T7g 포함) (ROLLBACK) ====='
ROLLBACK;
