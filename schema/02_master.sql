\encoding UTF8
-- 기준정보(코드 마스터)
-- 원칙: DELETE 금지, is_active = FALSE 로 논리삭제 (설계서 5.1)

-- 대학 / 캠퍼스 / 학과
CREATE TABLE college (
    college_code    VARCHAR(10)  PRIMARY KEY,
    college_name    VARCHAR(100) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE
);

CREATE TABLE campus (
    campus_code     VARCHAR(10)  PRIMARY KEY,
    campus_name     VARCHAR(100) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE
);

CREATE TABLE department (
    dept_code       VARCHAR(10)  PRIMARY KEY,
    dept_name       VARCHAR(100) NOT NULL,
    college_code    VARCHAR(10)  NOT NULL,
    campus_code     VARCHAR(10)  NOT NULL,
    track_type      CHAR(3)      NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,

    CONSTRAINT ck_department_track_type CHECK (track_type IN ('ENG', 'DAI')), -- 공과대학(천안캠), 인공지능학부(신관캠)
    CONSTRAINT fk_department_college FOREIGN KEY (college_code) REFERENCES college (college_code),
    CONSTRAINT fk_department_campus  FOREIGN KEY (campus_code)  REFERENCES campus (campus_code)
);

-- 교수는 로그인 없는 참조 엔티티이며 교번을 PK로 사용한다.
CREATE TABLE professor (
    professor_id    VARCHAR(20)  PRIMARY KEY,
    professor_name  VARCHAR(50)  NOT NULL,
    affiliation     VARCHAR(100),
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE
);

-- 예산항목 7종은 시드에서 입력한다.
CREATE TABLE budget_item (
    budget_item_id  INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    item_code       VARCHAR(20)  NOT NULL,
    item_name       VARCHAR(100) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,

    CONSTRAINT uq_budget_item_code UNIQUE (item_code)
);

-- 지출주체 3종(산학협력·전공·융합)은 스키마와 함께 입력한다.
CREATE TABLE expenditure_subject_type (
    subject_type_code VARCHAR(20)  PRIMARY KEY,
    subject_type_name VARCHAR(50)  NOT NULL
);

INSERT INTO expenditure_subject_type (subject_type_code, subject_type_name) VALUES
    ('INDUSTRY_ACADEMIC', '산학협력'),
    ('MAJOR',             '전공'),
    ('CONVERGENCE',       '융합');

-- 학기는 저장하지 않고 날짜로 판정한다. 겨울학기는 다음 해 2월까지 이어질 수 있다.
-- 1 → S → 2 → W 기간을 빈틈없이 정의하고 중복은 EXCLUDE로 막는다.
CREATE TABLE academic_term (
    term_id         INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    term_year       SMALLINT     NOT NULL,
    term_code       VARCHAR(2)   NOT NULL,
    start_date      DATE         NOT NULL,
    end_date        DATE         NOT NULL,

    CONSTRAINT uq_academic_term_year_code UNIQUE (term_year, term_code),
    CONSTRAINT ck_academic_term_code      CHECK (term_code IN ('1', 'S', '2', 'W')),
    CONSTRAINT ck_academic_term_period    CHECK (end_date >= start_date),
    CONSTRAINT ex_academic_term_no_overlap
        EXCLUDE USING gist ((daterange(start_date, end_date, '[]')) WITH &&)
);

COMMENT ON TABLE academic_term IS '학기 기간 정의. 학기는 날짜 범위 매칭으로 계산 (1차 확정 사항 유지)';

-- 프로그램 유형 코드
CREATE TABLE program_type (
    program_type_code VARCHAR(20)  PRIMARY KEY,
    program_type_name VARCHAR(50)  NOT NULL,
    is_active         BOOLEAN      NOT NULL DEFAULT TRUE
);

-- 만족도 문항 분류 코드
CREATE TABLE survey_question_category (
    category_code   VARCHAR(20)  PRIMARY KEY,
    category_name   VARCHAR(50)  NOT NULL,
    description     VARCHAR(200),
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE
);
