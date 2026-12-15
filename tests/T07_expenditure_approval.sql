-- 지출 등록·예산 확정·승인·반려 검사.

\encoding UTF8
BEGIN;

DO $$
DECLARE
    v_fail    INT := 0;
    v_role    INT;
    v_proj    INT;
    v_item    INT;
    e1        BIGINT;
    e2        BIGINT;
    e3        BIGINT;
    e4        BIGINT;
    v_status  TEXT;
    v_sum     NUMERIC;
    v_cnt     INT;
BEGIN
    INSERT INTO permission (permission_code, permission_name) VALUES
        ('BUDGET_MANAGE', '예산 관리'),
        ('EXPENDITURE_MANAGE', '지출 관리')
    ON CONFLICT (permission_code) DO NOTHING;

    INSERT INTO role (role_name, description)
    VALUES ('TEST_BUDGET_ROLE', '테스트용 예산 담당')
    RETURNING role_id INTO v_role;

    INSERT INTO role_permission (role_id, permission_id)
    SELECT v_role, permission_id FROM permission
     WHERE permission_code IN ('BUDGET_MANAGE', 'EXPENDITURE_MANAGE');

    INSERT INTO app_user (user_id, login_id, password_hash, user_name, user_type) VALUES
        ('99990001', 'test_budget_ok', crypt('test', gen_salt('bf')), '테스트권한있음', 'ADMIN'),
        ('99990002', 'test_budget_no', crypt('test', gen_salt('bf')), '테스트권한없음', 'ADMIN');
    INSERT INTO admin (staff_no) VALUES ('99990001'), ('99990002');
    INSERT INTO user_role (user_id, role_id) VALUES ('99990001', v_role);

    -- 사업, 예산항목, 최초예산(미확정), 교수
    INSERT INTO budget_project (project_year, project_phase, project_name, start_date, end_date)
    VALUES (2099, 99, '테스트 사업', '2099-01-01', '2099-12-31')
    RETURNING project_id INTO v_proj;

    INSERT INTO budget_item (item_code, item_name)
    VALUES ('TEST_ITEM', '테스트 항목')
    RETURNING budget_item_id INTO v_item;

    INSERT INTO initial_budget (project_id, budget_item_id, initial_amount,
                                expenditure_limit, created_by)
    VALUES (v_proj, v_item, 1000000, 1000000, '99990001');

    INSERT INTO professor (professor_id, professor_name) VALUES ('TESTPROF', '테스트교수');

    RAISE NOTICE '--- 준비 완료 ---';

    e1 := fn_create_expenditure(v_proj, v_item, '2099-03-01', 'MAJOR', 'TESTPROF',
                                300000, '테스트 지출 1', '99990001');
    SELECT status INTO v_status FROM expenditure WHERE expenditure_id = e1;
    IF v_status = 'PENDING' THEN
        RAISE NOTICE 'PASS 1. 지출 등록 → PENDING';
    ELSE
        RAISE NOTICE 'FAIL 1. 지출 등록 상태: %', v_status; v_fail := v_fail + 1;
    END IF;

    BEGIN
        PERFORM fn_approve_expenditure(e1, '99990001');
        RAISE NOTICE 'FAIL 2. 미확정 예산인데 승인됨'; v_fail := v_fail + 1;
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'PASS 2. 미확정 예산 승인 거부: %', SQLERRM;
    END;

    PERFORM fn_confirm_initial_budget(v_proj, v_item, '99990001');
    SELECT status INTO v_status FROM initial_budget
     WHERE project_id = v_proj AND budget_item_id = v_item;
    IF v_status = 'CONFIRMED' THEN
        RAISE NOTICE 'PASS 3. 최초예산 확정';
    ELSE
        RAISE NOTICE 'FAIL 3. 최초예산 상태: %', v_status; v_fail := v_fail + 1;
    END IF;

    PERFORM fn_approve_expenditure(e1, '99990001', '테스트 승인');
    SELECT status INTO v_status FROM expenditure WHERE expenditure_id = e1;
    SELECT count(*) INTO v_cnt FROM change_log
     WHERE target_type = 'expenditure' AND target_id = e1::text;
    IF v_status = 'APPROVED' AND v_cnt = 2 THEN
        RAISE NOTICE 'PASS 4. 지출 승인, 로그 2건';
    ELSE
        RAISE NOTICE 'FAIL 4. 상태 %, 로그 %건', v_status, v_cnt; v_fail := v_fail + 1;
    END IF;

    BEGIN
        PERFORM fn_approve_expenditure(e1, '99990001');
        RAISE NOTICE 'FAIL 5. 재승인됨'; v_fail := v_fail + 1;
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'PASS 5. 재승인 거부: %', SQLERRM;
    END;

    e2 := fn_create_expenditure(v_proj, v_item, '2099-04-01', 'MAJOR', 'TESTPROF',
                                600000, '테스트 지출 2', '99990001');
    PERFORM fn_approve_expenditure(e2, '99990001');
    SELECT status INTO v_status FROM expenditure WHERE expenditure_id = e2;
    IF v_status = 'APPROVED' THEN
        RAISE NOTICE 'PASS 6. 90%% 도달 승인 (바로 위에 경고 메시지가 있어야 함)';
    ELSE
        RAISE NOTICE 'FAIL 6. 상태: %', v_status; v_fail := v_fail + 1;
    END IF;

    e3 := fn_create_expenditure(v_proj, v_item, '2099-05-01', 'MAJOR', 'TESTPROF',
                                200000, '테스트 지출 3', '99990001');
    BEGIN
        PERFORM fn_approve_expenditure(e3, '99990001');
        RAISE NOTICE 'FAIL 7. 한도 초과인데 승인됨'; v_fail := v_fail + 1;
    EXCEPTION WHEN OTHERS THEN
        SELECT status INTO v_status FROM expenditure WHERE expenditure_id = e3;
        IF v_status = 'PENDING' THEN
            RAISE NOTICE 'PASS 7. 한도 초과 거부, 상태 PENDING 유지: %', SQLERRM;
        ELSE
            RAISE NOTICE 'FAIL 7. 거부됐지만 상태가 %', v_status; v_fail := v_fail + 1;
        END IF;
    END;

    BEGIN
        PERFORM fn_reject_expenditure(e3, '99990001', NULL);
        RAISE NOTICE 'FAIL 8-1. 사유 없이 반려됨'; v_fail := v_fail + 1;
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'PASS 8-1. 사유 없는 반려 거부: %', SQLERRM;
    END;

    PERFORM fn_reject_expenditure(e3, '99990001', '한도 초과로 반려');
    SELECT status INTO v_status FROM expenditure WHERE expenditure_id = e3;
    IF v_status = 'REJECTED' THEN
        RAISE NOTICE 'PASS 8-2. 반려 → REJECTED';
    ELSE
        RAISE NOTICE 'FAIL 8-2. 상태: %', v_status; v_fail := v_fail + 1;
    END IF;

    e4 := fn_create_expenditure(v_proj, v_item, '2099-06-01', 'MAJOR', 'TESTPROF',
                                50000, '테스트 지출 4', '99990001');
    BEGIN
        PERFORM fn_approve_expenditure(e4, '99990002');
        RAISE NOTICE 'FAIL 9. 권한 없는데 승인됨'; v_fail := v_fail + 1;
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = '42501' THEN
            RAISE NOTICE 'PASS 9. 권한 없음 거부: %', SQLERRM;
        ELSE
            RAISE NOTICE 'FAIL 9. 다른 이유로 거부: %', SQLERRM; v_fail := v_fail + 1;
        END IF;
    END;

    BEGIN
        PERFORM fn_create_expenditure(v_proj, v_item, '2100-01-01', 'MAJOR', 'TESTPROF',
                                      10000, '기간 밖 지출', '99990001');
        RAISE NOTICE 'FAIL 10. 기간 밖인데 등록됨'; v_fail := v_fail + 1;
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'PASS 10. 기간 밖 지출 거부: %', SQLERRM;
    END;

    BEGIN
        PERFORM fn_create_expenditure(v_proj, v_item, '2099-07-01', 'MAJOR', 'TESTPROF',
                                      0, '0원 지출', '99990001');
        RAISE NOTICE 'FAIL 11. 0원인데 등록됨'; v_fail := v_fail + 1;
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'PASS 11. 0원 지출 거부: %', SQLERRM;
    END;

    SELECT COALESCE(SUM(amount), 0) INTO v_sum FROM expenditure
     WHERE project_id = v_proj AND budget_item_id = v_item AND status = 'APPROVED';
    IF v_sum = 900000 THEN
        RAISE NOTICE 'PASS 12. 승인 합계 900,000 / 잔액 %', 1000000 - v_sum;
    ELSE
        RAISE NOTICE 'FAIL 12. 승인 합계: % (예상 900,000)', v_sum; v_fail := v_fail + 1;
    END IF;

    RAISE NOTICE '=== 결과: 실패 %건 ===', v_fail;
    IF v_fail>0 THEN RAISE EXCEPTION 'T07 failed: % assertions',v_fail; END IF;
END;
$$;

ROLLBACK;
