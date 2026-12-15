\encoding UTF8
\set ON_ERROR_STOP on
-- 신원은 DBA가 연결한 SESSION_USER로 판정하며 입력 ID·GUC는 신뢰하지 않는다.
DO $$ BEGIN
    IF NOT EXISTS(SELECT FROM pg_roles WHERE rolname='swknu_app') THEN
        CREATE ROLE swknu_app NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS;
    END IF;
    IF NOT EXISTS(SELECT FROM pg_roles WHERE rolname='swknu_executor') THEN
        CREATE ROLE swknu_executor NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS;
    END IF;
END $$;

CREATE TABLE IF NOT EXISTS public.db_principal (
    db_role NAME PRIMARY KEY,
    user_id VARCHAR(20) NOT NULL REFERENCES public.app_user(user_id),
    CONSTRAINT ck_principal_user_nonblank CHECK(user_id ~ '[^[:space:]]')
);
CREATE INDEX IF NOT EXISTS ix_db_principal_user ON public.db_principal(user_id);
COMMENT ON TABLE public.db_principal IS 'DBA-only mapping of authenticated SESSION_USER to app_user. Never editable by app roles';

REVOKE CREATE ON SCHEMA public FROM PUBLIC,swknu_app;
GRANT USAGE ON SCHEMA public TO swknu_app,swknu_executor;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC,swknu_app;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC,swknu_app;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC,swknu_app;
-- 새 함수도 명시적으로 실행 권한을 부여해야 한다.
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

GRANT SELECT ON ALL TABLES IN SCHEMA public TO swknu_executor;
GRANT USAGE,SELECT ON ALL SEQUENCES IN SCHEMA public TO swknu_executor;
GRANT INSERT ON public.student_info_change_request,public.mileage_application,
    public.expenditure,public.change_log TO swknu_executor;
GRANT UPDATE ON public.student,public.student_info_change_request,
    public.mileage_application,public.expenditure,public.initial_budget TO swknu_executor;
-- SELECT ... FOR SHARE에도 UPDATE 권한이 필요하다.
GRANT UPDATE(program_id) ON public.program,public.mileage_criteria TO swknu_executor;
GRANT UPDATE(score_id) ON public.topcit_score TO swknu_executor;
GRANT UPDATE(criteria_id) ON public.topcit_mileage_criteria TO swknu_executor;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO swknu_executor;

CREATE OR REPLACE FUNCTION public.fn_session_actor() RETURNS TEXT
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
    SELECT d.user_id::text FROM public.db_principal d
      JOIN public.app_user u ON u.user_id=d.user_id
     WHERE d.db_role=session_user AND u.is_active
$$;
ALTER FUNCTION public.fn_session_actor() OWNER TO swknu_executor;

CREATE OR REPLACE FUNCTION public.fn_assert_actor(p_user_id TEXT) RETURNS VOID
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
    -- SESSION_USER가 슈퍼유저인 유지보수·시드 세션만 예외로 둔다.
    IF EXISTS(SELECT FROM pg_roles WHERE rolname=session_user AND rolsuper) THEN RETURN; END IF;
    IF p_user_id IS NULL OR public.fn_session_actor() IS DISTINCT FROM p_user_id THEN
        RAISE EXCEPTION '인증된 사용자와 처리자가 일치하지 않거나 비활성 계정입니다' USING ERRCODE='42501';
    END IF;
END $$;
ALTER FUNCTION public.fn_assert_actor(TEXT) OWNER TO swknu_executor;
REVOKE ALL ON FUNCTION public.fn_assert_actor(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_assert_actor(TEXT) TO swknu_executor;

CREATE OR REPLACE FUNCTION public.fn_actor_has_permission(p_code TEXT) RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
    SELECT EXISTS(SELECT FROM public.user_role ur
      JOIN public.role_permission rp USING(role_id)
      JOIN public.permission p USING(permission_id)
     WHERE ur.user_id=public.fn_session_actor() AND p.permission_code=p_code)
$$;
ALTER FUNCTION public.fn_actor_has_permission(TEXT) OWNER TO swknu_executor;

CREATE OR REPLACE FUNCTION public.fn_can_read_student(p_student TEXT,p_self TEXT,p_all TEXT) RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
    SELECT (p_student=public.fn_session_actor() AND public.fn_actor_has_permission(p_self))
        OR public.fn_actor_has_permission(p_all)
$$;
ALTER FUNCTION public.fn_can_read_student(TEXT,TEXT,TEXT) OWNER TO swknu_executor;
GRANT EXECUTE ON FUNCTION public.fn_session_actor(),public.fn_actor_has_permission(TEXT),
    public.fn_can_read_student(TEXT,TEXT,TEXT) TO swknu_app;
REVOKE ALL ON FUNCTION public.fn_session_actor(),public.fn_actor_has_permission(TEXT),
    public.fn_can_read_student(TEXT,TEXT,TEXT) FROM PUBLIC;

-- 업무 함수 소유자는 제한된 실행 역할이다. 앱 로그인에 이 역할을 부여하지 않는다.
-- pg_temp를 마지막에 두어 임시 객체의 이름 가로채기를 막는다.
DO $$ DECLARE r RECORD;
BEGIN
    FOR r IN SELECT p.oid::regprocedure AS signature FROM pg_proc p
      JOIN pg_namespace n ON n.oid=p.pronamespace
     WHERE n.nspname='public' AND p.proname=ANY(ARRAY[
        'fn_create_student_info_change_request','fn_approve_student_info_change','fn_reject_student_info_change',
        'fn_create_mileage_application','fn_approve_mileage_application','fn_reject_mileage_application',
        'fn_cancel_mileage_application','fn_revoke_mileage_application',
        'fn_create_expenditure','fn_confirm_initial_budget','fn_approve_expenditure','fn_reject_expenditure'])
    LOOP
        EXECUTE format('ALTER FUNCTION %s SECURITY DEFINER',r.signature);
        EXECUTE format('ALTER FUNCTION %s SET search_path=pg_catalog,public,pg_temp',r.signature);
        EXECUTE format('ALTER FUNCTION %s OWNER TO swknu_executor',r.signature);
        EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO swknu_app',r.signature);
    END LOOP;
    FOR r IN SELECT tablename FROM pg_tables WHERE schemaname='public' AND tablename<>'db_principal'
    LOOP
        EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY',r.tablename);
        EXECUTE format('DROP POLICY IF EXISTS executor_access ON public.%I',r.tablename);
        EXECUTE format('CREATE POLICY executor_access ON public.%I TO swknu_executor USING(true) WITH CHECK(true)',r.tablename);
    END LOOP;
END $$;

GRANT SELECT ON public.student,public.student_info_change_request,public.topcit_score,
    public.mileage_application,public.attachment,public.change_log,public.initial_budget,
    public.expenditure,public.survey_response,public.survey_response_detail TO swknu_app;
GRANT SELECT ON public.user_role TO swknu_app;
DROP POLICY IF EXISTS app_read ON public.user_role;
CREATE POLICY app_read ON public.user_role FOR SELECT TO swknu_app
    USING(user_id=public.fn_session_actor() OR public.fn_actor_has_permission('ROLE_MANAGE'));
GRANT SELECT(user_id,user_name,user_type,is_active) ON public.app_user TO swknu_app;

DROP POLICY IF EXISTS app_read ON public.student;
CREATE POLICY app_read ON public.student FOR SELECT TO swknu_app
    USING(public.fn_can_read_student(student_no,'STUDENT_READ_SELF','STUDENT_READ_ALL'));
DROP POLICY IF EXISTS app_read ON public.app_user;
CREATE POLICY app_read ON public.app_user FOR SELECT TO swknu_app
    USING(public.fn_can_read_student(user_id,'STUDENT_READ_SELF','STUDENT_READ_ALL'));
DROP POLICY IF EXISTS app_read ON public.student_info_change_request;
CREATE POLICY app_read ON public.student_info_change_request FOR SELECT TO swknu_app
    USING(public.fn_can_read_student(student_no,'STUDENT_READ_SELF','STUDENT_READ_ALL'));
DROP POLICY IF EXISTS app_read ON public.topcit_score;
CREATE POLICY app_read ON public.topcit_score FOR SELECT TO swknu_app
    USING(public.fn_can_read_student(student_no,'TOPCIT_READ_SELF','TOPCIT_READ_ALL'));
DROP POLICY IF EXISTS app_read ON public.mileage_application;
CREATE POLICY app_read ON public.mileage_application FOR SELECT TO swknu_app
    USING(public.fn_can_read_student(student_no,'MILEAGE_READ_SELF','MILEAGE_READ_ALL'));
DROP POLICY IF EXISTS app_read ON public.attachment;
CREATE POLICY app_read ON public.attachment FOR SELECT TO swknu_app USING(EXISTS(
    SELECT FROM public.mileage_application a WHERE a.application_id=attachment.application_id));
DROP POLICY IF EXISTS app_read ON public.change_log;
CREATE POLICY app_read ON public.change_log FOR SELECT TO swknu_app USING(public.fn_actor_has_permission('CHANGE_LOG_READ'));
DROP POLICY IF EXISTS app_read ON public.initial_budget;
CREATE POLICY app_read ON public.initial_budget FOR SELECT TO swknu_app USING(public.fn_actor_has_permission('BUDGET_READ'));
DROP POLICY IF EXISTS app_read ON public.expenditure;
CREATE POLICY app_read ON public.expenditure FOR SELECT TO swknu_app USING(public.fn_actor_has_permission('BUDGET_READ'));
DROP POLICY IF EXISTS app_read ON public.survey_response;
CREATE POLICY app_read ON public.survey_response FOR SELECT TO swknu_app
    USING(public.fn_can_read_student(student_no,'SURVEY_RESPOND','SURVEY_READ'));
DROP POLICY IF EXISTS app_read ON public.survey_response_detail;
CREATE POLICY app_read ON public.survey_response_detail FOR SELECT TO swknu_app USING(EXISTS(
    SELECT FROM public.survey_response r WHERE r.response_id=survey_response_detail.response_id));

-- 개인정보 없는 기준정보는 인증된 사용자에게 조회만 허용한다.
DO $$ DECLARE t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY['college','campus','department','professor','budget_item',
        'expenditure_subject_type','academic_term','program_type','survey_question_category',
        'program','mileage_criteria','topcit_exam_round','topcit_mileage_criteria','survey','survey_question','budget_project',
        'role','permission','role_permission']
    LOOP
        EXECUTE format('GRANT SELECT ON public.%I TO swknu_app',t);
        EXECUTE format('DROP POLICY IF EXISTS app_reference ON public.%I',t);
        EXECUTE format('CREATE POLICY app_reference ON public.%I FOR SELECT TO swknu_app USING(public.fn_session_actor() IS NOT NULL)',t);
    END LOOP;
END $$;
REVOKE ALL ON public.db_principal FROM PUBLIC,swknu_app,analytics_reader;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM analytics_reader;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM analytics_reader;
