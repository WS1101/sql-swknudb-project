\encoding UTF8
\set ON_ERROR_STOP on
-- 정규화 의존성 관측. 읽기 전용. 대상 환경은 01_schema_inventory/05_final_summary 참조.
-- repeated_groups>0, inconsistent_groups=0은 중복 저장 패턴을 관측했다는 뜻이다.
-- 이것만으로 업무 FD를 증명하지 않으며 생산 코드/요구사항 근거와 함께 판단한다.
BEGIN TRANSACTION READ ONLY;
SET LOCAL statement_timeout = '60s';
SET LOCAL search_path = pg_catalog;

-- NF-D01: (run,session) -> predicted_now. 서로 다른 factor에 같은 기준 예측량 반복.
SELECT 'NF-D01 factor_now' AS check_id, count(*) AS groups_checked,
       count(*) FILTER (WHERE n > 1) AS repeated_groups,
       count(*) FILTER (WHERE variants > 1) AS inconsistent_groups,
       COALESCE(sum(n),0) AS rows_checked
FROM (
 SELECT run_id,session_id,count(*) n,count(DISTINCT predicted_now) variants
 FROM pbl3.p2_session_factor GROUP BY run_id,session_id
) x;

-- NF-D02: (run,session,weekday) -> slot_date. 시각은 날짜를 바꾸지 않는다.
SELECT 'NF-D02 slot_date' AS check_id, count(*) AS groups_checked,
       count(*) FILTER (WHERE n > 1) AS repeated_groups,
       count(*) FILTER (WHERE variants > 1) AS inconsistent_groups,
       COALESCE(sum(n),0) AS rows_checked
FROM (
 SELECT run_id,session_id,weekday_iso,count(*) n,count(DISTINCT slot_date) variants
 FROM pbl3.p2_slot_forecast GROUP BY run_id,session_id,weekday_iso
) x;

-- NF-D03: (run,session) -> eligible. 현재 생산 코드의 동일 후보 학생 모집단.
SELECT 'NF-D03 slot_population' AS check_id, count(*) AS groups_checked,
       count(*) FILTER (WHERE n > 1) AS repeated_groups,
       count(*) FILTER (WHERE variants > 1) AS inconsistent_groups,
       COALESCE(sum(n),0) AS rows_checked
FROM (
 SELECT run_id,session_id,count(*) n,count(DISTINCT eligible) variants
 FROM pbl3.p2_slot_forecast GROUP BY run_id,session_id
) x;

-- NF-D04: feature -> label 패턴. 버전별 표시명 스냅샷 허용 여부는 별도 확인.
SELECT 'NF-D04 effect_label' AS check_id, count(*) AS groups_checked,
       count(*) FILTER (WHERE n > 1) AS repeated_groups,
       count(*) FILTER (WHERE variants > 1) AS inconsistent_groups,
       COALESCE(sum(n),0) AS rows_checked
FROM (
 SELECT feature,count(*) n,count(DISTINCT label) variants
 FROM pbl3.p2_effect GROUP BY feature
) x;

-- NF-D05: singleton은 현재 행 수와 스키마의 최대 1행 강제를 구분한다.
SELECT 'NF-D05 singleton_count' AS check_id,'pbl3.generation_meta' AS target,count(*) AS rows_checked FROM pbl3.generation_meta
UNION ALL SELECT 'NF-D05 singleton_count','pbl3_truth.coef',count(*) FROM pbl3_truth.coef
UNION ALL SELECT 'NF-D05 singleton_count','pbl3.survey_insight_setting',count(*) FROM pbl3.survey_insight_setting
UNION ALL SELECT 'NF-D05 singleton_count','pbl3.participation_coverage',count(*) FROM pbl3.participation_coverage
UNION ALL SELECT 'NF-D05 singleton_count','pbl3.survey_participation_setting',count(*) FROM pbl3.survey_participation_setting;

-- NF-D06: 회차 프로그램 이중 참조. 0건이어도 독립 FK만으로 미래 위반은 방지되지 않음.
SELECT 'NF-D06 survey_program_copy' AS check_id,count(*) AS rows_checked,
       count(*) FILTER (WHERE s.program_id<>ps.program_id) AS inconsistent_rows
FROM pbl3.survey s JOIN pbl3.program_session ps ON ps.session_id=s.session_id;
SELECT 'NF-D06 expenditure_program_copy' AS check_id,count(*) AS session_rows_checked,
       count(*) FILTER (WHERE e.program_id<>ps.program_id) AS inconsistent_rows
FROM pbl3.expenditure e JOIN pbl3.program_session ps ON ps.session_id=e.session_id;

-- NF-D07: 의도적 마일리지 캐시의 원천 대조. 학생 식별자/개인정보는 출력하지 않음.
SELECT 'NF-D07 mileage_cache' AS check_id,count(*) AS students_checked,
       count(*) FILTER (WHERE s.cumulative_mileage<>COALESCE(a.total,0)) AS inconsistent_rows
FROM public.student s
LEFT JOIN (
 SELECT student_no,sum(requested_mileage) total
 FROM public.mileage_application WHERE status='APPROVED' GROUP BY student_no
) a USING(student_no);

-- NF-D08: question_type와 고정 척도 상한. NULL은 '해당 없음'으로 구분해 관측.
SELECT 'NF-D08 scale_domain' AS check_id,'public.survey_question' AS target,
       question_type,count(*) AS rows_checked,count(DISTINCT COALESCE(scale_max::text,'NULL')) AS scale_variants
FROM public.survey_question GROUP BY question_type
UNION ALL
SELECT 'NF-D08 scale_domain','pbl3.survey_question',question_type,count(*),
       count(DISTINCT COALESCE(scale_max::text,'NULL'))
FROM pbl3.survey_question GROUP BY question_type;

-- NF-D09: 프로그램 대표일자와 첫 회차. 대표일자 정책 자체가 변경되면 예외일 수 있음.
SELECT 'NF-D09 representative_date' AS check_id,count(*) AS programs_checked,
       count(*) FILTER (WHERE p.program_date IS DISTINCT FROM s.first_date) AS different_rows
FROM pbl3.program p
JOIN LATERAL (
 SELECT session_date first_date FROM pbl3.program_session s
 WHERE s.program_id=p.program_id ORDER BY session_no,session_id LIMIT 1
) s ON TRUE;
ROLLBACK;

