\encoding UTF8
-- 학생별 TOPCIT 점수와 직전·첫 응시 대비 변화 조회.
-- q03_student_no: 학번 또는 ALL(기본 20230001)
-- 학과·학년은 현재 값이 아니라 응시 당시 저장된 값을 사용한다.

\if :{?q03_student_no}
\else
\set q03_student_no 20230001
\endif
\pset null '-'

\echo '=== Q03 TOPCIT 회차별 점수 변화 / 대상:' :q03_student_no

WITH score_history AS (
    SELECT ts.student_no,
           u.user_name,
           r.round_name,
           r.exam_date,
           ts.grade_at_exam,
           d.dept_name                              AS dept_at_exam,
           ts.total_score,
           (ts.updated_at IS NOT NULL)              AS corrected,
           row_number()  OVER w                     AS seq,
           lag(ts.total_score) OVER w               AS prev_score,
           first_value(ts.total_score) OVER w       AS first_score
      FROM topcit_score ts
      JOIN topcit_exam_round r ON r.round_id = ts.round_id
      JOIN app_user u          ON u.user_id = ts.student_no
      JOIN department d        ON d.dept_code = ts.dept_code_at_exam
    WINDOW w AS (PARTITION BY ts.student_no ORDER BY r.exam_date, r.round_id)
)
SELECT student_no                 AS 학번,
       user_name                  AS 성명,
       seq                        AS 응시순서,
       round_name                 AS 회차,
       exam_date                  AS 시험일,
       grade_at_exam              AS 응시학년,
       dept_at_exam               AS 응시학과,
       total_score                AS 총점,
       prev_score                 AS 직전점수,
       total_score - prev_score   AS 직전대비,
       total_score - first_score  AS 첫응시대비,
       corrected                  AS 정정여부
  FROM score_history
 WHERE :'q03_student_no' = 'ALL' OR student_no = :'q03_student_no'
 ORDER BY student_no, seq;
