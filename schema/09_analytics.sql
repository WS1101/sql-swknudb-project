\encoding UTF8
-- 분석용 뷰와 조회 권한
-- analytics_reader는 허용된 뷰 컬럼만 조회하며 public 원본에는 접근하지 못한다.
-- 역할 생성에는 SUPERUSER 또는 CREATEROLE 권한이 필요하다.

CREATE SCHEMA IF NOT EXISTS analytics;

COMMENT ON SCHEMA analytics IS '분석용 뷰. 업무 테이블(public)과 분리, analytics_reader 계정만 조회';

-- 학생·조사별 최신 완료 응답. 제출 시각이 같으면 response_id가 큰 응답을 선택한다.
CREATE OR REPLACE VIEW analytics.v_survey_response_final AS
SELECT DISTINCT ON (r.survey_id, r.student_no)
       r.response_id,
       r.survey_id,
       s.program_id,
       p.program_type_code,
       t.term_year,
       t.term_code,
       r.student_no,
       r.dept_code_at_response AS dept_code,
       r.grade_at_response     AS grade,
       r.responded_at
  FROM survey_response r
  JOIN survey s              ON s.survey_id = r.survey_id
  JOIN program p             ON p.program_id = s.program_id
  LEFT JOIN academic_term t  ON p.program_date BETWEEN t.start_date AND t.end_date
 WHERE r.is_completed
 ORDER BY r.survey_id, r.student_no, r.responded_at DESC, r.response_id DESC;

COMMENT ON VIEW analytics.v_survey_response_final IS
    '학생·조사별 최신 완료 응답 1건. 학과·학년은 응답 시점 스냅샷';

-- 척도 점수 집계. 상위 평균은 sum(score_sum) / sum(score_count)로 계산한다.
CREATE OR REPLACE VIEW analytics.v_satisfaction_summary AS
SELECT f.term_year,
       f.term_code,
       f.program_type_code,
       pt.program_type_name,
       q.category_code,
       c.category_name,
       f.dept_code,
       dp.dept_name,
       f.grade,
       count(DISTINCT f.response_id)               AS respondent_count,
       count(d.score)                              AS score_count,
       sum(d.score)                                AS score_sum,
       round(avg(d.score), 2)                      AS avg_score,
       count(*) FILTER (WHERE d.score >= 4)        AS satisfied_count
  FROM analytics.v_survey_response_final f
  JOIN survey_response_detail d     ON d.response_id = f.response_id
  JOIN survey_question q            ON q.question_id = d.question_id
  JOIN survey_question_category c   ON c.category_code = q.category_code
  JOIN program_type pt              ON pt.program_type_code = f.program_type_code
  JOIN department dp                ON dp.dept_code = f.dept_code
 WHERE q.question_type = 'SCALE'
 GROUP BY f.term_year, f.term_code, f.program_type_code, pt.program_type_name,
          q.category_code, c.category_name, f.dept_code, dp.dept_name, f.grade;

COMMENT ON VIEW analytics.v_satisfaction_summary IS
    '학기·프로그램유형·문항분류·학과·학년별 척도 점수 집계. 상위 집계는 score_sum/score_count 사용';

-- 학생별 특성: 마일리지는 승인 내역에서 재계산한다.
-- 영역별로 먼저 집계해 JOIN의 행 증폭을 막는다.
CREATE OR REPLACE VIEW analytics.v_student_features AS
WITH mileage_agg AS (
    SELECT student_no,
           sum(requested_mileage)                               AS approved_mileage,
           count(*)                                             AS approved_count,
           count(*) FILTER (WHERE source_type = 'PROGRAM')      AS program_approved_count
      FROM mileage_application
     WHERE status = 'APPROVED'
     GROUP BY student_no
), topcit_agg AS (
    SELECT ts.student_no,
           count(*)                                                                   AS round_count,
           (array_agg(ts.total_score ORDER BY r.exam_date, r.round_id))[1]            AS first_score,
           (array_agg(ts.total_score ORDER BY r.exam_date DESC, r.round_id DESC))[1]  AS latest_score
      FROM topcit_score ts
      JOIN topcit_exam_round r ON r.round_id = ts.round_id
     GROUP BY ts.student_no
), survey_agg AS (
    SELECT f.student_no,
           count(DISTINCT f.response_id)  AS response_count,
           round(avg(d.score), 2)         AS avg_score
      FROM analytics.v_survey_response_final f
      JOIN survey_response_detail d ON d.response_id = f.response_id
      JOIN survey_question q        ON q.question_id = d.question_id
     WHERE q.question_type = 'SCALE'
     GROUP BY f.student_no
)
SELECT s.student_no,
       s.dept_code,
       dp.dept_name,
       dp.track_type,
       s.grade,
       s.enrollment_status,
       s.admission_type,
       COALESCE(m.approved_mileage, 0)         AS approved_mileage,
       COALESCE(m.approved_count, 0)           AS mileage_approved_count,
       COALESCE(m.program_approved_count, 0)   AS program_approved_count,
       COALESCE(t.round_count, 0)              AS topcit_round_count,
       t.first_score                           AS topcit_first_score,
       t.latest_score                          AS topcit_latest_score,
       t.latest_score - t.first_score          AS topcit_change,
       COALESCE(sv.response_count, 0)          AS survey_response_count,
       sv.avg_score                            AS avg_satisfaction
  FROM student s
  JOIN department dp      ON dp.dept_code = s.dept_code
  LEFT JOIN mileage_agg m ON m.student_no = s.student_no
  LEFT JOIN topcit_agg t  ON t.student_no = s.student_no
  LEFT JOIN survey_agg sv ON sv.student_no = s.student_no;

COMMENT ON VIEW analytics.v_student_features IS
    '학생별 특성. 이름·연락처 제외. 마일리지는 승인 내역 기준 재계산';

-- 분석용 NOLOGIN 역할은 실제 분석 로그인에 부여한다.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'analytics_reader') THEN
        CREATE ROLE analytics_reader NOLOGIN;
    END IF;
END;
$$;

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM analytics_reader;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM analytics_reader;

GRANT USAGE ON SCHEMA analytics TO analytics_reader;
REVOKE ALL ON ALL TABLES IN SCHEMA analytics FROM analytics_reader;
GRANT SELECT ON analytics.v_satisfaction_summary TO analytics_reader;
-- 소유자용 뷰는 유지하고 분석 역할에는 학번을 제외한 컬럼만 공개한다.
DO $$ DECLARE v TEXT; cols TEXT;
BEGIN
    FOREACH v IN ARRAY ARRAY['v_student_features','v_survey_response_final'] LOOP
        SELECT string_agg(quote_ident(attname),',' ORDER BY attnum) INTO cols
          FROM pg_attribute WHERE attrelid=format('analytics.%I',v)::regclass
           AND attnum>0 AND NOT attisdropped AND attname<>'student_no';
        EXECUTE format('GRANT SELECT(%s) ON analytics.%I TO analytics_reader',cols,v);
    END LOOP;
END $$;
