\encoding UTF8
\set ON_ERROR_STOP on
-- 20_pbl4_schema.sql : PBL4 웹 서비스용 스키마 (계정·세션·역할·공지·TOPCIT·로그)
--   pbl3 데이터를 그대로 쓰고, 웹이 필요한 것만 pbl4 스키마에 추가한다.
--   pbl3 테이블은 읽기만 한다. 예정 회차 신청은 pbl4.session_registration 에 따로 쌓는다
--   (pbl3 검증 규칙상 예정 회차에는 참여 기록이 없어야 하고, 2번 모델의 예측 대상이기 때문).
--   회차가 끝나면 출석 처리와 함께 pbl3.program_participant 로 옮기는 것이 운영 흐름이다.
--
-- 접근 제어 원칙
--   1) 웹 계정 역할은 STUDENT / PROFESSOR / ADMIN 세 가지.
--   2) DB 역할 web_guest / web_student / web_professor / web_admin 을 두고,
--      웹 서버는 요청마다 SET ROLE 로 해당 역할로 내려가서 실행한다.
--   3) 웹 역할들은 pbl3 스키마에 직접 접근 권한이 없다.
--      화면 데이터는 pbl4 함수(SECURITY DEFINER)로만 받는다.
--   4) 모든 함수는 로그인 때 DB가 발급한 세션 토큰을 확인한다.
--      (토큰의 역할이 함수가 요구하는 역할과 다르면 거부)

-- 사전 점검: pbl4 함수가 쓰는 pbl3 객체가 모두 있어야 한다 (없으면 중간에 실패해 권한 부여까지 못 감)
DO $$
DECLARE
    need TEXT[][] := ARRAY[
        ['pbl3.student',                   'pbl3/reset_pbl3.sql'],
        ['pbl3.mv_candidate',              'pbl3/12_pbl3_views.sql'],
        ['pbl3.v_session_overview',        'pbl3/12_pbl3_views.sql'],
        ['pbl3.v_program_cost',            'pbl3/12_pbl3_views.sql'],
        ['pbl3.v_survey_insight_category', 'pbl3/14_pbl3_survey_insight.sql'],
        ['pbl3.v_p2_recommendation',       'pbl3/15_pbl3_participation.sql'],
        ['pbl3.p2_session_factor',         'pbl3/15_pbl3_participation.sql'],
        ['pbl3.p2_model_run',              'pbl3/15_pbl3_participation.sql'],
        ['pbl3.v_student_term_activity',   'pbl3/16_pbl3_student_activity.sql']];
    missing TEXT := '';
    i INT;
BEGIN
    FOR i IN 1 .. array_length(need, 1) LOOP
        IF to_regclass(need[i][1]) IS NULL THEN
            missing := missing || format(E'\n  - %s  →  psql -d %s -f %s', need[i][1], current_database(), need[i][2]);
        END IF;
    END LOOP;
    IF to_regprocedure('pbl3.fn_survey_summary(jsonb, text)') IS NULL THEN
        missing := missing || format(E'\n  - pbl3.fn_survey_summary  →  psql -d %s -f pbl3/14_pbl3_survey_insight.sql', current_database());
    END IF;
    IF missing <> '' THEN
        RAISE EXCEPTION 'pbl3 준비가 덜 됐습니다. 아래를 먼저 실행하세요 (git pull 로 main 최신화 후 reset_pbl3.sql 을 다시 돌려도 됨):%', missing;
    END IF;
END $$;

DROP SCHEMA IF EXISTS pbl4 CASCADE;
CREATE SCHEMA pbl4;
COMMENT ON SCHEMA pbl4 IS 'PBL4 웹 서비스: 계정, 세션, 공지, TOPCIT, 접근 로그';

-- ---------------------------------------------------------------------------
-- DB 역할 (클러스터 단위라 이미 있으면 그대로 둔다)
--   superuser가 아닌 계정(Render 등 관리형 DB)에서도 돌도록 만든다.
--   PostgreSQL 16부터는 CREATEROLE 계정이 만든 역할이라도 SET ROLE 권한은 따로 줘야 하므로,
--   이 스크립트를 실행하는 계정(= 웹이 접속하는 계정)에 SET 권한만 준다 (INHERIT FALSE: 평소에는 권한을 물려받지 않음).
-- ---------------------------------------------------------------------------
DO $$
DECLARE
    r TEXT;
    is_super BOOLEAN := (SELECT rolsuper FROM pg_roles WHERE rolname = current_user);
BEGIN
    FOREACH r IN ARRAY ARRAY['web_guest', 'web_student', 'web_professor', 'web_admin', 'web_app'] LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            BEGIN
                IF r = 'web_app' THEN
                    -- 웹 전용 접속 계정 (선택). 비밀번호가 없어 그대로는 로그인할 수 없다.
                    -- 쓰려면: ALTER ROLE web_app PASSWORD '...';
                    CREATE ROLE web_app LOGIN NOINHERIT;
                ELSE
                    EXECUTE format('CREATE ROLE %I NOLOGIN', r);
                END IF;
            EXCEPTION WHEN insufficient_privilege THEN
                RAISE EXCEPTION '현재 계정(%)은 역할을 만들 수 없습니다. CREATEROLE 권한이 있는 계정으로 실행하세요.', current_user;
            END;
        END IF;
        IF r <> 'web_app' AND NOT is_super THEN
            IF current_setting('server_version_num')::INT >= 160000 THEN
                EXECUTE format('GRANT %I TO %I WITH SET TRUE, INHERIT FALSE', r, current_user);
            ELSE
                EXECUTE format('GRANT %I TO %I', r, current_user);
            END IF;
        END IF;
    END LOOP;
END $$;
GRANT web_guest, web_student, web_professor, web_admin TO web_app;

-- ---------------------------------------------------------------------------
-- 계정
-- ---------------------------------------------------------------------------
CREATE TABLE pbl4.app_account (
    account_id     INT          GENERATED ALWAYS AS IDENTITY,
    login_id       VARCHAR(30)  NOT NULL,
    pw_salt        CHAR(32)     NOT NULL,
    pw_hash        CHAR(64)     NOT NULL,
    role_code      VARCHAR(10)  NOT NULL,
    display_name   VARCHAR(40)  NOT NULL,
    student_no     VARCHAR(20),
    dept_code      VARCHAR(10),
    is_active      BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),
    last_login_at  TIMESTAMPTZ,

    CONSTRAINT pk_app_account PRIMARY KEY (account_id),
    CONSTRAINT uq_app_account_login UNIQUE (login_id),
    CONSTRAINT uq_app_account_student UNIQUE (student_no),
    CONSTRAINT ck_app_account_role CHECK (role_code IN ('STUDENT', 'PROFESSOR', 'ADMIN')),
    -- 학생 계정은 학번이 꼭 있고, 교수 계정은 소속 학과가 꼭 있다. 관리자는 둘 다 없다.
    CONSTRAINT ck_app_account_role_link CHECK (
        (role_code = 'STUDENT'   AND student_no IS NOT NULL AND dept_code IS NULL) OR
        (role_code = 'PROFESSOR' AND student_no IS NULL AND dept_code IS NOT NULL) OR
        (role_code = 'ADMIN'     AND student_no IS NULL AND dept_code IS NULL)),
    CONSTRAINT fk_app_account_student FOREIGN KEY (student_no) REFERENCES pbl3.student (student_no),
    CONSTRAINT fk_app_account_dept FOREIGN KEY (dept_code) REFERENCES pbl3.department (dept_code)
);
COMMENT ON TABLE pbl4.app_account IS '웹 로그인 계정 (학생·교수·관리자)';
COMMENT ON COLUMN pbl4.app_account.pw_hash IS 'sha256(salt || 비밀번호) 16진수. 시연용이며 실제 운영은 pgcrypto bcrypt 권장';

CREATE TABLE pbl4.web_session (
    token        UUID         NOT NULL DEFAULT gen_random_uuid(),
    account_id   INT          NOT NULL,
    created_at   TIMESTAMPTZ  NOT NULL DEFAULT now(),
    expires_at   TIMESTAMPTZ  NOT NULL DEFAULT now() + INTERVAL '2 hours',
    revoked_at   TIMESTAMPTZ,

    CONSTRAINT pk_web_session PRIMARY KEY (token),
    CONSTRAINT fk_web_session_account FOREIGN KEY (account_id) REFERENCES pbl4.app_account (account_id) ON DELETE CASCADE,
    CONSTRAINT ck_web_session_expiry CHECK (expires_at > created_at)
);
COMMENT ON TABLE pbl4.web_session IS '로그인 세션. 토큰은 DB가 발급하고 매 요청마다 DB가 확인한다';

CREATE TABLE pbl4.login_log (
    log_id       BIGINT       GENERATED ALWAYS AS IDENTITY,
    login_id     VARCHAR(30)  NOT NULL,
    account_id   INT,
    success      BOOLEAN      NOT NULL,
    reason       VARCHAR(30),
    logged_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT pk_login_log PRIMARY KEY (log_id),
    CONSTRAINT fk_login_log_account FOREIGN KEY (account_id) REFERENCES pbl4.app_account (account_id) ON DELETE SET NULL
);
CREATE INDEX ix_login_log_recent ON pbl4.login_log (login_id, logged_at DESC);

CREATE TABLE pbl4.activity_log (
    log_id       BIGINT       GENERATED ALWAYS AS IDENTITY,
    account_id   INT          NOT NULL,
    action       VARCHAR(30)  NOT NULL,
    target       VARCHAR(100),
    detail       VARCHAR(200),
    logged_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT pk_activity_log PRIMARY KEY (log_id),
    CONSTRAINT fk_activity_log_account FOREIGN KEY (account_id) REFERENCES pbl4.app_account (account_id) ON DELETE CASCADE
);
COMMENT ON TABLE pbl4.activity_log IS '웹에서 일어난 변경(신청·취소·분석 갱신)과 거부된 접근 기록';

-- ---------------------------------------------------------------------------
-- 예정 회차 신청 (웹에서 신청·취소)
-- ---------------------------------------------------------------------------
CREATE TABLE pbl4.session_registration (
    session_id     INT          NOT NULL,
    student_no     VARCHAR(20)  NOT NULL,
    status         VARCHAR(10)  NOT NULL DEFAULT 'REGISTERED',
    registered_at  TIMESTAMPTZ  NOT NULL DEFAULT now(),
    cancelled_at   TIMESTAMPTZ,
    CONSTRAINT pk_session_registration PRIMARY KEY (session_id, student_no),
    CONSTRAINT ck_session_registration_status CHECK (status IN ('REGISTERED', 'CANCELLED')),
    -- 취소 시각은 취소 상태일 때만 있다
    CONSTRAINT ck_session_registration_cancel CHECK ((status = 'CANCELLED') = (cancelled_at IS NOT NULL)),
    CONSTRAINT fk_session_registration_session FOREIGN KEY (session_id) REFERENCES pbl3.program_session (session_id),
    CONSTRAINT fk_session_registration_student FOREIGN KEY (student_no) REFERENCES pbl3.student (student_no)
);
COMMENT ON TABLE pbl4.session_registration IS '예정 회차 신청. 정원·대상·중복은 pbl4.fn_student_apply 가 확인';

-- ---------------------------------------------------------------------------
-- 예산 관리 (pbl3에는 집행 내역만 있어, 편성·한도·지출 워크플로를 pbl4에 둔다)
--   흐름: 관리자가 세목별 최초 예산·지출 한도를 확정 → 지출을 등록(지출교수 포함) →
--         시스템이 세목 한도와 기존 승인액을 확인 → 관리자가 승인/반려.
-- ---------------------------------------------------------------------------
-- 세목별 편성 예산 (최초 예산 + 지출 한도). 관리자가 입력·확정한다.
CREATE TABLE pbl4.budget_plan (
    fiscal_year    SMALLINT     NOT NULL,
    item_code      VARCHAR(20)  NOT NULL,
    initial_amount BIGINT       NOT NULL,   -- 최초 예산
    limit_amount   BIGINT       NOT NULL,   -- 지출 한도
    confirmed      BOOLEAN      NOT NULL DEFAULT FALSE,
    confirmed_at   TIMESTAMPTZ,
    CONSTRAINT pk_budget_plan PRIMARY KEY (fiscal_year, item_code),
    CONSTRAINT ck_budget_plan_amount CHECK (initial_amount >= 0 AND limit_amount >= 0),
    CONSTRAINT fk_budget_plan_item FOREIGN KEY (item_code) REFERENCES pbl3.budget_item (item_code)
);
COMMENT ON TABLE pbl4.budget_plan IS '세목별 편성 예산·지출 한도(관리자 확정). 집행은 pbl3.expenditure + pbl4.expense_request';

-- 교수별 배정 예산 (교수 화면의 내 예산/잔액용). 집행은 그 교수 앞으로 승인된 지출.
CREATE TABLE pbl4.prof_budget (
    account_id       INT       NOT NULL,
    fiscal_year      SMALLINT  NOT NULL,
    allocated_amount BIGINT    NOT NULL,
    CONSTRAINT pk_prof_budget PRIMARY KEY (account_id, fiscal_year),
    CONSTRAINT ck_prof_budget_amount CHECK (allocated_amount >= 0),
    CONSTRAINT fk_prof_budget_account FOREIGN KEY (account_id) REFERENCES pbl4.app_account (account_id) ON DELETE CASCADE
);

-- 지출 신청·승인 (지출일자, 주체 구분, 세목, 지출교수, 금액). pbl3.expenditure는 건드리지 않는다.
CREATE TABLE pbl4.expense_request (
    request_id      INT          GENERATED ALWAYS AS IDENTITY,
    fiscal_year     SMALLINT     NOT NULL,
    expense_date    DATE         NOT NULL,
    subject_type    VARCHAR(10)  NOT NULL,            -- 주체 구분
    item_code       VARCHAR(20)  NOT NULL,            -- 세목
    prof_account_id INT,                              -- 지출교수 (전임교원일 때)
    amount          BIGINT       NOT NULL,
    description     VARCHAR(200),
    status          VARCHAR(10)  NOT NULL DEFAULT 'REQUESTED',
    requested_by    INT          NOT NULL,
    requested_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),
    reviewed_by     INT,
    reviewed_at     TIMESTAMPTZ,
    review_note     VARCHAR(200),
    CONSTRAINT pk_expense_request PRIMARY KEY (request_id),
    CONSTRAINT ck_expense_subject CHECK (subject_type IN ('전임교원', '사업단', '외부기관')),
    CONSTRAINT ck_expense_status CHECK (status IN ('REQUESTED', 'APPROVED', 'REJECTED')),
    CONSTRAINT ck_expense_amount CHECK (amount > 0),
    -- 전임교원 주체이면 지출교수가 꼭 있어야 한다
    CONSTRAINT ck_expense_prof CHECK ((subject_type = '전임교원') = (prof_account_id IS NOT NULL)),
    CONSTRAINT fk_expense_item FOREIGN KEY (item_code) REFERENCES pbl3.budget_item (item_code),
    CONSTRAINT fk_expense_prof FOREIGN KEY (prof_account_id) REFERENCES pbl4.app_account (account_id),
    CONSTRAINT fk_expense_requester FOREIGN KEY (requested_by) REFERENCES pbl4.app_account (account_id)
);
COMMENT ON TABLE pbl4.expense_request IS '지출 신청·승인 워크플로. 세목 한도 확인은 pbl4.fn_admin_expense_*';

-- ---------------------------------------------------------------------------
-- 프로그램 등록 (관리자가 웹에서 등록한 프로그램을 표시하기 위해 기록)
--   프로그램 자체는 pbl3.program 에 들어가고, 여기에는 등록 시각·등록자만 남긴다.
-- ---------------------------------------------------------------------------
CREATE TABLE pbl4.program_registration (
    program_id     INT          NOT NULL,
    registered_by  INT          NOT NULL,
    registered_at  TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT pk_program_registration PRIMARY KEY (program_id),
    CONSTRAINT fk_program_registration_program FOREIGN KEY (program_id) REFERENCES pbl3.program (program_id) ON DELETE CASCADE,
    CONSTRAINT fk_program_registration_account FOREIGN KEY (registered_by) REFERENCES pbl4.app_account (account_id)
);

-- ---------------------------------------------------------------------------
-- 학생 연락처 (pbl3.student 에는 이메일·전화가 없어 pbl4 에 둔다. 회원정보 수정 대상)
--   정규화·결합 시 pbl3.student(또는 public.student)의 email·phone_number 컬럼으로 합친다.
-- ---------------------------------------------------------------------------
CREATE TABLE pbl4.student_contact (
    student_no    VARCHAR(20)  NOT NULL,
    email         VARCHAR(100),
    phone_number  VARCHAR(20),
    CONSTRAINT pk_student_contact PRIMARY KEY (student_no),
    CONSTRAINT fk_student_contact_student FOREIGN KEY (student_no) REFERENCES pbl3.student (student_no) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------------
-- 웹이 pbl3 테이블(설문 응답·회원정보 변경요청)에 넣은 행을 추적
--   회원정보 수정·만족도 설문은 기존 pbl3 테이블(student_info_change_request, survey_response)을
--   그대로 쓴다(그 테이블을 실제로 활용함을 보이기 위함). reset_pbl4 가 이 추적 기록으로
--   웹이 넣은 pbl3 행만 지워 데모를 처음 상태로 되돌린다.
-- ---------------------------------------------------------------------------
CREATE TABLE pbl4.web_pbl3_row (
    kind    VARCHAR(10)  NOT NULL,   -- 'survey' | 'change'
    row_id  BIGINT       NOT NULL,
    CONSTRAINT pk_web_pbl3_row PRIMARY KEY (kind, row_id),
    CONSTRAINT ck_web_pbl3_row_kind CHECK (kind IN ('survey', 'change'))
);

-- ---------------------------------------------------------------------------
-- 공지사항
-- ---------------------------------------------------------------------------
CREATE TABLE pbl4.notice (
    notice_id    INT          GENERATED ALWAYS AS IDENTITY,
    category     VARCHAR(10)  NOT NULL,
    title        VARCHAR(150) NOT NULL,
    body         TEXT,
    posted_on    DATE         NOT NULL,
    session_id   INT,
    is_closed    BOOLEAN      NOT NULL DEFAULT FALSE,
    CONSTRAINT pk_notice PRIMARY KEY (notice_id),
    CONSTRAINT ck_notice_category CHECK (category IN ('공지', '안내', '모집', '홍보', '마감')),
    CONSTRAINT fk_notice_session FOREIGN KEY (session_id) REFERENCES pbl3.program_session (session_id)
);

-- ---------------------------------------------------------------------------
-- TOPCIT (미션2 public.topcit_* 구조를 따름)
--   pbl3에는 TOPCIT이 없어 화면 표시용으로만 생성한다.
--   프로그램 참여와 점수 사이에 일부러 관계를 넣지 않았다 (인과 가정이 약해 PBL3에서 제외한 것과 같은 이유).
-- ---------------------------------------------------------------------------
CREATE TABLE pbl4.topcit_exam_round (
    round_id     INT          GENERATED ALWAYS AS IDENTITY,
    round_name   VARCHAR(30)  NOT NULL,
    exam_date    DATE         NOT NULL,
    CONSTRAINT pk_topcit_exam_round PRIMARY KEY (round_id),
    CONSTRAINT uq_topcit_exam_round_name UNIQUE (round_name)
);

CREATE TABLE pbl4.topcit_score (
    score_id          BIGINT       GENERATED ALWAYS AS IDENTITY,
    student_no        VARCHAR(20)  NOT NULL,
    round_id          INT          NOT NULL,
    total_score       INT          NOT NULL,
    grade_at_exam     SMALLINT     NOT NULL,
    dept_code_at_exam VARCHAR(10)  NOT NULL,
    CONSTRAINT pk_topcit_score PRIMARY KEY (score_id),
    CONSTRAINT uq_topcit_score_student_round UNIQUE (student_no, round_id),
    CONSTRAINT ck_topcit_score_total CHECK (total_score BETWEEN 0 AND 1000),
    CONSTRAINT ck_topcit_score_grade CHECK (grade_at_exam BETWEEN 1 AND 4),
    CONSTRAINT fk_topcit_score_student FOREIGN KEY (student_no) REFERENCES pbl3.student (student_no),
    CONSTRAINT fk_topcit_score_round FOREIGN KEY (round_id) REFERENCES pbl4.topcit_exam_round (round_id),
    CONSTRAINT fk_topcit_score_dept FOREIGN KEY (dept_code_at_exam) REFERENCES pbl3.department (dept_code)
);

-- ---------------------------------------------------------------------------
-- 프로그램 성적 시험 (일정 기간 운영되는 교육형 프로그램의 성과 측정)
--   1차/2차/최종 시험으로 나눠 수강생 성적을 기록한다. 관리자는 단계별 평균·표준편차의
--   변화를 보고 프로그램 유지 여부(유지/검토)를 판단한다.
--   pbl3.program 에는 성적 개념이 없어(만족도·TOPCIT만 존재) pbl4 에 둔다.
--   정규화·결합 시 program 하위의 성과 테이블로 합친다.
-- ---------------------------------------------------------------------------
CREATE TABLE pbl4.program_exam (
    exam_id    INT          GENERATED ALWAYS AS IDENTITY,
    program_id INT          NOT NULL,
    stage      SMALLINT     NOT NULL,              -- 1=1차, 2=2차, 3=최종
    exam_name  VARCHAR(30)  NOT NULL,
    exam_date  DATE         NOT NULL,
    CONSTRAINT pk_program_exam PRIMARY KEY (exam_id),
    CONSTRAINT uq_program_exam_stage UNIQUE (program_id, stage),
    CONSTRAINT ck_program_exam_stage CHECK (stage BETWEEN 1 AND 3),
    CONSTRAINT fk_program_exam_program FOREIGN KEY (program_id) REFERENCES pbl3.program (program_id)
);

CREATE TABLE pbl4.program_exam_score (
    exam_id    INT          NOT NULL,
    student_no VARCHAR(20)  NOT NULL,
    score      NUMERIC(5,1) NOT NULL,              -- 0.0 ~ 100.0
    CONSTRAINT pk_program_exam_score PRIMARY KEY (exam_id, student_no),
    CONSTRAINT ck_program_exam_score CHECK (score BETWEEN 0 AND 100),
    CONSTRAINT fk_program_exam_score_exam FOREIGN KEY (exam_id) REFERENCES pbl4.program_exam (exam_id),
    CONSTRAINT fk_program_exam_score_student FOREIGN KEY (student_no) REFERENCES pbl3.student (student_no)
);
CREATE INDEX ix_program_exam_score_exam ON pbl4.program_exam_score (exam_id);
