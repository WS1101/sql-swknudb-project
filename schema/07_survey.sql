\encoding UTF8
-- 프로그램 만족도
-- 중복 응답 허용. 조회는 학생·조사별 최신 완료 응답만 선택함.

CREATE TABLE survey (
    survey_id     INT GENERATED ALWAYS AS IDENTITY,
    program_id    INT NOT NULL,
    survey_name   VARCHAR(100) NOT NULL,
    start_date    DATE NOT NULL,
    end_date      DATE NOT NULL,
    status        VARCHAR(10) NOT NULL DEFAULT 'DRAFT',
    CONSTRAINT pk_survey PRIMARY KEY (survey_id),
    CONSTRAINT ck_survey_period CHECK (end_date >= start_date),
    CONSTRAINT ck_survey_status CHECK (status IN ('DRAFT', 'OPEN', 'CLOSED')),
    CONSTRAINT fk_survey_program FOREIGN KEY (program_id) REFERENCES program (program_id),
    CONSTRAINT uq_survey_program_name UNIQUE (program_id, survey_name)
);

CREATE TABLE survey_question (
    question_id    INT GENERATED ALWAYS AS IDENTITY,
    survey_id      INT NOT NULL,
    category_code  VARCHAR(20) NOT NULL,
    display_order  SMALLINT NOT NULL,
    question_text  VARCHAR(200) NOT NULL,
    question_type  VARCHAR(15) NOT NULL,
    scale_max      SMALLINT,
    CONSTRAINT pk_survey_question PRIMARY KEY (question_id),
    CONSTRAINT uq_survey_question_order UNIQUE (survey_id, display_order),
    CONSTRAINT ck_survey_question_display_order CHECK (display_order > 0),
    CONSTRAINT ck_survey_question_text CHECK (btrim(question_text) <> ''),
    CONSTRAINT ck_survey_question_type CHECK (question_type IN ('SCALE', 'TEXT')),
    CONSTRAINT ck_survey_question_scale CHECK (
        (question_type = 'SCALE' AND scale_max IS NOT NULL AND scale_max = 5)
        OR (question_type = 'TEXT' AND scale_max IS NULL)
    ),
    CONSTRAINT fk_survey_question_survey FOREIGN KEY (survey_id) REFERENCES survey (survey_id),
    CONSTRAINT fk_survey_question_category FOREIGN KEY (category_code)
        REFERENCES survey_question_category (category_code)
);

CREATE TABLE survey_response (
    response_id           BIGINT GENERATED ALWAYS AS IDENTITY,
    survey_id             INT NOT NULL,
    student_no            VARCHAR(20) NOT NULL,
    grade_at_response     SMALLINT NOT NULL,
    dept_code_at_response VARCHAR(10) NOT NULL,
    responded_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    is_completed          BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT pk_survey_response PRIMARY KEY (response_id),
    CONSTRAINT ck_survey_response_grade CHECK (grade_at_response BETWEEN 1 AND 4),
    CONSTRAINT fk_survey_response_survey FOREIGN KEY (survey_id) REFERENCES survey (survey_id),
    CONSTRAINT fk_survey_response_student FOREIGN KEY (student_no) REFERENCES student (student_no),
    CONSTRAINT fk_survey_response_department FOREIGN KEY (dept_code_at_response)
        REFERENCES department (dept_code)
);

CREATE TABLE survey_response_detail (
    response_id BIGINT NOT NULL,
    question_id INT NOT NULL,
    score       SMALLINT,
    text_answer VARCHAR(500),
    CONSTRAINT pk_survey_response_detail PRIMARY KEY (response_id, question_id),
    CONSTRAINT ck_survey_detail_score CHECK (score IS NULL OR score BETWEEN 1 AND 5),
    CONSTRAINT ck_survey_detail_answer CHECK (
        (score IS NOT NULL AND text_answer IS NULL)
        OR (score IS NULL AND text_answer IS NOT NULL AND btrim(text_answer) <> '')
    ),
    CONSTRAINT fk_survey_detail_response FOREIGN KEY (response_id)
        REFERENCES survey_response (response_id),
    CONSTRAINT fk_survey_detail_question FOREIGN KEY (question_id)
        REFERENCES survey_question (question_id)
);

CREATE INDEX ix_survey_program ON survey (program_id);
CREATE INDEX ix_survey_question_category ON survey_question (category_code);
CREATE INDEX ix_survey_response_latest ON survey_response
    (survey_id, student_no, responded_at DESC, response_id DESC)
    WHERE is_completed = TRUE;
CREATE INDEX ix_survey_response_dept_grade ON survey_response
    (dept_code_at_response, grade_at_response);
CREATE INDEX ix_survey_detail_question ON survey_response_detail (question_id);

-- TOPCIT와 동일한 방식으로 학생의 응답 시점 학년·학과를 기록한다.
\ir 07_survey_rules.sql
