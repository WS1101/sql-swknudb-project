\encoding UTF8
\set ON_ERROR_STOP on
-- 22_pbl4_functions.sql : 웹 화면이 호출하는 함수 (모두 JSON 하나를 돌려준다)
--   공개      fn_home, fn_login, fn_logout
--   학생      fn_student_home, fn_student_apply, fn_student_cancel
--   교수      fn_prof_home, fn_prof_student
--   관리자    fn_admin_overview, fn_admin_satisfaction, fn_admin_schedule, fn_admin_budget,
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
-- 교수: 소속 학과 학생만
-- ---------------------------------------------------------------------------
CREATE FUNCTION pbl4.fn_prof_home(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; r JSON;
BEGIN
    a := pbl4._auth(p_token, 'PROFESSOR');
    WITH s AS (
        SELECT st.student_no, st.grade, st.enrollment_status, st.admission_type,
               coalesce(sum(v.attended_sessions), 0) AS att, coalesce(sum(v.mileage_est), 0) AS mil,
               (SELECT x.total_score FROM pbl4.topcit_score x JOIN pbl4.topcit_exam_round rr USING (round_id)
                 WHERE x.student_no = st.student_no ORDER BY rr.exam_date DESC LIMIT 1) AS topcit,
               (SELECT max(ps.session_date) FROM pbl3.program_participant pp JOIN pbl3.program_session ps USING (session_id)
                 WHERE pp.student_no = st.student_no AND pp.attendance_status = 'ATTENDED') AS last_att
          FROM pbl3.student st
          LEFT JOIN pbl3.v_student_term_activity v USING (student_no)
         WHERE st.dept_code = a.dept_code AND st.enrollment_status IN ('ENROLLED', 'ON_LEAVE')
         GROUP BY st.student_no, st.grade, st.enrollment_status, st.admission_type
    )
    SELECT json_build_object(
        'dept', (SELECT d.dept_name || ' (' || c.campus_name || ')' FROM pbl3.department d
                  JOIN pbl3.campus c USING (campus_code) WHERE d.dept_code = a.dept_code),
        'summary', json_build_object(
            'students', count(*), 'active', count(*) FILTER (WHERE att > 0),
            'avg_att', round(avg(att), 1), 'avg_topcit', round(avg(topcit))),
        'by_grade', (SELECT json_agg(json_build_object('grade', g.grade || '학년', 'n', g.n, 'avg', g.avg_att) ORDER BY g.grade)
                       FROM (SELECT grade, count(*) AS n, round(avg(att), 1) AS avg_att FROM s GROUP BY grade) g),
        'students', json_agg(json_build_object(
            'no', substr(student_no, 3), 'grade', grade || '학년',
            'status', CASE enrollment_status WHEN 'ON_LEAVE' THEN '휴학' ELSE '재학' END,
            'transfer', admission_type = 'TRANSFER',
            'att', att, 'mil', mil, 'topcit', topcit, 'last', to_char(last_att, 'YYYY.MM.DD'))
            ORDER BY att DESC, student_no))
      INTO r FROM s;
    RETURN r;
END $$;

CREATE FUNCTION pbl4.fn_prof_student(p_token UUID, p_student_no TEXT) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account; v_dept TEXT;
BEGIN
    a := pbl4._auth(p_token, 'PROFESSOR');
    SELECT dept_code INTO v_dept FROM pbl3.student WHERE student_no = 'P3' || btrim(p_student_no);
    IF NOT FOUND THEN RETURN json_build_object('error', '없는 학번입니다.'); END IF;
    IF v_dept <> a.dept_code THEN
        INSERT INTO pbl4.activity_log (account_id, action, target, detail)
        VALUES (a.account_id, 'DENIED', p_student_no, '다른 학과 학생 조회 시도');
        RETURN json_build_object('error', '소속 학과 학생만 조회할 수 있습니다.');
    END IF;
    INSERT INTO pbl4.activity_log (account_id, action, target) VALUES (a.account_id, 'VIEW_STUDENT', p_student_no);
    RETURN pbl4._student_payload('P3' || btrim(p_student_no));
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
    RETURN json_build_object(
      'total', (SELECT json_build_object('responses', sum(response_count), 'suspicious', sum(suspicious_count),
                       'raw', round((sum(original_mean * response_count) / sum(response_count))::NUMERIC, 2),
                       'filtered', round((sum(filtered_mean * (response_count - suspicious_count))
                                          / sum(response_count - suspicious_count))::NUMERIC, 2))
                  FROM pbl4.mv_survey_summary WHERE response_count > 0),
      'category', (SELECT json_agg(json_build_object('name', category_name, 'avg', avg_score) ORDER BY avg_score DESC)
                     FROM (SELECT category_name, round(avg(score_sum::NUMERIC / score_count), 2) AS avg_score
                             FROM pbl3.v_survey_insight_category GROUP BY 1) c),
      'programs', (SELECT json_agg(json_build_object(
                       'name', program_name, 'n', response_count,
                       'raw', round(original_mean::NUMERIC, 2), 'filtered', round(filtered_mean::NUMERIC, 2),
                       'sus', round(100 * suspicious_ratio::NUMERIC, 1)) ORDER BY filtered_mean DESC NULLS LAST)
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

CREATE FUNCTION pbl4.fn_admin_budget(p_token UUID) RETURNS JSON
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pbl3, pbl4 AS $$
DECLARE a pbl4.app_account;
BEGIN
    a := pbl4._auth(p_token, 'ADMIN');
    RETURN json_build_object(
      'types', (SELECT json_agg(json_build_object('type', t.type_name, 'cost', t.cost, 'sat', t.sat,
                                'per_sat', round(t.cost / nullif(t.sat, 0))) ORDER BY t.cost DESC)
                  FROM (SELECT pt.program_type_name AS type_name, sum(v.approved_cost) AS cost, sum(v.satisfied_attendees) AS sat
                          FROM pbl3.v_program_cost v JOIN pbl3.program_type pt USING (program_type_code)
                         GROUP BY 1) t),
      'programs', (SELECT json_agg(json_build_object(
                       'name', v.program_name, 'type', pt.program_type_name, 'cost', v.approved_cost,
                       'people', v.unique_attendees, 'sat', v.satisfied_attendees,
                       'avg', round(v.avg_satisfaction, 2),
                       'per_person', round(v.cost_per_unique_attendee), 'per_sat', round(v.cost_per_satisfied))
                       ORDER BY v.cost_per_satisfied DESC NULLS LAST)
                     FROM pbl3.v_program_cost v JOIN pbl3.program_type pt USING (program_type_code)
                    WHERE v.approved_cost > 0)
    );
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
GRANT EXECUTE ON FUNCTION pbl4.fn_prof_home(UUID), pbl4.fn_prof_student(UUID, TEXT) TO web_professor;
GRANT EXECUTE ON FUNCTION pbl4.fn_admin_overview(UUID), pbl4.fn_admin_satisfaction(UUID),
                          pbl4.fn_admin_schedule(UUID), pbl4.fn_admin_budget(UUID),
                          pbl4.fn_admin_student(UUID, TEXT), pbl4.fn_admin_refresh(UUID) TO web_admin;
