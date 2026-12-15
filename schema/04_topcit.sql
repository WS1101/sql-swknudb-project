\encoding UTF8
-- TOPCIT 회차, 점수, TOPCIT 마일리지 기준
-- 총점은 TOPCIT 공식 평가체계에 따라 0~1000점을 허용한다.

-- TOPCIT 시험 회차
CREATE TABLE topcit_exam_round (
    round_id        INT          GENERATED ALWAYS AS IDENTITY,
    round_name      VARCHAR(30)  NOT NULL,
    exam_date       DATE         NOT NULL,

    CONSTRAINT pk_topcit_exam_round PRIMARY KEY (round_id),
    CONSTRAINT uq_topcit_exam_round_name UNIQUE (round_name)
);

COMMENT ON TABLE topcit_exam_round IS 'TOPCIT 시험 회차';
COMMENT ON COLUMN topcit_exam_round.round_id IS '시험 회차 ID';
COMMENT ON COLUMN topcit_exam_round.round_name IS '시험 회차명';
COMMENT ON COLUMN topcit_exam_round.exam_date IS '시험 일자';

-- 점수는 회차별 이력으로 관리하며 학과·학년은 응시 당시 스냅샷이다.
CREATE TABLE topcit_score (
    score_id          BIGINT       GENERATED ALWAYS AS IDENTITY,
    student_no        VARCHAR(20)  NOT NULL,
    round_id          INT          NOT NULL,
    total_score       INT          NOT NULL,
    grade_at_exam     SMALLINT     NOT NULL,
    dept_code_at_exam VARCHAR(10)  NOT NULL,
    created_by        VARCHAR(20)  NOT NULL,
    created_at        TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_by        VARCHAR(20),
    updated_at        TIMESTAMPTZ,
    note              VARCHAR(200),

    CONSTRAINT pk_topcit_score PRIMARY KEY (score_id),
    CONSTRAINT uq_topcit_score_student_round UNIQUE (student_no, round_id),
    CONSTRAINT ck_topcit_score_total_score CHECK (total_score BETWEEN 0 AND 1000),
    CONSTRAINT ck_topcit_score_grade_at_exam CHECK (grade_at_exam BETWEEN 1 AND 4),
    CONSTRAINT ck_topcit_score_updated_pair CHECK ((updated_by IS NULL) = (updated_at IS NULL)),
    CONSTRAINT fk_topcit_score_student FOREIGN KEY (student_no) REFERENCES student (student_no),
    CONSTRAINT fk_topcit_score_topcit_exam_round FOREIGN KEY (round_id) REFERENCES topcit_exam_round (round_id),
    CONSTRAINT fk_topcit_score_department FOREIGN KEY (dept_code_at_exam) REFERENCES department (dept_code),
    CONSTRAINT fk_topcit_score_created_by_app_user FOREIGN KEY (created_by) REFERENCES app_user (user_id),
    CONSTRAINT fk_topcit_score_updated_by_app_user FOREIGN KEY (updated_by) REFERENCES app_user (user_id)
);

-- 학생별 조회는 uq_topcit_score_student_round의 선두 컬럼 인덱스를 사용한다.
CREATE INDEX ix_topcit_score_round_id ON topcit_score (round_id);
CREATE INDEX ix_topcit_score_dept_code_at_exam_grade_at_exam
    ON topcit_score (dept_code_at_exam, grade_at_exam);

COMMENT ON TABLE topcit_score IS '학생별 TOPCIT 회차별 점수 이력';
COMMENT ON COLUMN topcit_score.score_id IS '점수 ID';
COMMENT ON COLUMN topcit_score.student_no IS '학생 학번';
COMMENT ON COLUMN topcit_score.round_id IS 'TOPCIT 시험 회차 ID';
COMMENT ON COLUMN topcit_score.total_score IS 'TOPCIT 총점(0~1000)';
COMMENT ON COLUMN topcit_score.grade_at_exam IS '응시 당시 학년 (생략 시 트리거가 입력)';
COMMENT ON COLUMN topcit_score.dept_code_at_exam IS '응시 당시 학과 코드 (생략 시 트리거가 입력)';
COMMENT ON COLUMN topcit_score.created_by IS '등록자';
COMMENT ON COLUMN topcit_score.created_at IS '등록일시';
COMMENT ON COLUMN topcit_score.updated_by IS '최종 수정자';
COMMENT ON COLUMN topcit_score.updated_at IS '최종 수정일시';
COMMENT ON COLUMN topcit_score.note IS '비고';

-- 생략한 학과·학년은 BEFORE 트리거로 현재 값을 채운다. 과거 스냅샷을 직접 입력하면 보존한다.
CREATE OR REPLACE FUNCTION fn_topcit_score_fill_snapshot()
RETURNS trigger AS $$
BEGIN
    IF NEW.grade_at_exam IS NULL OR NEW.dept_code_at_exam IS NULL THEN
        SELECT COALESCE(NEW.grade_at_exam, s.grade),
               COALESCE(NEW.dept_code_at_exam, s.dept_code)
          INTO NEW.grade_at_exam, NEW.dept_code_at_exam
          FROM student s
         WHERE s.student_no = NEW.student_no;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_topcit_score_fill_snapshot
    BEFORE INSERT ON topcit_score
    FOR EACH ROW EXECUTE FUNCTION fn_topcit_score_fill_snapshot();

-- 마일리지 구간은 [min_score, max_score)이며 NULL 상한은 무제한이다. 중복 구간은 EXCLUDE로 막는다.
CREATE TABLE topcit_mileage_criteria (
    criteria_id      INT  GENERATED ALWAYS AS IDENTITY,
    min_score        INT  NOT NULL,
    max_score        INT,
    mileage_awarded  INT  NOT NULL,

    CONSTRAINT pk_topcit_mileage_criteria PRIMARY KEY (criteria_id),
    CONSTRAINT ck_topcit_mileage_criteria_score_range CHECK (
        min_score BETWEEN 0 AND 1000
        AND (max_score IS NULL OR (max_score <= 1000 AND min_score < max_score))
    ),
    CONSTRAINT ck_topcit_mileage_criteria_mileage_awarded CHECK (mileage_awarded >= 0),
    CONSTRAINT ex_topcit_mileage_criteria_score_overlap
        EXCLUDE USING gist (int4range(min_score, max_score, '[)') WITH &&)
);

COMMENT ON TABLE topcit_mileage_criteria IS 'TOPCIT 점수 구간별 마일리지 부여 기준';
COMMENT ON COLUMN topcit_mileage_criteria.criteria_id IS '마일리지 기준 ID';
COMMENT ON COLUMN topcit_mileage_criteria.min_score IS '최소 점수 (포함)';
COMMENT ON COLUMN topcit_mileage_criteria.max_score IS '최대 점수 (미포함, NULL = 상한 없음)';
COMMENT ON COLUMN topcit_mileage_criteria.mileage_awarded IS '부여 마일리지';
