\encoding UTF8
\set ON_ERROR_STOP on
-- 22_pbl4_functions.sql : 웹 화면이 호출하는 함수 (모두 JSON 하나를 돌려준다)
--   공개      fn_home, fn_login, fn_logout
--   학생      fn_student_home, fn_student_apply, fn_student_cancel
--   교수      fn_prof_budget (내 배정 예산·집행·지출 내역)
--   관리자    fn_admin_overview, fn_admin_satisfaction, fn_admin_schedule, fn_admin_outcome,
--             fn_admin_programs, fn_admin_create_program,
--             fn_admin_finance, fn_admin_budget_set, fn_admin_expense_create/decide,
--             fn_admin_student, fn_admin_refresh
--   SECURITY DEFINER 함수라서 웹 역할은 pbl3 테이블 권한 없이도 이 함수들로 필요한 만큼만 본다.

-- 관리자 만족도 화면용 캐시 (원본 함수가 1초 이상 걸려 미리 계산해 둔다)
CREATE MATERIALIZED VIEW pbl4.mv_survey_summary AS
SELECT * FROM pbl3.fn_survey_summary();

-- ---------------------------------------------------------------------------
-- 내부: 토큰 확인
-- ---------------------------------------------------------------------------
CREATE FUNCTION pbl4._auth(p_token UUID, p_role TEXT) RETURNS pbl4.app_account
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    SELECT acc.* INTO a
      FROM pbl4.web_session s JOIN pbl4.app_account acc USING (account_id)
     WHERE s.token = p_token AND s.revoked_at IS NULL AND s.expires_at > now() AND acc.is_active;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE = '28000', HINT = '로그인이 필요합니다';
    END IF;
    IF a.role_code <> p_role THEN
        RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501', HINT = p_role || ' 계정만 사용할 수 있습니다';
    END IF;
    -- 사용 중이면 만료 시각을 뒤로 민다 (2시간)
    UPDATE pbl4.web_session SET expires_at = now() + INTERVAL '2 hours' WHERE token = p_token;
    RETURN a;
END $$;

CREATE FUNCTION pbl4._term_label(p_year SMALLINT, p_code TEXT) RETURNS TEXT
LANGUAGE sql IMMUTABLE AS $$
    SELECT p_year || CASE p_code WHEN '1' THEN '-1학기' WHEN '2' THEN '-2학기' WHEN 'S' THEN ' 여름' ELSE ' 겨울' END
$$;

CREATE FUNCTION pbl4._day_label(p_date DATE) RETURNS TEXT
LANGUAGE sql IMMUTABLE AS $$
    SELECT to_char(p_date, 'MM/DD') || '(' || substr('월화수목금토일', extract(isodow FROM p_date)::INT, 1) || ')'
$$;

-- ---------------------------------------------------------------------------
-- 공개: 메인 화면 / 로그인 / 로그아웃
-- ---------------------------------------------------------------------------
CREATE FUNCTION pbl4.fn_home() RETURNS JSON
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
SELECT json_build_object(
  'asof', (SELECT as_of_date FROM pbl3.generation_meta),
  'stats', json_build_object(
      'programs',  (SELECT count(*) FROM pbl3.program),
      'sessions',  (SELECT count(*) FROM pbl3.program_session WHERE session_status = 'COMPLETED'),
      'attended',  (SELECT count(*) FROM pbl3.program_participant WHERE attendance_status = 'ATTENDED'),
      'students',  (SELECT count(DISTINCT student_no) FROM pbl3.program_participant WHERE attendance_status = 'ATTENDED')),
  'notices', (SELECT coalesce(json_agg(json_build_object(
                  'id', n.notice_id, 'cat', n.category, 'title', n.title, 'date', to_char(n.posted_on, 'YYYY.MM.DD'),
                  'closed', n.is_closed) ORDER BY n.posted_on DESC, n.notice_id DESC), '[]')
                FROM (SELECT * FROM pbl4.notice ORDER BY posted_on DESC, notice_id DESC LIMIT 7) n),
  'upcoming', (SELECT coalesce(json_agg(json_build_object(
                  'name', p.program_name, 'no', ps.session_no, 'day', pbl4._day_label(ps.session_date),
                  'time', to_char(ps.start_time, 'HH24:MI'), 'place', ps.location_name) ORDER BY ps.session_date), '[]')
                 FROM pbl3.program_session ps JOIN pbl3.program p USING (program_id)
                WHERE ps.session_status = 'SCHEDULED')
)
$$;

CREATE FUNCTION pbl4.fn_login(p_login_id TEXT, p_password TEXT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl4 AS $$
DECLARE a pbl4.app_account; v_fail INT; v_token UUID;
BEGIN
    p_login_id := btrim(coalesce(p_login_id, ''));
    SELECT count(*) INTO v_fail FROM pbl4.login_log
     WHERE login_id = p_login_id AND NOT success AND logged_at > now() - INTERVAL '10 minutes';
    IF v_fail >= 5 THEN
        INSERT INTO pbl4.login_log (login_id, success, reason) VALUES (p_login_id, FALSE, 'LOCKED');
        RETURN json_build_object('ok', FALSE, 'msg', '로그인 실패가 5회를 넘었습니다. 10분 뒤 다시 시도하세요.');
    END IF;

    SELECT * INTO a FROM pbl4.app_account WHERE login_id = p_login_id;
    IF NOT FOUND OR NOT a.is_active OR a.pw_hash <> pbl4.fn_hash(a.pw_salt, coalesce(p_password, '')) THEN
        INSERT INTO pbl4.login_log (login_id, account_id, success, reason)
        VALUES (p_login_id, a.account_id, FALSE, CASE WHEN a.account_id IS NULL THEN 'NO_ACCOUNT' ELSE 'BAD_PASSWORD' END);
        RETURN json_build_object('ok', FALSE, 'msg', '아이디 또는 비밀번호가 올바르지 않습니다.');
    END IF;

    INSERT INTO pbl4.web_session (account_id) VALUES (a.account_id) RETURNING token INTO v_token;
    UPDATE pbl4.app_account SET last_login_at = now() WHERE account_id = a.account_id;
    INSERT INTO pbl4.login_log (login_id, account_id, success) VALUES (p_login_id, a.account_id, TRUE);
    RETURN json_build_object('ok', TRUE, 'token', v_token, 'role', a.role_code,
                             'name', a.display_name, 'login_id', a.login_id);
END $$;

CREATE FUNCTION pbl4.fn_logout(p_token UUID) RETURNS VOID
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog, pbl4 AS $$
    UPDATE pbl4.web_session SET revoked_at = now() WHERE token = p_token AND revoked_at IS NULL
$$;

-- ---------------------------------------------------------------------------
-- 내부: 학생 한 명의 화면 데이터 (학생 본인·교수·관리자가 같이 씀)
-- ---------------------------------------------------------------------------
CREATE FUNCTION pbl4._student_payload(p_student_no TEXT) RETURNS JSON
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
WITH meta AS (SELECT as_of_date AS asof FROM pbl3.generation_meta),
terms AS (
    SELECT t.term_id, t.term_year, pbl4._term_label(t.term_year, t.term_code) AS label
      FROM pbl3.academic_term t, meta WHERE t.start_date <= meta.asof
),
stu AS (
    SELECT s.student_no, s.dept_code,
           CASE WHEN s.enrollment_status = 'GRADUATED' THEN '졸업' ELSE s.grade || '학년' END AS grp
      FROM pbl3.student s
),
tot AS (
    SELECT stu.student_no, stu.grp,
           coalesce(sum(a.attended_sessions), 0) AS att, coalesce(sum(a.mileage_est), 0) AS mil,
           coalesce(sum(a.no_show), 0) AS ns, coalesce(sum(a.programs_attended), 0) AS progs
      FROM stu LEFT JOIN pbl3.v_student_term_activity a USING (student_no)
     GROUP BY 1, 2
),
ranked AS (
    SELECT tot.*, round(100 * (1 - percent_rank() OVER (PARTITION BY grp ORDER BY att)))::INT AS top_pct,
           count(*) OVER (PARTITION BY grp) AS grp_size
      FROM tot
),
me AS (
    SELECT s.*, d.dept_name, c.campus_name, r.grp, r.att, r.mil, r.ns, r.top_pct, r.grp_size
      FROM pbl3.student s
      JOIN pbl3.department d USING (dept_code)
      JOIN pbl3.campus c ON c.campus_code = d.campus_code
      JOIN ranked r USING (student_no)
     WHERE s.student_no = p_student_no
),
grp_term AS (
    SELECT a.term_id, sum(a.attended_sessions)::NUMERIC / max(me.grp_size) AS avg_att
      FROM pbl3.v_student_term_activity a
      JOIN stu USING (student_no)
      JOIN me ON me.grp = stu.grp
     GROUP BY a.term_id
),
my_term AS (
    SELECT term_id, attended_sessions, mileage_est, no_show
      FROM pbl3.v_student_term_activity WHERE student_no = p_student_no
),
topcit AS (
    SELECT r.round_id, r.round_name, r.exam_date,
           (SELECT total_score FROM pbl4.topcit_score x WHERE x.round_id = r.round_id AND x.student_no = p_student_no) AS mine,
           (SELECT round(avg(total_score)) FROM pbl4.topcit_score x, me
             WHERE x.round_id = r.round_id AND x.dept_code_at_exam = me.dept_code) AS dept_avg,
           (SELECT round(avg(total_score)) FROM pbl4.topcit_score x WHERE x.round_id = r.round_id) AS all_avg
      FROM pbl4.topcit_exam_round r
)
SELECT json_build_object(
  'asof', (SELECT asof FROM meta),
  'info', (SELECT json_build_object(
              'no', substr(me.student_no, 3), 'dept', me.dept_name, 'campus', me.campus_name,
              'grade', me.grp,
              'status', CASE me.enrollment_status WHEN 'ENROLLED' THEN '재학' WHEN 'ON_LEAVE' THEN '휴학'
                                                  WHEN 'GRADUATED' THEN '졸업' ELSE '제적·자퇴' END,
              'adm', CASE me.admission_type WHEN 'TRANSFER' THEN '편입학' ELSE '신입학' END
                     || ' (' || to_char(me.admission_date, 'YYYY.MM') || ')') FROM me),
  'summary', (SELECT json_build_object('att', me.att, 'mil', me.mil, 'ns', me.ns, 'top', me.top_pct, 'grp', me.grp,
                                       'progs', (SELECT count(DISTINCT ps.program_id) FROM pbl3.program_participant pp
                                                   JOIN pbl3.program_session ps USING (session_id)
                                                  WHERE pp.student_no = p_student_no AND pp.attendance_status = 'ATTENDED'))
                FROM me),
  'terms', (SELECT json_agg(json_build_object(
                'label', t.label, 'att', coalesce(m.attended_sessions, 0), 'mil', coalesce(m.mileage_est, 0),
                'avg', round(coalesce(g.avg_att, 0), 2)) ORDER BY t.term_year, t.term_id)
              FROM terms t LEFT JOIN my_term m USING (term_id) LEFT JOIN grp_term g USING (term_id)),
  'topcit', (SELECT json_agg(json_build_object('round', round_name, 'date', to_char(exam_date, 'YYYY.MM.DD'),
                'mine', mine, 'dept', dept_avg, 'all', all_avg) ORDER BY exam_date) FROM topcit),
  'programs', (SELECT coalesce(json_agg(json_build_object('name', x.program_name, 'n', x.n,
                   'last', to_char(x.last, 'YYYY.MM.DD'), 'type', x.program_type_code) ORDER BY x.last DESC), '[]')
                 FROM (SELECT p.program_name, p.program_type_code, count(*) AS n, max(ps.session_date) AS last
                         FROM pbl3.program_participant pp
                         JOIN pbl3.program_session ps USING (session_id)
                         JOIN pbl3.program p USING (program_id)
                        WHERE pp.student_no = p_student_no AND pp.attendance_status = 'ATTENDED'
                        GROUP BY 1, 2) x),
  'upcoming', (SELECT coalesce(json_agg(json_build_object(
                   'sid', ps.session_id, 'name', p.program_name, 'no', ps.session_no,
                   'day', pbl4._day_label(ps.session_date),
                   'time', to_char(ps.start_time, 'HH24:MI') || '~' || to_char(ps.end_time, 'HH24:MI'),
                   'place', coalesce(ps.location_name, '온라인'), 'cap', p.capacity,
                   'reg', (SELECT count(*) FROM pbl4.session_registration q
                            WHERE q.session_id = ps.session_id AND q.status = 'REGISTERED'),
                   'mine', (SELECT q.status FROM pbl4.session_registration q
                             WHERE q.session_id = ps.session_id AND q.student_no = p_student_no),
                   'conflict', c.class_conflict, 'mileage', coalesce(mc.participation_mileage, 0))
                   ORDER BY ps.session_date, ps.start_time), '[]')
                 FROM pbl3.program_session ps
                 JOIN pbl3.program p USING (program_id)
                 JOIN pbl3.mv_candidate c ON c.session_id = ps.session_id AND c.student_no = p_student_no
                 LEFT JOIN pbl3.mileage_criteria mc ON mc.program_id = p.program_id
                WHERE ps.session_status = 'SCHEDULED')
)
$$;

-- ---------------------------------------------------------------------------
-- 학생
-- ---------------------------------------------------------------------------
CREATE FUNCTION pbl4.fn_student_home(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    a := pbl4._auth(p_token, 'STUDENT');
    RETURN pbl4._student_payload(a.student_no);
END $$;

CREATE FUNCTION pbl4.fn_student_apply(p_token UUID, p_session_id INT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; v_status TEXT; v_cur TEXT; v_cap INT; v_cnt INT; v_name TEXT;
BEGIN
    a := pbl4._auth(p_token, 'STUDENT');
    -- 회차 행을 잠가서 동시에 신청해도 정원을 넘지 않게 한다
    SELECT ps.session_status, p.capacity, p.program_name || ' ' || ps.session_no || '회차'
      INTO v_status, v_cap, v_name
      FROM pbl3.program_session ps JOIN pbl3.program p USING (program_id)
     WHERE ps.session_id = p_session_id
       FOR UPDATE OF ps;
    IF NOT FOUND THEN RETURN json_build_object('ok', FALSE, 'msg', '없는 회차입니다.'); END IF;
    IF v_status <> 'SCHEDULED' THEN RETURN json_build_object('ok', FALSE, 'msg', '신청 기간이 끝난 회차입니다.'); END IF;
    IF NOT EXISTS (SELECT 1 FROM pbl3.mv_candidate WHERE session_id = p_session_id AND student_no = a.student_no) THEN
        RETURN json_build_object('ok', FALSE, 'msg', '신청 대상(재학생·대상 학년)이 아닙니다.');
    END IF;
    SELECT status INTO v_cur FROM pbl4.session_registration
     WHERE session_id = p_session_id AND student_no = a.student_no;
    IF v_cur = 'REGISTERED' THEN RETURN json_build_object('ok', FALSE, 'msg', '이미 신청한 회차입니다.'); END IF;
    SELECT count(*) INTO v_cnt FROM pbl4.session_registration
     WHERE session_id = p_session_id AND status = 'REGISTERED';
    IF v_cnt >= v_cap THEN RETURN json_build_object('ok', FALSE, 'msg', '정원(' || v_cap || '명)이 찼습니다.'); END IF;

    -- 취소했던 회차는 다시 신청 상태로 되돌린다
    INSERT INTO pbl4.session_registration (session_id, student_no)
    VALUES (p_session_id, a.student_no)
    ON CONFLICT (session_id, student_no)
    DO UPDATE SET status = 'REGISTERED', registered_at = now(), cancelled_at = NULL;
    INSERT INTO pbl4.activity_log (account_id, action, target) VALUES (a.account_id, 'APPLY', v_name);
    RETURN json_build_object('ok', TRUE, 'msg', v_name || ' 신청이 완료되었습니다.');
END $$;

CREATE FUNCTION pbl4.fn_student_cancel(p_token UUID, p_session_id INT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; v_name TEXT;
BEGIN
    a := pbl4._auth(p_token, 'STUDENT');
    UPDATE pbl4.session_registration r SET status = 'CANCELLED', cancelled_at = now()
      FROM pbl3.program_session ps
     WHERE r.session_id = p_session_id AND r.student_no = a.student_no
       AND r.status = 'REGISTERED'
       AND ps.session_id = r.session_id AND ps.session_status = 'SCHEDULED';
    IF NOT FOUND THEN RETURN json_build_object('ok', FALSE, 'msg', '취소할 신청이 없습니다.'); END IF;
    SELECT p.program_name || ' ' || ps.session_no || '회차' INTO v_name
      FROM pbl3.program_session ps JOIN pbl3.program p USING (program_id) WHERE ps.session_id = p_session_id;
    INSERT INTO pbl4.activity_log (account_id, action, target) VALUES (a.account_id, 'CANCEL', v_name);
    RETURN json_build_object('ok', TRUE, 'msg', v_name || ' 신청을 취소했습니다.');
END $$;

-- ---------------------------------------------------------------------------
-- 교수: 내 예산 현황 (배정 - 내 승인 지출 = 잔액) + 내 지출 내역
--   지출교수로 내 앞으로 등록된 pbl4.expense_request 가 집행으로 잡힌다.
-- ---------------------------------------------------------------------------
CREATE FUNCTION pbl4.fn_prof_budget(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; v_alloc BIGINT; v_used BIGINT; v_pending BIGINT;
BEGIN
    a := pbl4._auth(p_token, 'PROFESSOR');
    SELECT allocated_amount INTO v_alloc FROM pbl4.prof_budget
     WHERE account_id = a.account_id AND fiscal_year = 2026;
    v_alloc := coalesce(v_alloc, 0);
    SELECT coalesce(sum(amount) FILTER (WHERE status = 'APPROVED'), 0),
           coalesce(sum(amount) FILTER (WHERE status = 'REQUESTED'), 0)
      INTO v_used, v_pending
      FROM pbl4.expense_request WHERE prof_account_id = a.account_id AND fiscal_year = 2026;
    RETURN json_build_object(
      'year', 2026,
      'name', a.display_name,
      'total', json_build_object('alloc', v_alloc, 'used', v_used, 'pending', v_pending,
                                 'remain', v_alloc - v_used,
                                 'rate', CASE WHEN v_alloc > 0 THEN round(100.0 * v_used / v_alloc) ELSE 0 END),
      'items', (SELECT coalesce(json_agg(json_build_object('name', bi.item_name, 'used', x.used) ORDER BY x.used DESC), '[]')
                  FROM (SELECT item_code, sum(amount) AS used FROM pbl4.expense_request
                         WHERE prof_account_id = a.account_id AND fiscal_year = 2026 AND status = 'APPROVED'
                         GROUP BY item_code) x
                  JOIN pbl3.budget_item bi ON bi.item_code = x.item_code),
      'expenses', (SELECT coalesce(json_agg(json_build_object(
                       'date', to_char(er.expense_date, 'YYYY.MM.DD'), 'item', bi.item_name,
                       'desc', er.description, 'amount', er.amount,
                       'status', er.status) ORDER BY er.expense_date DESC), '[]')
                     FROM pbl4.expense_request er JOIN pbl3.budget_item bi ON bi.item_code = er.item_code
                    WHERE er.prof_account_id = a.account_id AND er.fiscal_year = 2026)
    );
END $$;

-- ---------------------------------------------------------------------------
-- 관리자
-- ---------------------------------------------------------------------------
CREATE FUNCTION pbl4.fn_admin_overview(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    RETURN json_build_object(
      'accounts', (SELECT json_object_agg(role_code, n) FROM (SELECT role_code, count(*) n FROM pbl4.app_account GROUP BY 1) x),
      'logins_today', (SELECT count(*) FROM pbl4.login_log WHERE success AND logged_at::DATE = current_date),
      'login_fail_today', (SELECT count(*) FROM pbl4.login_log WHERE NOT success AND logged_at::DATE = current_date),
      'cost', (SELECT sum(approved_cost) FROM pbl3.v_program_cost),
      'suspicious', (SELECT round(100.0 * sum(suspicious_count) / nullif(sum(response_count), 0), 1) FROM pbl4.mv_survey_summary),
      'log', (SELECT coalesce(json_agg(json_build_object(
                  'at', to_char(l.logged_at, 'MM/DD HH24:MI'), 'who', acc.login_id, 'role', acc.role_code,
                  'action', l.action, 'target', l.target, 'detail', l.detail) ORDER BY l.logged_at DESC), '[]')
                FROM (SELECT * FROM pbl4.activity_log ORDER BY logged_at DESC LIMIT 12) l
                JOIN pbl4.app_account acc USING (account_id))
    );
END $$;

CREATE FUNCTION pbl4.fn_admin_satisfaction(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    -- 실무자용으로 단순화: 진행한 프로그램의 실제 만족도와, 의심 응답(너무 빠르거나 모든 문항
    -- 같은 점수)을 빼고 다시 계산한 '예상 만족도'를 나란히. 실제 만족도 높은 순.
    RETURN json_build_object(
      'programs', (SELECT json_agg(json_build_object(
                       'name', program_name, 'n', response_count, 'rm', suspicious_count,
                       'raw', round(original_mean::NUMERIC, 2), 'filtered', round(filtered_mean::NUMERIC, 2),
                       'drop', round((original_mean - filtered_mean)::NUMERIC, 2),
                       'sus', round(100 * suspicious_ratio::NUMERIC, 1))
                       ORDER BY (original_mean - filtered_mean) DESC NULLS LAST)
                     FROM pbl4.mv_survey_summary WHERE response_count > 0)
    );
END $$;

CREATE FUNCTION pbl4.fn_admin_schedule(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    RETURN (
      SELECT json_agg(json_build_object(
          'name', o.program_name, 'no', o.session_no,
          'day', pbl4._day_label(o.session_date), 'time', to_char(o.start_time, 'HH24:MI'),
          'place', ps.location_name, 'cap', o.capacity, 'eligible', o.eligible,
          'conflict', round(100 * o.conflict_rate), 'near_exam', o.near_exam,
          'reg', (SELECT count(*) FROM pbl4.session_registration q
                   WHERE q.session_id = o.session_id AND q.status = 'REGISTERED'),
          'pred_now', round(r.cur_pred_attended),
          'best_day', pbl4._day_label(r.best_date), 'best_time', to_char(r.best_time, 'HH24:MI'),
          'best_conflict', round(100 * r.best_conflict_rate), 'pred_best', round(r.best_pred_attended),
          'gain', round(r.gain_attended),
          'factors', (SELECT json_agg(json_build_object('label', f.label, 'lost', round(f.lost_registrations))
                                      ORDER BY f.lost_registrations DESC)
                        FROM pbl3.p2_session_factor f
                       WHERE f.session_id = o.session_id AND abs(f.lost_registrations) >= 1
                         AND f.run_id = (SELECT max(run_id) FROM pbl3.p2_model_run)))
          ORDER BY o.session_date, o.start_time)
        FROM pbl3.v_session_overview o
        JOIN pbl3.program_session ps USING (session_id)
        LEFT JOIN pbl3.v_p2_recommendation r ON r.session_id = o.session_id
       WHERE o.session_status = 'SCHEDULED'
    );
END $$;

-- 프로그램 성과: 교육형 프로그램의 1차/2차/최종 시험 평균·표준편차 변화와 유지 검토 판정.
--   판정: 최종 평균 − 1차 평균(delta) 기준. delta>=+4 유지(향상), delta<=-2 검토(하향),
--         그 사이는 검토(변화 미미). 검토가 필요한 프로그램이 위로 오도록 delta 오름차순.
CREATE FUNCTION pbl4.fn_admin_outcome(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    -- 성적 시험을 운영한 교육형 프로그램의 성과 요약 목록: 성적 변화(delta·판정)에 더해
    -- 실제 만족도·투입 비용을 한 줄에 모아 관리자가 '유지 검토'를 종합 판단하게 한다.
    -- 단계별 성적 추세 그래프는 상세(fn_admin_outcome_detail)에서 본다. 검토 필요 순(delta 오름차순).
    RETURN json_build_object(
      'programs', (
        WITH st AS (
            SELECT e.program_id,
                   max(avg_score) FILTER (WHERE stage = 1) AS m1,
                   max(avg_score) FILTER (WHERE stage = 3) AS m3,
                   max(cnt)       FILTER (WHERE stage = 1) AS n1
              FROM (SELECT e.program_id, e.stage, avg(s.score) AS avg_score, count(*) AS cnt
                      FROM pbl4.program_exam e JOIN pbl4.program_exam_score s USING (exam_id)
                     GROUP BY e.program_id, e.stage) e
             GROUP BY e.program_id
        )
        SELECT coalesce(json_agg(json_build_object(
                   'program_id', st.program_id,
                   'name',       p.program_name,
                   'type',       pt.program_type_name,
                   'n',          st.n1,
                   'delta',      round((st.m3 - st.m1)::NUMERIC, 1),
                   'verdict',    CASE WHEN st.m3 - st.m1 >= 4 THEN '유지' ELSE '검토' END,
                   'reason',     CASE WHEN st.m3 - st.m1 >= 4  THEN '성적 향상'
                                      WHEN st.m3 - st.m1 <= -2 THEN '성적 하향'
                                      ELSE '변화 미미' END,
                   'sat',        round(ss.filtered_mean::NUMERIC, 2),
                   'cost',       c.approved_cost,
                   'cost_per',   round(c.cost_per_attendance))
                   ORDER BY st.m3 - st.m1 ASC), '[]')
          FROM st
          JOIN pbl3.program p USING (program_id)
          JOIN pbl3.program_type pt USING (program_type_code)
          LEFT JOIN pbl4.mv_survey_summary ss USING (program_id)
          LEFT JOIN pbl3.v_program_cost c  USING (program_id)
      )
    );
END $$;

-- 프로그램 성과 상세: 단계별 성적 추세(그래프용)에 만족도·비용을 함께 묶어 분석용으로 제공.
CREATE FUNCTION pbl4.fn_admin_outcome_detail(p_token UUID, p_program_id INT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; r JSON;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    SELECT json_build_object(
        'program_id', p.program_id,
        'name',       p.program_name,
        'type',       pt.program_type_name,
        'period',     to_char(min(ps.session_date), 'YYYY-MM-DD') || ' ~ ' || to_char(max(ps.session_date), 'YYYY-MM-DD'),
        'stages', (SELECT json_agg(json_build_object(
                       'stage', x.stage, 'name', x.exam_name,
                       'date', to_char(x.exam_date, 'YYYY-MM-DD'),
                       'mean', round(x.m, 1), 'sd', round(x.sd, 1),
                       'hi',   round(least(100, x.m + x.sd), 1),
                       'lo',   round(greatest(0, x.m - x.sd), 1),
                       'n',    x.n) ORDER BY x.stage)
                     FROM (SELECT e.stage, e.exam_name, e.exam_date,
                                  avg(s.score) AS m, coalesce(stddev_samp(s.score), 0) AS sd, count(*) AS n
                             FROM pbl4.program_exam e JOIN pbl4.program_exam_score s USING (exam_id)
                            WHERE e.program_id = p.program_id
                            GROUP BY e.stage, e.exam_name, e.exam_date) x),
        'sat', (SELECT json_build_object('raw', round(original_mean::NUMERIC, 2),
                       'filtered', round(filtered_mean::NUMERIC, 2),
                       'sus', round(100 * suspicious_ratio::NUMERIC, 1), 'n', response_count)
                  FROM pbl4.mv_survey_summary WHERE program_id = p.program_id),
        'cost', (SELECT json_build_object('approved', approved_cost, 'attendees', unique_attendees,
                       'per_attendance', round(cost_per_attendance),
                       'per_satisfied', round(cost_per_satisfied))
                   FROM pbl3.v_program_cost WHERE program_id = p.program_id)
      )
      INTO r
      FROM pbl3.program p
      JOIN pbl3.program_type pt USING (program_type_code)
      JOIN pbl3.program_session ps USING (program_id)
     WHERE p.program_id = p_program_id
     GROUP BY p.program_id, p.program_name, pt.program_type_name;
    IF r IS NULL THEN RETURN json_build_object('error', '프로그램을 찾을 수 없습니다.'); END IF;
    RETURN r;
END $$;

CREATE FUNCTION pbl4.fn_admin_student(p_token UUID, p_student_no TEXT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    IF NOT EXISTS (SELECT 1 FROM pbl3.student WHERE student_no = 'P3' || btrim(p_student_no)) THEN
        RETURN json_build_object('error', '없는 학번입니다.');
    END IF;
    INSERT INTO pbl4.activity_log (account_id, action, target) VALUES (a.account_id, 'VIEW_STUDENT', p_student_no);
    RETURN pbl4._student_payload('P3' || btrim(p_student_no));
END $$;

CREATE FUNCTION pbl4.fn_admin_refresh(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    REFRESH MATERIALIZED VIEW pbl4.mv_survey_summary;
    INSERT INTO pbl4.activity_log (account_id, action, target) VALUES (a.account_id, 'REFRESH', '만족도 요약');
    RETURN json_build_object('ok', TRUE, 'msg', '만족도 요약을 다시 계산했습니다.');
END $$;

-- 프로그램 등록 화면: 웹에서 등록한 프로그램 목록 + 유형 목록
CREATE FUNCTION pbl4.fn_admin_programs(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    RETURN json_build_object(
      'total', (SELECT count(*) FROM pbl3.program),
      'registered', (SELECT coalesce(json_agg(json_build_object(
                         'name', p.program_name, 'type', t.program_type_name, 'cap', p.capacity,
                         'org', p.organizer, 'at', to_char(r.registered_at, 'MM/DD HH24:MI'),
                         'by', acc.login_id) ORDER BY r.registered_at DESC), '[]')
                       FROM pbl4.program_registration r
                       JOIN pbl3.program p USING (program_id)
                       JOIN pbl3.program_type t USING (program_type_code)
                       JOIN pbl4.app_account acc ON acc.account_id = r.registered_by),
      -- 일정 추천: 참여 예측 모델(p2_slot_forecast)에서 시간대별 기대 출석.
      --   times = 시간대 목록(시작~종료, 전체 평균 기대 출석 순). 종료는 2시간 세션 가정.
      --   grid = 요일×시간대 기대 출석(화면에서 선택 시간대에 맞춰 요일별로 표시).
      'times', (SELECT coalesce(json_agg(json_build_object(
                          'time', to_char(st, 'HH24:MI'),
                          'end',  to_char(st + INTERVAL '2 hour', 'HH24:MI'),
                          'exp',  round(e::NUMERIC, 0)) ORDER BY e DESC), '[]')
                  FROM (SELECT start_time AS st, avg(predicted_attended) AS e
                          FROM pbl3.p2_slot_forecast GROUP BY 1) a),
      'grid', (SELECT coalesce(json_object_agg(k, v), '{}')
                 FROM (SELECT weekday_iso || '_' || to_char(start_time, 'HH24:MI') AS k,
                              round(avg(predicted_attended)) AS v
                         FROM pbl3.p2_slot_forecast GROUP BY 1) g),
      -- 달력: 이번 달 1일부터 약 4개월(월 단위로 넘겨 봄)치 날짜별 요일·시험기간 여부(fn_near_exam).
      'cal', (SELECT json_agg(json_build_object(
                       'd', to_char(d::DATE, 'YYYY-MM-DD'),
                       'wd', extract(isodow FROM d)::INT,
                       'exam', pbl3.fn_near_exam(d::DATE)) ORDER BY d)
                FROM generate_series(date_trunc('month', current_date),
                                     date_trunc('month', current_date) + INTERVAL '4 month' - INTERVAL '1 day',
                                     interval '1 day') g(d))
    );
END $$;

-- 프로그램 등록: pbl3.program 에 넣고 pbl4.program_registration 에 기록
CREATE FUNCTION pbl4.fn_admin_create_program(p_token UUID, p_name TEXT, p_type TEXT,
                                             p_capacity INT, p_organizer TEXT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; v_id INT; v_name TEXT := btrim(coalesce(p_name, ''));
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    IF v_name = '' THEN RETURN json_build_object('ok', FALSE, 'msg', '프로그램 이름을 입력하세요.'); END IF;
    IF NOT EXISTS (SELECT 1 FROM pbl3.program_type WHERE program_type_code = p_type) THEN
        RETURN json_build_object('ok', FALSE, 'msg', '프로그램 유형을 선택하세요.');
    END IF;
    IF coalesce(p_capacity, 0) <= 0 OR p_capacity > 1000 THEN
        RETURN json_build_object('ok', FALSE, 'msg', '정원을 1~1000 사이로 입력하세요.');
    END IF;

    INSERT INTO pbl3.program (program_type_code, program_name, program_date, organizer, capacity, series_key)
    VALUES (p_type, v_name, current_date, nullif(btrim(coalesce(p_organizer, '')), ''), p_capacity,
            'WEB_' || to_char(now(), 'YYYYMMDDHH24MISSMS'))
    RETURNING program_id INTO v_id;

    INSERT INTO pbl4.program_registration (program_id, registered_by) VALUES (v_id, a.account_id);
    INSERT INTO pbl4.activity_log (account_id, action, target) VALUES (a.account_id, 'CREATE_PROGRAM', v_name);
    RETURN json_build_object('ok', TRUE, 'msg', '"' || v_name || '" 프로그램을 등록했습니다.');
END $$;

-- ---------------------------------------------------------------------------
-- 관리자: 예산 관리 (세목 편성·한도, 지출 등록·승인)
--   세목 집행 = pbl3.expenditure(승인) + pbl4.expense_request(승인)
-- ---------------------------------------------------------------------------
-- 세목별 집행액(원천 2개 합산)을 돌려주는 내부 헬퍼
CREATE FUNCTION pbl4._item_used(p_item TEXT, p_year INT) RETURNS BIGINT
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
    SELECT coalesce((SELECT sum(amount) FROM pbl3.expenditure
                      WHERE budget_item_code = p_item AND status = 'APPROVED'), 0)
         + coalesce((SELECT sum(amount) FROM pbl4.expense_request
                      WHERE item_code = p_item AND fiscal_year = p_year AND status = 'APPROVED'), 0)
$$;

CREATE FUNCTION pbl4.fn_admin_finance(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    RETURN json_build_object(
      'year', 2026,
      'items', (SELECT coalesce(json_agg(json_build_object(
                    'code', bp.item_code, 'name', bi.item_name,
                    'initial', bp.initial_amount, 'limit', bp.limit_amount, 'confirmed', bp.confirmed,
                    'used', pbl4._item_used(bp.item_code, 2026),
                    'remain', bp.limit_amount - pbl4._item_used(bp.item_code, 2026),
                    'rate', CASE WHEN bp.limit_amount > 0
                                 THEN round(100.0 * pbl4._item_used(bp.item_code, 2026) / bp.limit_amount) ELSE 0 END)
                    ORDER BY bp.limit_amount DESC), '[]')
                  FROM pbl4.budget_plan bp JOIN pbl3.budget_item bi USING (item_code)
                 WHERE bp.fiscal_year = 2026),
      'pending', (SELECT coalesce(json_agg(json_build_object(
                     'id', er.request_id, 'date', to_char(er.expense_date, 'YYYY.MM.DD'),
                     'subject', er.subject_type, 'item', bi.item_name, 'item_code', er.item_code,
                     'prof', acc.display_name, 'amount', er.amount, 'desc', er.description,
                     'limit', bp.limit_amount, 'used', pbl4._item_used(er.item_code, 2026),
                     'over', pbl4._item_used(er.item_code, 2026) + er.amount > bp.limit_amount)
                     ORDER BY er.expense_date), '[]')
                   FROM pbl4.expense_request er
                   JOIN pbl3.budget_item bi USING (item_code)
                   JOIN pbl4.budget_plan bp ON bp.item_code = er.item_code AND bp.fiscal_year = er.fiscal_year
                   LEFT JOIN pbl4.app_account acc ON acc.account_id = er.prof_account_id
                  WHERE er.status = 'REQUESTED' AND er.fiscal_year = 2026),
      'recent', (SELECT coalesce(json_agg(json_build_object(
                     'date', to_char(er.expense_date, 'YYYY.MM.DD'), 'subject', er.subject_type,
                     'item', bi.item_name, 'prof', acc.display_name, 'amount', er.amount,
                     'desc', er.description, 'status', er.status) ORDER BY er.reviewed_at DESC NULLS LAST, er.request_id DESC), '[]')
                   FROM (SELECT * FROM pbl4.expense_request WHERE status <> 'REQUESTED' AND fiscal_year = 2026
                          ORDER BY reviewed_at DESC NULLS LAST, request_id DESC LIMIT 10) er
                   JOIN pbl3.budget_item bi USING (item_code)
                   LEFT JOIN pbl4.app_account acc ON acc.account_id = er.prof_account_id),
      'profs', (SELECT json_agg(json_build_object('id', account_id, 'name', display_name) ORDER BY login_id)
                  FROM pbl4.app_account WHERE role_code = 'PROFESSOR')
    );
END $$;

CREATE FUNCTION pbl4.fn_admin_budget_set(p_token UUID, p_item TEXT, p_initial BIGINT, p_limit BIGINT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; v_name TEXT;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    SELECT item_name INTO v_name FROM pbl3.budget_item WHERE item_code = p_item;
    IF NOT FOUND THEN RETURN json_build_object('ok', FALSE, 'msg', '없는 세목입니다.'); END IF;
    IF coalesce(p_initial, -1) < 0 OR coalesce(p_limit, -1) < 0 THEN
        RETURN json_build_object('ok', FALSE, 'msg', '금액은 0 이상이어야 합니다.');
    END IF;
    INSERT INTO pbl4.budget_plan (fiscal_year, item_code, initial_amount, limit_amount, confirmed, confirmed_at)
    VALUES (2026, p_item, p_initial, p_limit, TRUE, now())
    ON CONFLICT (fiscal_year, item_code)
    DO UPDATE SET initial_amount = p_initial, limit_amount = p_limit, confirmed = TRUE, confirmed_at = now();
    INSERT INTO pbl4.activity_log (account_id, action, target, detail)
    VALUES (a.account_id, 'BUDGET_SET', v_name, '한도 ' || to_char(p_limit, 'FM999,999,999') || '원');
    RETURN json_build_object('ok', TRUE, 'msg', v_name || ' 편성을 확정했습니다.');
END $$;

CREATE FUNCTION pbl4.fn_admin_expense_create(p_token UUID, p_date DATE, p_subject TEXT, p_item TEXT,
                                             p_prof INT, p_amount BIGINT, p_desc TEXT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; v_prof INT := p_prof;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    IF p_subject NOT IN ('전임교원', '사업단', '외부기관') THEN
        RETURN json_build_object('ok', FALSE, 'msg', '주체 구분을 선택하세요.'); END IF;
    IF NOT EXISTS (SELECT 1 FROM pbl3.budget_item WHERE item_code = p_item) THEN
        RETURN json_build_object('ok', FALSE, 'msg', '세목을 선택하세요.'); END IF;
    IF coalesce(p_amount, 0) <= 0 THEN
        RETURN json_build_object('ok', FALSE, 'msg', '지출 금액을 입력하세요.'); END IF;
    IF p_subject = '전임교원' THEN
        IF v_prof IS NULL OR NOT EXISTS (SELECT 1 FROM pbl4.app_account WHERE account_id = v_prof AND role_code = 'PROFESSOR') THEN
            RETURN json_build_object('ok', FALSE, 'msg', '전임교원 지출은 지출교수를 선택하세요.'); END IF;
    ELSE
        v_prof := NULL;   -- 교원이 아니면 지출교수는 비움
    END IF;
    IF p_date IS NULL OR p_date > current_date THEN
        RETURN json_build_object('ok', FALSE, 'msg', '지출일자가 올바르지 않습니다.'); END IF;

    INSERT INTO pbl4.expense_request
        (fiscal_year, expense_date, subject_type, item_code, prof_account_id, amount, description, requested_by)
    VALUES (2026, p_date, p_subject, p_item, v_prof, p_amount, nullif(btrim(coalesce(p_desc, '')), ''), a.account_id);
    INSERT INTO pbl4.activity_log (account_id, action, target, detail)
    VALUES (a.account_id, 'EXPENSE_NEW', (SELECT item_name FROM pbl3.budget_item WHERE item_code = p_item),
            to_char(p_amount, 'FM999,999,999') || '원');
    RETURN json_build_object('ok', TRUE, 'msg', '지출을 등록했습니다. 아래 대기 목록에서 승인/반려하세요.');
END $$;

CREATE FUNCTION pbl4.fn_admin_expense_decide(p_token UUID, p_id INT, p_approve BOOLEAN, p_note TEXT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; v_item TEXT; v_amt BIGINT; v_name TEXT;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    SELECT item_code, amount INTO v_item, v_amt FROM pbl4.expense_request
     WHERE request_id = p_id AND status = 'REQUESTED' FOR UPDATE;
    IF NOT FOUND THEN RETURN json_build_object('ok', FALSE, 'msg', '이미 처리되었거나 없는 지출입니다.'); END IF;
    SELECT item_name INTO v_name FROM pbl3.budget_item WHERE item_code = v_item;
    UPDATE pbl4.expense_request
       SET status = CASE WHEN p_approve THEN 'APPROVED' ELSE 'REJECTED' END,
           reviewed_by = a.account_id, reviewed_at = now(), review_note = nullif(btrim(coalesce(p_note, '')), '')
     WHERE request_id = p_id;
    INSERT INTO pbl4.activity_log (account_id, action, target, detail)
    VALUES (a.account_id, CASE WHEN p_approve THEN 'EXPENSE_OK' ELSE 'EXPENSE_NO' END, v_name,
            to_char(v_amt, 'FM999,999,999') || '원');
    RETURN json_build_object('ok', TRUE, 'msg', v_name || ' 지출을 ' || CASE WHEN p_approve THEN '승인' ELSE '반려' END || '했습니다.');
END $$;

-- ---------------------------------------------------------------------------
-- 권한: 함수는 기본으로 PUBLIC 실행 가능이라 먼저 모두 막고 역할별로 연다
-- ---------------------------------------------------------------------------
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA pbl4 FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA pbl4 FROM PUBLIC;
GRANT USAGE ON SCHEMA pbl4 TO web_guest, web_student, web_professor, web_admin;

GRANT EXECUTE ON FUNCTION pbl4.fn_home(), pbl4.fn_login(TEXT, TEXT), pbl4.fn_logout(UUID)
    TO web_guest, web_student, web_professor, web_admin;
GRANT EXECUTE ON FUNCTION pbl4.fn_student_home(UUID), pbl4.fn_student_apply(UUID, INT),
                          pbl4.fn_student_cancel(UUID, INT) TO web_student;
GRANT EXECUTE ON FUNCTION pbl4.fn_prof_budget(UUID) TO web_professor;
GRANT EXECUTE ON FUNCTION pbl4.fn_admin_overview(UUID), pbl4.fn_admin_satisfaction(UUID),
                          pbl4.fn_admin_schedule(UUID), pbl4.fn_admin_outcome(UUID),
                          pbl4.fn_admin_outcome_detail(UUID, INT),
                          pbl4.fn_admin_student(UUID, TEXT), pbl4.fn_admin_refresh(UUID),
                          pbl4.fn_admin_programs(UUID),
                          pbl4.fn_admin_create_program(UUID, TEXT, TEXT, INT, TEXT),
                          pbl4.fn_admin_finance(UUID),
                          pbl4.fn_admin_budget_set(UUID, TEXT, BIGINT, BIGINT),
                          pbl4.fn_admin_expense_create(UUID, DATE, TEXT, TEXT, INT, BIGINT, TEXT),
                          pbl4.fn_admin_expense_decide(UUID, INT, BOOLEAN, TEXT) TO web_admin;
