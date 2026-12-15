-- 분석용 계정의 뷰 조회 권한과 업무 테이블 접근 차단 검사.
-- 분석용 뷰는 조회 가능하고, 연락처·로그 등 업무 테이블은 직접 조회할 수 없어야 한다.

\set ON_ERROR_STOP on
\encoding UTF8
BEGIN;
\ir _helpers.sql

-- analytics_reader로 SELECT를 실행해 행 수 또는 SQLSTATE를 검사한다.
CREATE FUNCTION pg_temp.t_as_reader(p_item text, p_sql text, p_state text)
RETURNS void AS $f$
DECLARE
    v_cnt   bigint;
    v_state text;
    v_msg   text;
BEGIN
    BEGIN
        EXECUTE 'SET LOCAL ROLE analytics_reader';
        EXECUTE 'SELECT count(*) FROM (' || p_sql || ') q' INTO v_cnt;
        EXECUTE 'RESET ROLE';
    EXCEPTION WHEN OTHERS THEN
        -- 블록이 취소되면서 계정 전환도 함께 되돌려진다
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        -- 허용 SQLSTATE가 여러 개면 '42501|42883'처럼 |로 구분한다.
        INSERT INTO t_result (item, pass, detail)
        VALUES (p_item, p_state IS NOT NULL AND v_state = ANY (string_to_array(p_state, '|')),
                format('거부 [%s] %s', v_state, v_msg)
                || CASE WHEN p_state IS NULL THEN ' (기대: 조회 성공)' ELSE '' END);
        RETURN;
    END;
    INSERT INTO t_result (item, pass, detail)
    VALUES (p_item, p_state IS NULL,
            format('조회 성공 %s행', v_cnt)
            || CASE WHEN p_state IS NOT NULL THEN format(' (기대: %s 거부)', p_state) ELSE '' END);
END;
$f$ LANGUAGE plpgsql;

DO $t$
DECLARE
    v_ok   boolean;
    v_txt  text;
    v_app  bigint;
BEGIN
    SELECT count(*) = 1 AND NOT bool_or(rolcanlogin),
           format('존재=%s 로그인=%s', count(*) = 1, bool_or(rolcanlogin))
      INTO v_ok, v_txt
      FROM pg_roles WHERE rolname = 'analytics_reader';
    PERFORM pg_temp.t_check('1. analytics_reader 존재, 직접 로그인 불가(NOLOGIN)',
        v_ok, v_txt);

    PERFORM pg_temp.t_as_reader('2. [분석계정] 학생 특성 뷰 조회',
        'SELECT dept_code, grade, approved_mileage, topcit_latest_score FROM analytics.v_student_features', NULL);
    PERFORM pg_temp.t_as_reader('3. [분석계정] 만족도 집계 뷰 조회',
        'SELECT * FROM analytics.v_satisfaction_summary', NULL);
    PERFORM pg_temp.t_as_reader('4. [분석계정] 최신 완료 응답 뷰 조회',
        'SELECT response_id, survey_id, grade FROM analytics.v_survey_response_final', NULL);

    PERFORM pg_temp.t_as_reader('5. [분석계정] 학생 연락처 직접 조회',
        'SELECT phone_number, email FROM public.student', '42501');
    PERFORM pg_temp.t_as_reader('6. [분석계정] 사용자 계정(비밀번호 해시) 조회',
        'SELECT login_id, password_hash FROM public.app_user', '42501');
    PERFORM pg_temp.t_as_reader('7. [분석계정] 변경 로그 조회',
        'SELECT * FROM public.change_log', '42501');
    PERFORM pg_temp.t_as_reader('8. [분석계정] 학생정보 변경 요청 조회',
        'SELECT * FROM public.student_info_change_request', '42501');
    PERFORM pg_temp.t_as_reader('9. [분석계정] 만족도 주관식 원문 조회',
        'SELECT text_answer FROM public.survey_response_detail', '42501');

    -- 함수 우회는 스키마 접근에 따라 42883 또는 42501로 거부될 수 있다.
    SELECT application_id INTO v_app FROM mileage_application WHERE status = 'PENDING' LIMIT 1;
    IF v_app IS NOT NULL THEN
        PERFORM pg_temp.t_as_reader('10. [분석계정] 업무 함수로 마일리지 승인 시도',
            format('SELECT fn_approve_mileage_application(%s, %L)', v_app, '90000001'), '42501|42883');
    ELSE
        PERFORM pg_temp.t_check('10. [분석계정] 업무 함수 우회 - 대기 신청 없음, 건너뜀', true, 'seed 미적용');
    END IF;

    SELECT string_agg(table_name || '.' || column_name, ', ') INTO v_txt
      FROM information_schema.columns
     WHERE table_schema = 'analytics'
       AND column_name IN ('user_name', 'phone_number', 'email', 'sms_opt_in',
                           'password_hash', 'login_id', 'text_answer');
    PERFORM pg_temp.t_check('11. 분석 뷰에 성명·연락처·계정·주관식 원문 컬럼 없음',
        v_txt IS NULL, COALESCE(v_txt, '없음'));

    PERFORM pg_temp.t_check('12. 학생 특성 뷰 행 수 = 학생 수',
        (SELECT count(*) FROM analytics.v_student_features) = (SELECT count(*) FROM student),
        format('뷰 %s / 학생 %s',
               (SELECT count(*) FROM analytics.v_student_features), (SELECT count(*) FROM student)));

    PERFORM pg_temp.t_check('13. 뷰 승인 마일리지 = student.cumulative_mileage (전 학생)',
        NOT EXISTS (SELECT 1 FROM analytics.v_student_features f
                      JOIN student s ON s.student_no = f.student_no
                     WHERE f.approved_mileage <> s.cumulative_mileage));

    PERFORM pg_temp.t_check('14. 최신 완료 응답 수 = 완료 응답이 있는 (조사, 학생) 수',
        (SELECT count(*) FROM analytics.v_survey_response_final)
        = (SELECT count(*) FROM (SELECT DISTINCT survey_id, student_no
                                    FROM survey_response WHERE is_completed) x),
        format('뷰 %s', (SELECT count(*) FROM analytics.v_survey_response_final)));

    SELECT round(sum(score_sum)::numeric / NULLIF(sum(score_count), 0), 2) =
           (SELECT round(avg(d.score), 2)
              FROM survey_response_detail d
              JOIN survey_question q ON q.question_id = d.question_id
             WHERE q.question_type = 'SCALE'
               AND d.response_id IN (SELECT response_id FROM analytics.v_survey_response_final)),
           format('뷰 %s / 원본 %s',
                  round(sum(score_sum)::numeric / NULLIF(sum(score_count), 0), 2),
                  (SELECT round(avg(d.score), 2)
                     FROM survey_response_detail d
                     JOIN survey_question q ON q.question_id = d.question_id
                    WHERE q.question_type = 'SCALE'
                      AND d.response_id IN (SELECT response_id FROM analytics.v_survey_response_final)))
      INTO v_ok, v_txt
      FROM analytics.v_satisfaction_summary;
    PERFORM pg_temp.t_check('15. 집계 뷰 전체 평균(합계/개수) = 원본 직접 계산 평균',
        COALESCE(v_ok, true), v_txt);

    PERFORM pg_temp.t_check('16. 테스트 후 현재 계정이 원래 계정',
        current_user <> 'analytics_reader', 'current_user = ' || current_user);
    PERFORM pg_temp.t_as_reader('17. [분석계정] 분석 뷰의 원본 학번 조회 차단',
        'SELECT student_no FROM analytics.v_student_features', '42501');
END;
$t$;

\ir _report.sql
ROLLBACK;
