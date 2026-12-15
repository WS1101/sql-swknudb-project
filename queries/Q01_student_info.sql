\encoding UTF8
-- 학생 기본정보: 본인 또는 STUDENT_READ_ALL 권한 관리자만 조회 가능.
-- q01_student_no: 대상 학번(기본 20230001), q01_requester: 요청자 ID(기본 20230001)
-- 비활성 계정은 제외하며, DB 로그인별 접근은 11_access_control.sql의 RLS로 제한한다.

\if :{?q01_student_no}
\else
\set q01_student_no 20230001
\endif
\if :{?q01_requester}
\else
\set q01_requester 20230001
\endif
\pset null '-'

\echo '=== Q01 학생 기본정보 / 대상:' :q01_student_no '/ 요청자:' :q01_requester

-- [1] 조회 허용 여부
WITH requester_permission AS (
    SELECT p.permission_code
      FROM app_user u
      JOIN user_role ur       ON ur.user_id = u.user_id
      JOIN role_permission rp ON rp.role_id = ur.role_id
      JOIN permission p       ON p.permission_id = rp.permission_id
     WHERE u.user_id = :'q01_requester'
       AND u.is_active
)
SELECT :'q01_requester'  AS 요청자,
       :'q01_student_no' AS 대상,
       (   (:'q01_requester' = :'q01_student_no'
            AND EXISTS (SELECT 1 FROM requester_permission WHERE permission_code = 'STUDENT_READ_SELF'))
        OR EXISTS (SELECT 1 FROM requester_permission WHERE permission_code = 'STUDENT_READ_ALL')
       ) AS 조회허용;

-- [2] 기본정보
WITH requester_permission AS (
    SELECT p.permission_code
      FROM app_user u
      JOIN user_role ur       ON ur.user_id = u.user_id
      JOIN role_permission rp ON rp.role_id = ur.role_id
      JOIN permission p       ON p.permission_id = rp.permission_id
     WHERE u.user_id = :'q01_requester'
       AND u.is_active
)
SELECT s.student_no          AS 학번,
       u.user_name           AS 성명,
       c.college_name        AS 소속대학,
       cp.campus_name        AS 캠퍼스,
       d.dept_name           AS 학과,
       d.track_type          AS 계열,
       s.grade               AS 학년,
       s.enrollment_status   AS 학적상태,
       s.status_change_type  AS 학적변동,
       s.status_change_date  AS 학적변동일자,
       s.admission_type      AS 입학구분,
       s.admission_date      AS 입학일자,
       s.phone_number        AS 휴대폰번호,
       s.sms_opt_in          AS sms수신,
       s.email               AS 이메일,
       s.cumulative_mileage  AS 누적마일리지
  FROM student s
  JOIN app_user u    ON u.user_id = s.student_no
  JOIN department d  ON d.dept_code = s.dept_code
  JOIN college c     ON c.college_code = d.college_code
  JOIN campus cp     ON cp.campus_code = d.campus_code
 WHERE s.student_no = :'q01_student_no'
   AND (   (s.student_no = :'q01_requester'
            AND EXISTS (SELECT 1 FROM requester_permission WHERE permission_code = 'STUDENT_READ_SELF'))
        OR EXISTS (SELECT 1 FROM requester_permission WHERE permission_code = 'STUDENT_READ_ALL'));
