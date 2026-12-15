\encoding UTF8
-- BEGIN 직후 불러오는 임시 검사 함수. ROLLBACK으로 제거한다.
-- t_check: 조건, t_expect_ok: 성공, t_expect_error: SQLSTATE 검사(NULL은 모든 오류 허용).

CREATE TEMP TABLE t_result (
    no      serial PRIMARY KEY,
    item    text    NOT NULL,
    pass    boolean NOT NULL,
    detail  text
) ON COMMIT DROP;

CREATE FUNCTION pg_temp.t_check(p_item text, p_ok boolean, p_detail text DEFAULT NULL)
RETURNS void AS $f$
BEGIN
    INSERT INTO t_result (item, pass, detail)
    VALUES (p_item, COALESCE(p_ok, false), p_detail);
END;
$f$ LANGUAGE plpgsql;

CREATE FUNCTION pg_temp.t_expect_error(p_item text, p_sql text, p_state text)
RETURNS void AS $f$
DECLARE
    v_state text;
    v_msg   text;
    v_con   text;
BEGIN
    BEGIN
        EXECUTE p_sql;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE,
                                v_msg   = MESSAGE_TEXT,
                                v_con   = CONSTRAINT_NAME;
        INSERT INTO t_result (item, pass, detail)
        VALUES (p_item,
                p_state IS NULL OR v_state = p_state,
                format('거부 [%s]%s %s',
                       v_state,
                       CASE WHEN COALESCE(v_con, '') <> '' THEN ' ' || v_con ELSE '' END,
                       v_msg)
                || CASE WHEN p_state IS NOT NULL AND v_state <> p_state
                        THEN format(' (기대 %s)', p_state) ELSE '' END);
        RETURN;
    END;
    INSERT INTO t_result (item, pass, detail)
    VALUES (p_item, false, '거부되지 않고 실행됨 (기대 ' || COALESCE(p_state, '에러') || ')');
END;
$f$ LANGUAGE plpgsql;

CREATE FUNCTION pg_temp.t_expect_ok(p_item text, p_sql text)
RETURNS void AS $f$
DECLARE
    v_state text;
    v_msg   text;
BEGIN
    BEGIN
        EXECUTE p_sql;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
        INSERT INTO t_result (item, pass, detail)
        VALUES (p_item, false, format('실패 [%s] %s', v_state, v_msg));
        RETURN;
    END;
    INSERT INTO t_result (item, pass, detail) VALUES (p_item, true, '정상 실행');
END;
$f$ LANGUAGE plpgsql;
