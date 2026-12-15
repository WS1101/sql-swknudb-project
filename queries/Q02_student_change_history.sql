\encoding UTF8
-- 학생정보 변경 요청·처리 이력과 현재 값 조회.
-- q02_student_no: 조회할 학번 또는 ALL(기본 20230001)
-- 승인된 변경만 학생 정보에 반영된다.

\if :{?q02_student_no}
\else
\set q02_student_no 20230001
\endif
\pset null '-'

\echo '=== Q02 학생정보 수정 요청·처리 이력 / 대상:' :q02_student_no

-- [1] 요청과 처리 결과
SELECT r.request_id                                   AS 요청id,
       r.student_no                                   AS 학번,
       su.user_name                                   AS 성명,
       r.field_name                                   AS 요청항목,
       r.old_value                                    AS 기존값,
       r.new_value                                    AS 변경값,
       CASE r.status WHEN 'PENDING'  THEN '대기'
                     WHEN 'APPROVED' THEN '승인'
                     WHEN 'REJECTED' THEN '반려' END  AS 상태,
       (r.requested_at AT TIME ZONE 'Asia/Seoul')     AS 요청일시,
       r.processed_by                                 AS 처리자id,
       pu.user_name                                   AS 처리자,
       (r.processed_at AT TIME ZONE 'Asia/Seoul')     AS 처리일시,
       r.comment                                      AS 처리의견,
       to_jsonb(s) ->> r.field_name                   AS 현재값
  FROM student_info_change_request r
  JOIN student s        ON s.student_no = r.student_no
  JOIN app_user su      ON su.user_id = r.student_no
  LEFT JOIN app_user pu ON pu.user_id = r.processed_by
 WHERE :'q02_student_no' = 'ALL' OR r.student_no = :'q02_student_no'
 ORDER BY r.student_no, r.requested_at, r.request_id;

-- [2] 처리 이력 (change_log)
SELECT l.log_id                                   AS 로그id,
       (l.processed_at AT TIME ZONE 'Asia/Seoul') AS 처리일시,
       l.target_type                              AS 대상,
       l.target_id                                AS 대상id,
       l.action_type                              AS 작업,
       l.processed_by                             AS 처리자id,
       u.user_name                                AS 처리자,
       l.before_value                             AS 변경전,
       l.after_value                              AS 변경후,
       l.reason                                   AS 사유
  FROM change_log l
  JOIN app_user u ON u.user_id = l.processed_by
 WHERE (    l.target_type = 'student_info_change_request'
        AND EXISTS (SELECT 1 FROM student_info_change_request r
                     WHERE r.request_id::text = l.target_id
                       AND (:'q02_student_no' = 'ALL' OR r.student_no = :'q02_student_no')))
    OR (    l.target_type = 'student'
        AND l.reason LIKE '변경 요청 %'
        AND (:'q02_student_no' = 'ALL' OR l.target_id = :'q02_student_no'))
 ORDER BY l.processed_at, l.log_id;
