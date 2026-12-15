\encoding UTF8
-- TOPCIT 회차 전체, 학과별, 학년별 평균과 응시자 수 조회.
-- 응시 당시 학과·학년으로 집계하고, 평균은 소수 첫째 자리까지 표시한다.

\pset null '-'
\echo '=== Q04 TOPCIT 회차별·학과별·학년별 평균'

SELECT r.round_name                                     AS 회차,
       r.exam_date                                      AS 시험일,
       CASE WHEN GROUPING(d.dept_code) = 0      THEN '학과별'
            WHEN GROUPING(ts.grade_at_exam) = 0 THEN '학년별'
            ELSE '회차 전체' END                         AS 집계단위,
       d.dept_name                                      AS 응시학과,
       ts.grade_at_exam                                 AS 응시학년,
       count(*)                                         AS 응시자수,
       round(avg(ts.total_score), 1)                    AS 평균,
       min(ts.total_score)                              AS 최저,
       max(ts.total_score)                              AS 최고
  FROM topcit_score ts
  JOIN topcit_exam_round r ON r.round_id = ts.round_id
  JOIN department d        ON d.dept_code = ts.dept_code_at_exam
 GROUP BY GROUPING SETS (
       (r.round_id, r.round_name, r.exam_date),
       (r.round_id, r.round_name, r.exam_date, d.dept_code, d.dept_name),
       (r.round_id, r.round_name, r.exam_date, ts.grade_at_exam)
 )
 ORDER BY r.exam_date,
          r.round_id,
          CASE WHEN GROUPING(d.dept_code) = 0      THEN 1
               WHEN GROUPING(ts.grade_at_exam) = 0 THEN 2
               ELSE 0 END,
          d.dept_code,
          ts.grade_at_exam;
