\encoding UTF8
\set ON_ERROR_STOP on
-- 21_pbl4_seed.sql : 계정, 공지, TOPCIT 점수 생성
--   md5 기반이라 어느 PC에서 실행해도 TOPCIT 점수가 같다 (비밀번호 salt만 매번 다름).
--   시연 비밀번호는 모든 계정 공통 'demo1234'.

CREATE FUNCTION pbl4.fn_hash(p_salt TEXT, p_pw TEXT) RETURNS TEXT
LANGUAGE sql IMMUTABLE AS
$$ SELECT encode(sha256(convert_to(p_salt || p_pw, 'UTF8')), 'hex') $$;

-- md5 → [0,1) 균등 난수
CREATE FUNCTION pbl4.fn_u(p_key TEXT) RETURNS DOUBLE PRECISION
LANGUAGE sql IMMUTABLE AS
$$ SELECT ('x' || substr(md5(p_key), 1, 8))::BIT(32)::BIGINT / 4294967296.0 $$;

-- md5 → 대략 표준정규 (균등 난수 4개 합)
CREATE FUNCTION pbl4.fn_z(p_key TEXT) RETURNS DOUBLE PRECISION
LANGUAGE sql IMMUTABLE AS
$$ SELECT (pbl4.fn_u(p_key || ':a') + pbl4.fn_u(p_key || ':b')
         + pbl4.fn_u(p_key || ':c') + pbl4.fn_u(p_key || ':d') - 2.0) * sqrt(3.0) $$;

-- ---------------------------------------------------------------------------
-- 계정: 재학·휴학 학생 전원(아이디 = 9자리 학번), 학과별 교수 1명, 관리자 1명
-- ---------------------------------------------------------------------------
INSERT INTO pbl4.app_account (login_id, pw_salt, pw_hash, role_code, display_name, student_no)
SELECT substr(s.student_no, 3), x.salt, pbl4.fn_hash(x.salt, 'demo1234'), 'STUDENT',
       d.dept_name || ' ' || s.grade || '학년', s.student_no
  FROM pbl3.student s
  JOIN pbl3.department d USING (dept_code)
 CROSS JOIN LATERAL (SELECT md5(random()::TEXT || s.student_no) AS salt) x
 WHERE s.enrollment_status IN ('ENROLLED', 'ON_LEAVE')
 ORDER BY s.student_no;

INSERT INTO pbl4.app_account (login_id, pw_salt, pw_hash, role_code, display_name, dept_code)
SELECT 'prof.' || lower(substr(d.dept_code, 4)), x.salt, pbl4.fn_hash(x.salt, 'demo1234'), 'PROFESSOR',
       d.dept_name || ' 교수', d.dept_code
  FROM pbl3.department d
 CROSS JOIN LATERAL (SELECT md5(random()::TEXT || d.dept_code) AS salt) x
 ORDER BY d.dept_code;

INSERT INTO pbl4.app_account (login_id, pw_salt, pw_hash, role_code, display_name)
SELECT 'admin', x.salt, pbl4.fn_hash(x.salt, 'demo1234'), 'ADMIN', '사업단 관리자'
  FROM (SELECT md5(random()::TEXT || 'admin') AS salt) x;

-- ---------------------------------------------------------------------------
-- 공지사항: 예정 회차 모집 공지는 회차 데이터에서 만들고, 나머지는 일반 안내
-- ---------------------------------------------------------------------------
INSERT INTO pbl4.notice (category, title, body, posted_on, session_id)
SELECT '모집',
       p.program_name || ' ' || ps.session_no || '회차 참여 신청 안내 ('
         || to_char(ps.session_date, 'MM.DD') || ' ' || to_char(ps.start_time, 'HH24:MI') || ', '
         || ps.location_name || ')',
       '로그인 후 마이페이지 > 신청 가능한 프로그램에서 신청할 수 있습니다. 정원 ' || p.capacity || '명.',
       LEAST(ps.session_date - 9, m.as_of_date - (ps.session_id % 4)),
       ps.session_id
  FROM pbl3.program_session ps
  JOIN pbl3.program p USING (program_id)
 CROSS JOIN pbl3.generation_meta m
 WHERE ps.session_status = 'SCHEDULED';

INSERT INTO pbl4.notice (category, title, body, posted_on, is_closed) VALUES
 ('안내', '2026년 2학기 SW마일리지 신청 기간 안내 (~12. 12.)', '마이페이지에서 학기별 예상 마일리지를 확인할 수 있습니다.', '2026-11-20', FALSE),
 ('공지', '2026년 2회 TOPCIT 정기평가 결과 확인 안내', '마이페이지 > TOPCIT 점수에서 회차별 점수와 학과 평균을 확인하세요.', '2026-11-18', FALSE),
 ('홍보', '겨울방학 SW 캠프 수요조사 참여 요청', '희망 주제와 일정을 조사합니다.', '2026-11-12', FALSE),
 ('안내', '프로그램 만족도 조사 성실 응답 안내', '빠르게 같은 점수로 응답한 설문은 분석에서 제외될 수 있습니다.', '2026-11-05', FALSE),
 ('마감', '2026 SW 해커톤 참가 신청 마감', NULL, '2026-10-30', TRUE),
 ('안내', '2026년 2학기 전공 연계 특강 일정 변경 안내', NULL, '2026-10-21', FALSE);

-- ---------------------------------------------------------------------------
-- TOPCIT: 연 2회, 2학년 이상이 응시. 응시 확률 28% (시연 학생 202408015는 매 회차 응시)
--   점수 = 350 + 110·(학생 역량) + 30·(응시 차수-1) + 35·(회차 잡음), 0~1000으로 자름
-- ---------------------------------------------------------------------------
INSERT INTO pbl4.topcit_exam_round (round_name, exam_date) VALUES
 ('2025년 1회', '2025-05-24'), ('2025년 2회', '2025-11-22'),
 ('2026년 1회', '2026-05-23'), ('2026년 2회', '2026-11-14');

WITH elig AS (
    SELECT s.student_no, s.dept_code, r.round_id, r.exam_date,
           pbl3.fn_grade_at(s.admission_date, s.admission_type, r.exam_date) AS g
      FROM pbl3.student s
     CROSS JOIN pbl4.topcit_exam_round r
     WHERE s.admission_date < r.exam_date
       AND NOT (s.enrollment_status IN ('GRADUATED', 'WITHDRAWN') AND s.status_change_date < r.exam_date)
), took AS (
    SELECT e.*, row_number() OVER (PARTITION BY e.student_no ORDER BY e.exam_date) AS attempt
      FROM elig e
     WHERE e.g BETWEEN 2 AND 4
       AND (pbl4.fn_u(e.student_no || '|topcit|' || e.round_id) < 0.28 OR e.student_no = 'P3202408015')
)
INSERT INTO pbl4.topcit_score (student_no, round_id, total_score, grade_at_exam, dept_code_at_exam)
SELECT student_no, round_id,
       GREATEST(0, LEAST(1000, round(350 + 110 * pbl4.fn_z(student_no || '|ability')
                                         + 30 * (attempt - 1)
                                         + 35 * pbl4.fn_z(student_no || '|r' || round_id))))::INT,
       g, dept_code
  FROM took;

-- ---------------------------------------------------------------------------
-- 예정 회차 사전 신청 (기준일 현재 신청이 진행 중인 상태를 만든다)
--   과거 참여 경험이 있으면 신청 확률이 높고, 수업과 겹치면 낮다. 정원의 60%를 넘지 않는다.
--   시연 학생(202408015)은 직접 신청해 보도록 비워 둔다.
--   reset_pbl4.sql 을 다시 돌리면 웹에서 신청·취소한 기록도 처음 상태로 돌아간다.
-- ---------------------------------------------------------------------------
-- 이전 버전(신청을 pbl3.program_participant에 넣던 것)이 남긴 예정 회차 행 정리.
-- pbl3 생성기는 예정 회차에 행을 만들지 않으므로 지워도 pbl3 원본과 같아진다 (13_pbl3_verify 통과 조건).
DELETE FROM pbl3.program_participant
 WHERE session_id IN (SELECT session_id FROM pbl3.program_session WHERE session_status = 'SCHEDULED');

WITH c AS (
    SELECT c.session_id, c.student_no, p.capacity,
           row_number() OVER (PARTITION BY c.session_id
                              ORDER BY pbl4.fn_u(c.student_no || '|pre|' || c.session_id)) AS rk,
           pbl4.fn_u(c.student_no || '|pre|' || c.session_id)
             < (0.015 + 0.05 * (c.past_attended > 0)::INT) * (CASE WHEN c.class_conflict THEN 0.4 ELSE 1 END) AS pick
      FROM pbl3.mv_candidate c
      JOIN pbl3.program_session ps USING (session_id)
      JOIN pbl3.program p ON p.program_id = ps.program_id
     WHERE ps.session_status = 'SCHEDULED' AND c.student_no <> 'P3202408015'
)
INSERT INTO pbl4.session_registration (session_id, student_no, registered_at)
SELECT session_id, student_no,
       (SELECT as_of_date FROM pbl3.generation_meta) - (rk % 7) * INTERVAL '1 day' + INTERVAL '10 hours'
  FROM (SELECT c.*, row_number() OVER (PARTITION BY session_id ORDER BY rk) AS n FROM c WHERE pick) x
 WHERE n <= capacity * 0.6;

-- ---------------------------------------------------------------------------
-- 전임교원(연구비) 세목: 국가 R&D 비목 체계. 사업단 운영 세목(위 6개)과 별도로 교수 지출에 쓴다.
--   expense_request.item_code 가 pbl3.budget_item 을 참조하므로 카탈로그에 먼저 등록한다.
--   (pbl3 원본 검증은 budget_item 행 수를 보지 않으므로 안전. 이미 있으면 건너뛴다.)
-- ---------------------------------------------------------------------------
INSERT INTO pbl3.budget_item (item_code, item_name) VALUES
 ('SALARY',             '인건비'),
 ('STUDENT_SALARY',     '학생인건비'),
 ('EQUIPMENT',          '연구장비·시설비'),
 ('RESEARCH_ACTIVITY',  '연구활동비'),
 ('RESEARCH_MATERIAL',  '연구재료비'),
 ('RESEARCH_ALLOWANCE', '연구수당'),
 ('INDIRECT',           '간접비')
ON CONFLICT (item_code) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 세목별 편성·한도 (관리자 확정 상태로 시작). 한도는 pbl3 승인 지출 + 교수 지출을 담도록 넉넉히.
-- ---------------------------------------------------------------------------
INSERT INTO pbl4.budget_plan (fiscal_year, item_code, initial_amount, limit_amount, confirmed, confirmed_at) VALUES
 (2026, 'INSTRUCTOR_FEE', 100000000, 100000000, TRUE, now()),
 (2026, 'CATERING',        50000000,  50000000, TRUE, now()),
 (2026, 'VENUE',           20000000,  20000000, TRUE, now()),
 (2026, 'MATERIAL',        30000000,  30000000, TRUE, now()),
 (2026, 'PRIZE',           15000000,  15000000, TRUE, now()),
 (2026, 'PLATFORM',         5000000,   5000000, TRUE, now()),
 -- 전임교원 연구비 세목 (한도는 시연용 설정값)
 (2026, 'SALARY',           60000000,  60000000, TRUE, now()),
 (2026, 'STUDENT_SALARY',   40000000,  40000000, TRUE, now()),
 (2026, 'EQUIPMENT',        50000000,  50000000, TRUE, now()),
 (2026, 'RESEARCH_ACTIVITY',30000000,  30000000, TRUE, now()),
 (2026, 'RESEARCH_MATERIAL',20000000,  20000000, TRUE, now()),
 (2026, 'RESEARCH_ALLOWANCE',15000000, 15000000, TRUE, now()),
 (2026, 'INDIRECT',         25000000,  25000000, TRUE, now());

-- 교수별 배정 예산 (개인 교육·연구성 지출용). 학과 규모와 무관한 시연용 설정값.
INSERT INTO pbl4.prof_budget (account_id, fiscal_year, allocated_amount)
SELECT account_id, 2026, 5000000 FROM pbl4.app_account WHERE role_code = 'PROFESSOR';

-- 지출 신청·승인 예시 (교수 지출 중심). 대부분 승인, 일부는 관리자 승인 대기(REQUESTED).
WITH adm AS (SELECT account_id FROM pbl4.app_account WHERE login_id = 'admin'),
raw(login, d, subj, item, amt, descr, st) AS (VALUES
  ('prof.aie', DATE '2026-03-14', '전임교원', 'EQUIPMENT',  2800000, '4족 보행 로봇(로봇개) 실습 교구', 'APPROVED'),
  ('prof.aie', DATE '2026-05-02', '전임교원', 'RESEARCH_ACTIVITY',   900000, 'GPU 클라우드 크레딧(모델 학습)', 'APPROVED'),
  ('prof.swe', DATE '2026-03-21', '전임교원', 'EQUIPMENT',  1200000, '임베디드 센서 키트 20종', 'APPROVED'),
  ('prof.swe', DATE '2026-09-10', '전임교원', 'RESEARCH_MATERIAL',   650000, '자료구조 실습 교재 30부', 'APPROVED'),
  ('prof.cse', DATE '2026-04-08', '전임교원', 'EQUIPMENT',  1900000, '네트워크 실습 장비(스위치·라우터)', 'APPROVED'),
  ('prof.ice', DATE '2026-04-19', '전임교원', 'EQUIPMENT',   540000, '드론 조립 키트 5대', 'APPROVED'),
  ('prof.dsc', DATE '2026-05-27', '전임교원', 'RESEARCH_MATERIAL',   480000, '데이터 시각화 교재·스티커', 'APPROVED'),
  ('prof.eee', DATE '2026-06-03', '전임교원', 'EQUIPMENT',   760000, '오실로스코프 프로브 세트', 'APPROVED'),
  ('prof.ime', DATE '2026-06-30', '전임교원', 'RESEARCH_MATERIAL',   430000, '3D 프린터 필라멘트', 'APPROVED'),
  ('prof.cyb', DATE '2026-07-11', '전임교원', 'RESEARCH_ACTIVITY',   700000, '모의해킹 실습 랩 구독', 'APPROVED'),
  (NULL,       DATE '2026-05-15', '사업단',   'CATERING',   350000, '오픈특강 다과', 'APPROVED'),
  (NULL,       DATE '2026-10-02', '외부기관', 'PRIZE',     2000000, '해커톤 시상금(공동주관)', 'APPROVED'),
  ('prof.aie', DATE '2026-11-12', '전임교원', 'EQUIPMENT',  3200000, '로봇팔 실습 세트(2학기 추가)', 'REQUESTED'),
  ('prof.swe', DATE '2026-11-20', '전임교원', 'EQUIPMENT',   890000, '라즈베리파이 키트 15대', 'REQUESTED'),
  ('prof.dsc', DATE '2026-11-24', '전임교원', 'RESEARCH_ACTIVITY',   600000, 'BI 도구 1년 라이선스', 'REQUESTED'),
  (NULL,       DATE '2026-11-26', '사업단',   'VENUE',     1500000, '겨울 캠프 외부 세미나실 대관', 'REQUESTED'))
INSERT INTO pbl4.expense_request
    (fiscal_year, expense_date, subject_type, item_code, prof_account_id, amount, description,
     status, requested_by, requested_at, reviewed_by, reviewed_at)
SELECT 2026, r.d, r.subj, r.item,
       (SELECT account_id FROM pbl4.app_account WHERE login_id = r.login),
       r.amt, r.descr, r.st, adm.account_id, r.d + TIME '10:00',
       CASE WHEN r.st = 'APPROVED' THEN adm.account_id END,
       CASE WHEN r.st = 'APPROVED' THEN r.d + TIME '15:00' END
  FROM raw r CROSS JOIN adm;

-- ---------------------------------------------------------------------------
-- 학생 연락처 (md5 고정값). 이메일/전화도 회원정보 수정 대상.
-- ---------------------------------------------------------------------------
INSERT INTO pbl4.student_contact (student_no, email, phone_number)
SELECT s.student_no,
       's' || substr(s.student_no, 3) || '@swknu.ac.kr',
       '010-' || lpad(((('x' || substr(md5(s.student_no || 'p1'), 1, 4))::BIT(16)::INT % 9000) + 1000)::TEXT, 4, '0')
              || '-' || lpad(((('x' || substr(md5(s.student_no || 'p2'), 1, 4))::BIT(16)::INT % 9000) + 1000)::TEXT, 4, '0')
  FROM pbl3.student s
 WHERE s.enrollment_status IN ('ENROLLED', 'ON_LEAVE');

-- ---------------------------------------------------------------------------
-- 프로그램 성적 시험 (교육형 프로그램 5개, 1차/2차/최종)
--   시험일은 프로그램 운영 기간에서 1차~20%, 2차~60%, 최종=마지막 회차일로 배치.
--   점수 = base + effect·(단계-1) + 11·(학생 역량) + 5·(단계 잡음), 0~100 으로 자름.
--     - 학생 역량 항은 단계 간 고정 → 학생별 상대 수준이 유지된다(표준편차의 원천).
--     - effect 가 단계별 평균 추세를 만든다: +면 향상, 0 근처면 미미, −면 하향.
--   프로그램별 설정(자문 결과를 반영한 시연용 값):
--     18 파이썬 기초(+9, 향상)·28 클라우드 입문(+6, 향상)·34 오픈소스 스터디(+4, 향상)
--     30 생성형 AI(+1, 변화 미미)·27 알고리즘 특강(−3, 하향)
-- ---------------------------------------------------------------------------
WITH cfg(program_id, base, effect) AS (
    VALUES (18, 62.0, 9.0), (28, 66.0, 6.0), (34, 70.0, 4.0),
           (30, 68.0, 1.0), (27, 64.0, -3.0)
), per AS (
    SELECT c.program_id, min(ps.session_date) AS s, max(ps.session_date) AS e
      FROM cfg c JOIN pbl3.program_session ps USING (program_id)
     GROUP BY c.program_id
)
INSERT INTO pbl4.program_exam (program_id, stage, exam_name, exam_date)
SELECT p.program_id, v.stage, v.nm,
       CASE v.stage
         WHEN 1 THEN p.s + (round((p.e - p.s) * 0.2))::INT
         WHEN 2 THEN p.s + (round((p.e - p.s) * 0.6))::INT
         ELSE p.e
       END
  FROM per p
 CROSS JOIN (VALUES (1::SMALLINT, '1차 시험'),
                    (2::SMALLINT, '2차 시험'),
                    (3::SMALLINT, '최종 시험')) AS v(stage, nm);

WITH cfg(program_id, base, effect) AS (
    VALUES (18, 62.0, 9.0), (28, 66.0, 6.0), (34, 70.0, 4.0),
           (30, 68.0, 1.0), (27, 64.0, -3.0)
), attendees AS (
    SELECT DISTINCT c.program_id, c.base, c.effect, pp.student_no
      FROM cfg c
      JOIN pbl3.program_session ps USING (program_id)
      JOIN pbl3.program_participant pp USING (session_id)
     WHERE pp.attendance_status = 'ATTENDED'
)
INSERT INTO pbl4.program_exam_score (exam_id, student_no, score)
SELECT e.exam_id, a.student_no,
       GREATEST(0, LEAST(100, round((
             a.base
           + a.effect * (e.stage - 1)
           + 11 * pbl4.fn_z(a.student_no || '|pex|' || a.program_id)
           + 5  * pbl4.fn_z(a.student_no || '|pex|' || a.program_id || '|' || e.stage)
       )::numeric, 1)))
  FROM attendees a
  JOIN pbl4.program_exam e ON e.program_id = a.program_id;

-- ---------------------------------------------------------------------------
-- 의심 응답 시연용 주입: 설문을 '빠르게(6초) + 전 문항 동일 최고점(5점)'으로 성의 없이
--   낸 응답을 일부 프로그램에 심는다. 실제 데이터는 의심 제외 효과가 미미하나(대부분 성실),
--   현장 일괄 응답이 많았던 소규모 프로그램에서는 실제↔예상 만족도 격차가 커진다는 것을 보인다.
--   fn_survey_quality 가 '빠름+동일'을 의심으로 판정 → 예상(의심 제외) 만족도가 뚜렷이 내려감.
--   설문 제출 기능과 동일하게 pbl3 에 쓰고 web_pbl3_row 로 추적 → reset_pbl4 가 정리.
-- ---------------------------------------------------------------------------
DO $$
DECLARE tgt INT; v_sv RECORD; stu RECORD; v_resp BIGINT; v_g SMALLINT; v_d TEXT; qq RECORD; c INT;
BEGIN
  FOREACH tgt IN ARRAY ARRAY[19, 13, 4] LOOP
    c := 0;
    FOR v_sv IN SELECT survey_id, session_id, end_date FROM pbl3.survey
                 WHERE program_id = tgt ORDER BY survey_id LOOP
      EXIT WHEN c >= 30;
      FOR stu IN
        SELECT pp.student_no
          FROM pbl3.program_participant pp
         WHERE pp.session_id = v_sv.session_id
           AND pp.attendance_status = 'ATTENDED'
           AND NOT EXISTS (SELECT 1 FROM pbl3.survey_response sr
                            WHERE sr.survey_id = v_sv.survey_id AND sr.student_no = pp.student_no)
         ORDER BY md5(pp.student_no || v_sv.survey_id::text)
      LOOP
        EXIT WHEN c >= 30;
        SELECT s.dept_code, LEAST(GREATEST(pbl3.fn_grade_at(s.admission_date, s.admission_type, v_sv.end_date), 1), 4)
          INTO v_d, v_g FROM pbl3.student s WHERE s.student_no = stu.student_no;
        INSERT INTO pbl3.survey_response
            (survey_id, student_no, grade_at_response, dept_code_at_response, responded_at, started_at, is_completed)
        VALUES (v_sv.survey_id, stu.student_no, v_g, v_d,
                v_sv.end_date + TIME '12:00', v_sv.end_date + TIME '12:00' - INTERVAL '6 seconds', TRUE)
        RETURNING response_id INTO v_resp;
        INSERT INTO pbl4.web_pbl3_row (kind, row_id) VALUES ('survey', v_resp);
        FOR qq IN SELECT question_id, question_type FROM pbl3.survey_question WHERE survey_id = v_sv.survey_id LOOP
          IF qq.question_type = 'SCALE' THEN
            INSERT INTO pbl3.survey_response_detail (response_id, question_id, score) VALUES (v_resp, qq.question_id, 5);
          ELSE
            INSERT INTO pbl3.survey_response_detail (response_id, question_id, text_answer) VALUES (v_resp, qq.question_id, '만족합니다');
          END IF;
        END LOOP;
        c := c + 1;
      END LOOP;
    END LOOP;
    RAISE NOTICE '의심 응답 주입 program % : % 건', tgt, c;
  END LOOP;
END $$;
