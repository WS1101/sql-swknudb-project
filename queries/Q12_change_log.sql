\encoding UTF8
-- 대상별 변경 이력과 대상·작업 유형별 로그 건수 조회.
-- q12_target_type: 대상 테이블명(기본 student)
-- q12_target_id: 대상 PK 또는 ALL(기본 20230001)
-- CREATE의 변경 전 값은 NULL이다.

\if :{?q12_target_type}
\else
\set q12_target_type student
\endif
\if :{?q12_target_id}
\else
\set q12_target_id 20230001
\endif
\pset null '-'

\echo '=== Q12 변경·승인 로그 / 대상:' :q12_target_type :q12_target_id

-- [1] 대상별 이력
SELECT l.log_id                                     AS 로그id,
       (l.processed_at AT TIME ZONE 'Asia/Seoul')   AS 처리일시,
       l.target_type                                AS 대상,
       l.target_id                                  AS 대상id,
       l.action_type                                AS 작업,
       CASE l.action_type
            WHEN 'CREATE'  THEN '등록'
            WHEN 'UPDATE'  THEN '수정'
            WHEN 'APPROVE' THEN '승인'
            WHEN 'REJECT'  THEN '반려'
            WHEN 'CANCEL'  THEN '취소'
            WHEN 'DELETE'  THEN '삭제'
            WHEN 'REVOKE'  THEN '회수' END          AS 작업명,
       l.processed_by                               AS 처리자id,
       u.user_name                                  AS 처리자,
       u.user_type                                  AS 처리자유형,
       l.before_value                               AS 변경전,
       l.after_value                                AS 변경후,
       l.reason                                     AS 사유
  FROM change_log l
  JOIN app_user u ON u.user_id = l.processed_by
 WHERE l.target_type = :'q12_target_type'
   AND (:'q12_target_id' = 'ALL' OR l.target_id = :'q12_target_id')
 ORDER BY l.processed_at, l.log_id;

-- [2] 대상 유형·작업별 건수
SELECT COALESCE(target_type, '◆ 전체')                         AS 대상,
       CASE WHEN GROUPING(action_type) = 1 AND GROUPING(target_type) = 0
            THEN '소계' ELSE action_type END                     AS 작업,
       count(*)                                                  AS 건수,
       min(processed_at AT TIME ZONE 'Asia/Seoul')               AS 최초,
       max(processed_at AT TIME ZONE 'Asia/Seoul')               AS 최근
  FROM change_log
 GROUP BY GROUPING SETS ((target_type, action_type), (target_type), ())
 ORDER BY GROUPING(target_type), target_type, GROUPING(action_type), action_type;
