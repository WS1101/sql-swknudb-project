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
    PERFORM pbl4.fn_admin_budget((SELECT token FROM t_tok WHERE role_code = 'ADMIN'));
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

-- T7 교수는 소속 학과 학생만 조회
SET ROLE web_professor;
DO $$ DECLARE t UUID := (SELECT token FROM t_tok WHERE role_code = 'PROFESSOR'); r JSON; BEGIN
    r := pbl4.fn_prof_student(t, '202408015');           -- 소프트웨어학과
    IF r->>'error' IS NOT NULL THEN RAISE EXCEPTION 'T7 실패: 같은 학과 %', r->>'error'; END IF;
    r := pbl4.fn_prof_student(t, '202401013');           -- 인공지능학과
    IF r->>'error' IS NULL THEN RAISE EXCEPTION 'T7 실패: 다른 학과 학생이 조회됨'; END IF;
    RAISE NOTICE 'T7 통과: 교수 → 다른 학과 학생 조회 거부';
END $$;
RESET ROLE;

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

\echo '===== pbl4 접근 제어 검사 T0~T10 모두 통과 (ROLLBACK) ====='
ROLLBACK;
