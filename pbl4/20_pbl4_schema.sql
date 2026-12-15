\encoding UTF8
\set ON_ERROR_STOP on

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

DO $$
DECLARE
    r TEXT;
    is_super BOOLEAN := (SELECT rolsuper FROM pg_roles WHERE rolname = current_user);
BEGIN
    FOREACH r IN ARRAY ARRAY['web_guest', 'web_student', 'web_professor', 'web_admin', 'web_app'] LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            BEGIN
                IF r = 'web_app' THEN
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

CREATE TABLE pbl4.session_registration (
    session_id     INT          NOT NULL,
    student_no     VARCHAR(20)  NOT NULL,
    status         VARCHAR(10)  NOT NULL DEFAULT 'REGISTERED',
    registered_at  TIMESTAMPTZ  NOT NULL DEFAULT now(),
    cancelled_at   TIMESTAMPTZ,
    CONSTRAINT pk_session_registration PRIMARY KEY (session_id, student_no),
    CONSTRAINT ck_session_registration_status CHECK (status IN ('REGISTERED', 'CANCELLED')),
    CONSTRAINT ck_session_registration_cancel CHECK ((status = 'CANCELLED') = (cancelled_at IS NOT NULL)),
    CONSTRAINT fk_session_registration_session FOREIGN KEY (session_id) REFERENCES pbl3.program_session (session_id),
    CONSTRAINT fk_session_registration_student FOREIGN KEY (student_no) REFERENCES pbl3.student (student_no)
);
COMMENT ON TABLE pbl4.session_registration IS '예정 회차 신청. 정원·대상·중복은 pbl4.fn_student_apply 가 확인';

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

CREATE TABLE pbl4.prof_budget (
    account_id       INT       NOT NULL,
    fiscal_year      SMALLINT  NOT NULL,
    allocated_amount BIGINT    NOT NULL,
    CONSTRAINT pk_prof_budget PRIMARY KEY (account_id, fiscal_year),
    CONSTRAINT ck_prof_budget_amount CHECK (allocated_amount >= 0),
    CONSTRAINT fk_prof_budget_account FOREIGN KEY (account_id) REFERENCES pbl4.app_account (account_id) ON DELETE CASCADE
);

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
    CONSTRAINT ck_expense_prof CHECK ((subject_type = '전임교원') = (prof_account_id IS NOT NULL)),
    CONSTRAINT fk_expense_item FOREIGN KEY (item_code) REFERENCES pbl3.budget_item (item_code),
    CONSTRAINT fk_expense_prof FOREIGN KEY (prof_account_id) REFERENCES pbl4.app_account (account_id),
    CONSTRAINT fk_expense_requester FOREIGN KEY (requested_by) REFERENCES pbl4.app_account (account_id)
);
COMMENT ON TABLE pbl4.expense_request IS '지출 신청·승인 워크플로. 세목 한도 확인은 pbl4.fn_admin_expense_*';

CREATE TABLE pbl4.program_registration (
    program_id     INT          NOT NULL,
    registered_by  INT          NOT NULL,
    registered_at  TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT pk_program_registration PRIMARY KEY (program_id),
    CONSTRAINT fk_program_registration_program FOREIGN KEY (program_id) REFERENCES pbl3.program (program_id) ON DELETE CASCADE,
    CONSTRAINT fk_program_registration_account FOREIGN KEY (registered_by) REFERENCES pbl4.app_account (account_id)
);

CREATE TABLE pbl4.student_contact (
    student_no    VARCHAR(20)  NOT NULL,
    email         VARCHAR(100),
    phone_number  VARCHAR(20),
    CONSTRAINT pk_student_contact PRIMARY KEY (student_no),
    CONSTRAINT fk_student_contact_student FOREIGN KEY (student_no) REFERENCES pbl3.student (student_no) ON DELETE CASCADE
);

CREATE TABLE pbl4.web_pbl3_row (
    kind    VARCHAR(10)  NOT NULL,   -- 'survey' | 'change'
    row_id  BIGINT       NOT NULL,
    CONSTRAINT pk_web_pbl3_row PRIMARY KEY (kind, row_id),
    CONSTRAINT ck_web_pbl3_row_kind CHECK (kind IN ('survey', 'change'))
);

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
