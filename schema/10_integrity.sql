\encoding UTF8
\set ON_ERROR_STOP on
-- 직접 SQL에도 업무 제약을 적용한다. 필수 문자열의 공백값은 거부하고 선택 의견은 허용한다.
DO $$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT table_schema, table_name, column_name
      FROM information_schema.columns
     WHERE table_schema = 'public' AND is_nullable = 'NO'
       AND data_type IN ('character varying', 'text')
       AND table_name IN (SELECT tablename FROM pg_tables WHERE schemaname='public')
    LOOP
        IF NOT EXISTS (SELECT FROM pg_constraint
                        WHERE conrelid=format('%I.%I',r.table_schema,r.table_name)::regclass
                          AND conname='ck_nonblank_'||r.column_name) THEN
            EXECUTE format('ALTER TABLE %I.%I ADD CONSTRAINT %I CHECK (%I ~ %L)',
                r.table_schema,r.table_name,'ck_nonblank_'||r.column_name,r.column_name,'[^[:space:]]');
        END IF;
    END LOOP;
END $$;

DO $$ BEGIN
    IF NOT EXISTS (SELECT FROM pg_constraint WHERE conrelid='public.student_info_change_request'::regclass AND conname='ck_sicr_value_length') THEN
        ALTER TABLE public.student_info_change_request ADD CONSTRAINT ck_sicr_value_length CHECK (
            (field_name='phone_number' AND length(new_value)<=20)
         OR (field_name='email' AND length(new_value)<=100)
         OR (field_name='sms_opt_in' AND new_value IN ('true','false')));
        ALTER TABLE public.student_info_change_request ADD CONSTRAINT ck_sicr_time CHECK (processed_at IS NULL OR processed_at>=requested_at);
        ALTER TABLE public.mileage_application ADD CONSTRAINT ck_mileage_time CHECK (approved_at IS NULL OR approved_at>=applied_at);
        ALTER TABLE public.expenditure ADD CONSTRAINT ck_expenditure_time CHECK (approved_at IS NULL OR approved_at>=created_at);
        ALTER TABLE public.topcit_score ADD CONSTRAINT ck_topcit_updated_time CHECK (updated_at IS NULL OR updated_at>=created_at);
        ALTER TABLE public.topcit_score ADD CONSTRAINT uq_topcit_score_owner UNIQUE(score_id,student_no);
        ALTER TABLE public.mileage_application ADD CONSTRAINT fk_mileage_score_owner
            FOREIGN KEY(topcit_score_id,student_no) REFERENCES public.topcit_score(score_id,student_no);
    END IF;
END $$;

-- 서브타입 PK와 중복되지 않는 FK 인덱스만 추가한다.
CREATE INDEX IF NOT EXISTS ix_department_campus ON public.department(campus_code);
CREATE INDEX IF NOT EXISTS ix_department_college ON public.department(college_code);
CREATE INDEX IF NOT EXISTS ix_expenditure_approved_by ON public.expenditure(approved_by);
CREATE INDEX IF NOT EXISTS ix_expenditure_created_by ON public.expenditure(created_by);
CREATE INDEX IF NOT EXISTS ix_expenditure_subject ON public.expenditure(subject_type_code);
CREATE INDEX IF NOT EXISTS ix_initial_budget_item ON public.initial_budget(budget_item_id);
CREATE INDEX IF NOT EXISTS ix_initial_budget_creator ON public.initial_budget(created_by);
CREATE INDEX IF NOT EXISTS ix_mileage_approver ON public.mileage_application(approved_by);
CREATE INDEX IF NOT EXISTS ix_mileage_creator ON public.mileage_application(registered_by);
CREATE INDEX IF NOT EXISTS ix_role_permission_permission ON public.role_permission(permission_id);
CREATE INDEX IF NOT EXISTS ix_sicr_processor ON public.student_info_change_request(processed_by);
CREATE INDEX IF NOT EXISTS ix_response_student ON public.survey_response(student_no);
CREATE INDEX IF NOT EXISTS ix_response_survey ON public.survey_response(survey_id);
CREATE INDEX IF NOT EXISTS ix_topcit_creator ON public.topcit_score(created_by);
CREATE INDEX IF NOT EXISTS ix_topcit_updater ON public.topcit_score(updated_by);
CREATE INDEX IF NOT EXISTS ix_user_role_granter ON public.user_role(granted_by);
CREATE INDEX IF NOT EXISTS ix_user_role_role ON public.user_role(role_id);
CREATE INDEX IF NOT EXISTS ix_mileage_score_owner ON public.mileage_application(topcit_score_id,student_no);
DROP INDEX IF EXISTS public.ix_mileage_application_topcit_score_id;
