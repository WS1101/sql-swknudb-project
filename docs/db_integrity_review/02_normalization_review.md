# 전체 테이블 정규화 검토

검토 기준: 저장소 DDL·생성/모델 코드와 읽기 전용으로 수집한 [격리 재구축 카탈로그](evidence/catalog.json). 실제 운영 DB의 현재 테이블 목록이나 데이터에 접속한 결과가 아니다. 운영 DB에만 있는 테이블·추가 마이그레이션은 **NOT VERIFIED**이다.

## 범위와 판정 방법

- 현재 소스와 재구축 카탈로그의 일반 테이블 65개(public 32, pbl3 28, pbl3_truth 5)를 전부 개별 검토했다. 2개 materialized view는 원천 사실이 아닌 파생 캐시로 별도 취급하며, 신선도·집계 정합성은 무결성/업무 보고서의 범위이다.
- 컬럼 원자성은 업무 의미로 판단했다. JSONB 감사 문서는 하나의 변경 사건으로 보며, JSON 사용 자체를 1NF 위반으로 간주하지 않았다.
- PK뿐 아니라 UNIQUE NOT NULL 후보키, 부분 UNIQUE의 조건, EXCLUDE에서 유도되는 논리적 키도 검토했다. 단일 대리키만 있다는 이유로 2NF PASS를 주지 않았다.
- FD는 값의 우연한 일치가 아니라 명시된 업무 의미/생산 코드로 정했다. 부등식 CHECK, 현재 데이터의 상관관계, JOIN으로 얻을 수 있다는 사실을 곧바로 전역 FD로 보지 않았다.
- 4NF/5NF는 독립 다치 종속(MVD)·결합 종속(JD)의 전체 업무 규칙이 없으면 **NOT VERIFIED**이다. 단순히 3NF여서 고차 정규형까지 통과시키지 않았다. 현재 근거로 임의 분해를 권고하지 않는다는 의미와 만족이 증명됐다는 의미를 구분한다.
- 최대 1행을 PK+CHECK로 강제하는 설정 3개는 공집합이 논리적 키인 제한 관계이므로 고차 정규형까지 PASS를 줄 수 있다. PK 없는 메타/계수 표는 현재 행 수가 1이어도 이 논증을 사용할 수 없다.
- `FAIL`은 생성 코드로 확인한 설계 FD 위반이다. 실제 위반 데이터가 존재한다는 뜻과 구분한다. 모델 결과가 0행이면 FD의 데이터 관측은 NOT VERIFIED이지만 부분 종속 설계는 사라지지 않는다.
- 최종 판정 우선순위: 확정 설계 위반 FAIL → 의도적 중복/키 정책/조건부 FD 위험 WARN → 확인되지 않은 고차형 또는 필수 업무 FD가 있으면 NOT VERIFIED → 모든 단계의 근거가 있는 경우만 PASS. WARN 행의 NOT VERIFIED 칸도 해결된 것으로 간주하지 않는다.

## 집계

| 최종 판정 | 테이블 수 |
|---|---:|
| NOT VERIFIED | 47 |
| WARN | 13 |
| PASS | 3 |
| FAIL | 2 |
| 전체 | 65 |

| 단계 | PASS | FAIL | WARN | NOT VERIFIED |
|---|---:|---:|---:|---:|
| 1NF | 63 | 0 | 2 | 0 |
| 2NF | 60 | 2 | 1 | 2 |
| 3NF | 51 | 2 | 7 | 5 |
| BCNF | 51 | 2 | 7 | 5 |
| 4NF | 3 | 2 | 0 | 60 |
| 5NF | 3 | 2 | 0 | 60 |

기본 1NF~BCNF에 대한 구조 검토와 4NF/5NF 완전 증명 범위를 엄격히 구분했으므로 NOT VERIFIED 수가 크다. 이를 운영 데이터의 무결성 실패 수로 해석하면 안 된다. 11개 개선 논점(N-01~N-11)은 동일 원인의 테이블을 묶은 것이며, 65개 개별 결과는 다음과 같다.

## 전체 결과표

| 테이블 | 1NF | 2NF | 3NF | BCNF | 4NF | 5NF | 최종 판정 |
|---|---|---|---|---|---|---|---|
| public.app_user | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.admin | PASS | PASS | WARN | WARN | NOT VERIFIED | NOT VERIFIED | WARN |
| public.role | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.permission | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.role_permission | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.user_role | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.change_log | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.college | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.campus | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.department | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.professor | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | WARN |
| public.budget_item | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.expenditure_subject_type | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.academic_term | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.program_type | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.survey_question_category | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.student | PASS | PASS | WARN | WARN | NOT VERIFIED | NOT VERIFIED | WARN |
| public.student_info_change_request | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.topcit_exam_round | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.topcit_score | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.topcit_mileage_criteria | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.program | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.mileage_criteria | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.mileage_application | PASS | PASS | WARN | WARN | NOT VERIFIED | NOT VERIFIED | WARN |
| public.attachment | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.budget_project | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.initial_budget | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.expenditure | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.survey | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.survey_question | PASS | PASS | WARN | WARN | NOT VERIFIED | NOT VERIFIED | WARN |
| public.survey_response | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| public.survey_response_detail | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.campus | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.department | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.academic_term | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.academic_event | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.program_type | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.survey_question_category | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.budget_item | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.student | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | WARN |
| pbl3.student_info_change_request | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.course_timetable | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.program | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED | WARN |
| pbl3.mileage_criteria | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.program_session | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.program_participant | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.survey | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | WARN |
| pbl3.survey_question | PASS | PASS | WARN | WARN | NOT VERIFIED | NOT VERIFIED | WARN |
| pbl3.survey_response | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.survey_response_detail | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.expenditure | PASS | PASS | WARN | WARN | NOT VERIFIED | NOT VERIFIED | WARN |
| pbl3.generation_meta | WARN | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED | WARN |
| pbl3_truth.coef | WARN | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED | WARN |
| pbl3_truth.type_grade_affinity | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3_truth.student_latent | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3_truth.program_latent | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3_truth.attendee_satisfaction | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.survey_insight_setting | PASS | PASS | PASS | PASS | PASS | PASS | PASS |
| pbl3.participation_coverage | PASS | PASS | PASS | PASS | PASS | PASS | PASS |
| pbl3.survey_participation_setting | PASS | PASS | PASS | PASS | PASS | PASS | PASS |
| pbl3.p2_whatif_target | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.p2_model_run | PASS | PASS | PASS | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| pbl3.p2_effect | PASS | WARN | WARN | WARN | NOT VERIFIED | NOT VERIFIED | WARN |
| pbl3.p2_session_factor | PASS | FAIL | FAIL | FAIL | FAIL | FAIL | FAIL |
| pbl3.p2_slot_forecast | PASS | FAIL | FAIL | FAIL | FAIL | FAIL | FAIL |

## 테이블별 후보키·FD·개별 판단 근거

현재 행 수는 카탈로그 수집 시각 `2026-11-25 01:58:09.406664+09:00`의 **reference-rebuild** 값이다. 이후 모델 적재 등 격리 환경 상태가 바뀌면 이 숫자보다 더 최근의 실행 증거를 함께 확인해야 한다. 0행은 데이터로 FD를 확인했다는 뜻이 아니다.

### public.app_user

- 근거: [schema/01_common.sql:8](../../schema/01_common.sql#L8). 재구축 관측 행 수 **35**.
- 현재 컬럼: `user_id`, `login_id`, `password_hash`, `password_changed_at`, `user_name`, `user_type`, `is_active`, `created_at`, `updated_at`.
- PK/후보키 검토: user_id; login_id.
- FD 및 사건 의미: user_id ↔ login_id; 각 키 → 이름·유형·인증정보·활성·시각.
- 1NF~BCNF 근거: 학생 성명은 이 슈퍼타입 한 곳에 두고 로그인 후보키도 UNIQUE NOT NULL이다. (user_id,user_type)는 최소 후보키가 아닌 참조용 슈퍼키이다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.admin

- 근거: [schema/01_common.sql:31](../../schema/01_common.sql#L31). 재구축 관측 행 수 **3**.
- 현재 컬럼: `staff_no`, `user_type`, `dept_name`.
- PK/후보키 검토: staff_no.
- FD 및 사건 의미: staff_no → 소속부서·고정 user_type.
- 1NF~BCNF 근거: 고정 ADMIN 판별자를 복합 FK에 포함해 학생/관리자 배타성을 DB가 보장한다. 상수 속성 ∅→user_type을 포함한 엄밀한 형식 정규화에는 중복이 있으나 단순 제거하면 배타성 보호를 잃는다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **WARN** · 관련 개선 논점 **N-01**.

### public.role

- 근거: [schema/01_common.sql:42](../../schema/01_common.sql#L42). 재구축 관측 행 수 **3**.
- 현재 컬럼: `role_id`, `role_name`, `description`.
- PK/후보키 검토: role_id; role_name.
- FD 및 사건 의미: role_id ↔ role_name; 키 → description.
- 1NF~BCNF 근거: 역할 설명은 역할에, 권한 목록은 role_permission의 별도 행에 둔다. 권한을 쉼표 문자열로 저장하지 않는다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.permission

- 근거: [schema/01_common.sql:50](../../schema/01_common.sql#L50). 재구축 관측 행 수 **20**.
- 현재 컬럼: `permission_id`, `permission_code`, `permission_name`.
- PK/후보키 검토: permission_id; permission_code.
- FD 및 사건 의미: permission_id ↔ permission_code; 키 → permission_name.
- 1NF~BCNF 근거: 업무상 코드가 명시적 후보키이다. 표시명은 중복 가능하므로 이름을 후보키로 추가 가정하지 않았다.
- 4NF/5NF 근거: 현재 컬럼들은 참여·권한 등 하나의 관계/부여 사건을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.role_permission

- 근거: [schema/01_common.sql:58](../../schema/01_common.sql#L58). 재구축 관측 행 수 **33**.
- 현재 컬럼: `role_id`, `permission_id`.
- PK/후보키 검토: (role_id,permission_id).
- FD 및 사건 의미: 두 FK의 조합 → 허용 관계.
- 1NF~BCNF 근거: 비주요 속성이 없는 이항 연결 관계이다. role_id나 permission_id 각각이 상대를 유일하게 정한다는 업무 규칙은 없다. 독립 집합의 모든 곱이 아니라 허용 간선 자체를 저장한다.
- 4NF/5NF 근거: 현재 컬럼들은 참여·권한 등 하나의 관계/부여 사건을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.user_role

- 근거: [schema/01_common.sql:67](../../schema/01_common.sql#L67). 재구축 관측 행 수 **35**.
- 현재 컬럼: `user_id`, `role_id`, `granted_by`, `granted_at`.
- PK/후보키 검토: (user_id,role_id).
- FD 및 사건 의미: (user_id,role_id) → granted_by,granted_at.
- 1NF~BCNF 근거: 부여자·부여 시각은 특정 사용자와 특정 역할의 부여 사건에 속한다. 사용자 이름·역할명·권한 목록은 별도 테이블을 참조한다.
- 4NF/5NF 근거: 현재 컬럼들은 참여·권한 등 하나의 관계/부여 사건을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.change_log

- 근거: [schema/01_common.sql:83](../../schema/01_common.sql#L83). 재구축 관측 행 수 **305**.
- 현재 컬럼: `log_id`, `target_type`, `target_id`, `action_type`, `before_value`, `after_value`, `processed_by`, `processed_at`, `reason`.
- PK/후보키 검토: log_id.
- FD 및 사건 의미: log_id → 대상 식별자·행위·before/after·처리자·시각.
- 1NF~BCNF 근거: JSONB는 하나의 변경 사건에 대한 원본 문서 스냅샷이다. 현재 업무 행과 의미가 달라 1NF 위반으로 자동 분류하지 않는다. target_type+target_id는 사건 키가 아니다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.college

- 근거: [schema/02_master.sql:9](../../schema/02_master.sql#L9). 재구축 관측 행 수 **2**.
- 현재 컬럼: `college_code`, `college_name`, `is_active`.
- PK/후보키 검토: college_code.
- FD 및 사건 의미: college_code → college_name,is_active.
- 1NF~BCNF 근거: 코드별 기준정보이다. 명칭이 다른 코드 간 유일하다는 조건은 명시되어 있지 않다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.campus

- 근거: [schema/02_master.sql:15](../../schema/02_master.sql#L15). 재구축 관측 행 수 **2**.
- 현재 컬럼: `campus_code`, `campus_name`, `is_active`.
- PK/후보키 검토: campus_code.
- FD 및 사건 의미: campus_code → campus_name,is_active.
- 1NF~BCNF 근거: 캠퍼스 코드별 설명만 보관한다. 학과·학생·프로그램의 반복 목록은 이 테이블에 넣지 않는다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.department

- 근거: [schema/02_master.sql:21](../../schema/02_master.sql#L21). 재구축 관측 행 수 **4**.
- 현재 컬럼: `dept_code`, `dept_name`, `college_code`, `campus_code`, `track_type`, `is_active`.
- PK/후보키 검토: dept_code.
- FD 및 사건 의미: dept_code → 명칭·college_code·campus_code·track_type·활성.
- 1NF~BCNF 근거: 대학·캠퍼스 명칭을 복사하지 않는다. college_code→campus_code/track_type 또는 campus_code→track_type이 영구 업무 규칙인지 자료만으로 확정할 수 없다. 시드의 일대일 패턴을 업무 FD로 오인하지 않았다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.professor

- 근거: [schema/02_master.sql:37](../../schema/02_master.sql#L37). 재구축 관측 행 수 **4**.
- 현재 컬럼: `professor_id`, `professor_name`, `affiliation`, `is_active`.
- PK/후보키 검토: professor_id.
- FD 및 사건 의미: professor_id → professor_name,affiliation,is_active.
- 1NF~BCNF 근거: 교번별 독립 참조 엔티티이다. affiliation은 단일 자유 입력 소속 문자열이며 구조화 학과 FK가 아니므로 학과 명칭 변경 시 동기화 정책은 추가 확인이 필요하다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **WARN** · 관련 개선 논점 **N-02**.

### public.budget_item

- 근거: [schema/02_master.sql:45](../../schema/02_master.sql#L45). 재구축 관측 행 수 **7**.
- 현재 컬럼: `budget_item_id`, `item_code`, `item_name`, `is_active`.
- PK/후보키 검토: budget_item_id; item_code.
- FD 및 사건 의미: budget_item_id ↔ item_code; 각 키 → item_name,is_active.
- 1NF~BCNF 근거: 예산항목 코드 UNIQUE가 있다. item_name 유일성은 선언하지 않았으므로 이름 기반 결정자를 가정하지 않는다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.expenditure_subject_type

- 근거: [schema/02_master.sql:55](../../schema/02_master.sql#L55). 재구축 관측 행 수 **3**.
- 현재 컬럼: `subject_type_code`, `subject_type_name`.
- PK/후보키 검토: subject_type_code.
- FD 및 사건 의미: subject_type_code → subject_type_name.
- 1NF~BCNF 근거: 지출주체 3종의 코드 사전이다. 교수·사업 등의 값과 독립 관리된다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.academic_term

- 근거: [schema/02_master.sql:70](../../schema/02_master.sql#L70). 재구축 관측 행 수 **8**.
- 현재 컬럼: `term_id`, `term_year`, `term_code`, `start_date`, `end_date`.
- PK/후보키 검토: term_id; (term_year,term_code); start_date와 end_date도 NOT NULL·닫힌 비중첩 기간 제약에서 논리적 후보키.
- FD 및 사건 의미: term_id ↔ (term_year,term_code); 키 → 기간.
- 1NF~BCNF 근거: 학년도는 겨울학기의 달력 연도와 다르므로 start_date의 YEAR만으로 term_year를 계산해 이행 종속이라고 단정하지 않는다. 날짜 비중첩은 무결성 제약이며 무리한 기간 테이블 분해가 필요하지 않다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.program_type

- 근거: [schema/02_master.sql:87](../../schema/02_master.sql#L87). 재구축 관측 행 수 **4**.
- 현재 컬럼: `program_type_code`, `program_type_name`, `is_active`.
- PK/후보키 검토: program_type_code.
- FD 및 사건 의미: program_type_code → program_type_name,is_active.
- 1NF~BCNF 근거: 유형 기준정보를 프로그램에서 분리했다. 명칭은 후보키로 선언되지 않았다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.survey_question_category

- 근거: [schema/02_master.sql:94](../../schema/02_master.sql#L94). 재구축 관측 행 수 **4**.
- 현재 컬럼: `category_code`, `category_name`, `description`, `is_active`.
- PK/후보키 검토: category_code.
- FD 및 사건 의미: category_code → category_name,description,is_active.
- 1NF~BCNF 근거: 문항 분류 설명을 각 문항에 중복 저장하지 않는다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.student

- 근거: [schema/03_student.sql:12](../../schema/03_student.sql#L12). 재구축 관측 행 수 **32**.
- 현재 컬럼: `student_no`, `user_type`, `dept_code`, `grade`, `enrollment_status`, `status_change_type`, `status_change_date`, `admission_type`, `admission_date`, `phone_number`, `sms_opt_in`, `email`, `cumulative_mileage`.
- PK/후보키 검토: student_no.
- FD 및 사건 의미: student_no → 현재 소속·학년·학적·입학정보·연락처·캐시.
- 1NF~BCNF 근거: 성명·대학명·캠퍼스명은 중복하지 않는다. cumulative_mileage는 승인 이력의 합계를 저장하는 의도적 캐시이며 별도 사실의 중복이다. 고정 STUDENT 판별자도 배타성 FK용이다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **WARN** · 관련 개선 논점 **N-01/N-03**.

### public.student_info_change_request

- 근거: [schema/03_student.sql:52](../../schema/03_student.sql#L52). 재구축 관측 행 수 **10**.
- 현재 컬럼: `request_id`, `student_no`, `field_name`, `old_value`, `new_value`, `requested_at`, `status`, `processed_by`, `processed_at`, `comment`.
- PK/후보키 검토: request_id; (student_no,field_name)는 PENDING 부분집합에서만 유일.
- FD 및 사건 의미: request_id → 변경 대상·요청 당시 old/new 값·처리 결과.
- 1NF~BCNF 근거: 학생·항목의 처리 완료 이력을 여러 건 허용하므로 부분 UNIQUE를 전체 후보키로 보지 않았다. old_value는 사건 발생 시점 값이며 현재 student 값과 다른 사실이다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.topcit_exam_round

- 근거: [schema/04_topcit.sql:15](../../schema/04_topcit.sql#L15). 재구축 관측 행 수 **4**.
- 현재 컬럼: `round_id`, `round_name`, `exam_date`.
- PK/후보키 검토: round_id; round_name.
- FD 및 사건 의미: round_id ↔ round_name; 키 → exam_date.
- 1NF~BCNF 근거: 시험 회차를 학생별 점수 행에서 분리해 동일 시험 일자를 반복하지 않는다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.topcit_score

- 근거: [schema/04_topcit.sql:33](../../schema/04_topcit.sql#L33). 재구축 관측 행 수 **110**.
- 현재 컬럼: `score_id`, `student_no`, `round_id`, `total_score`, `grade_at_exam`, `dept_code_at_exam`, `created_by`, `created_at`, `updated_by`, `updated_at`, `note`.
- PK/후보키 검토: score_id; (student_no,round_id).
- FD 및 사건 의미: 각 후보키 → 점수·응시 당시 학년/학과·감사정보.
- 1NF~BCNF 근거: 두 후보키 모두 검토했다. 스냅샷은 응시 사건의 시점 속성이므로 student_no 단독에 종속한다고 볼 수 없다. 현재 student 값과 다르다는 이유로 제거하면 과거 집계를 손상한다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.topcit_mileage_criteria

- 근거: [schema/04_topcit.sql:106](../../schema/04_topcit.sql#L106). 재구축 관측 행 수 **6**.
- 현재 컬럼: `criteria_id`, `min_score`, `max_score`, `mileage_awarded`.
- PK/후보키 검토: criteria_id; min_score (비어 있지 않은 구간+비중첩 EXCLUDE에 의해 같은 시작 경계의 두 행이 불가능).
- FD 및 사건 의미: criteria_id ↔ min_score; 각 후보키 → 점수구간·지급점수.
- 1NF~BCNF 근거: min_score는 NOT NULL이고 모든 구간이 비어 있지 않으며 서로 겹칠 수 없어 동일 하한의 두 행이 불가능하다. 따라서 하한도 논리적 후보키이고, 이를 고려해도 비키 결정자가 발견되지 않았다. max_score는 NULL 가능하므로 전역 후보키로 보지 않았다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.program

- 근거: [schema/05_mileage.sql:16](../../schema/05_mileage.sql#L16). 재구축 관측 행 수 **10**.
- 현재 컬럼: `program_id`, `program_type_code`, `program_name`, `program_date`, `organizer`, `capacity`.
- PK/후보키 검토: program_id.
- FD 및 사건 의미: program_id → 유형코드·이름·일자·주관·정원.
- 1NF~BCNF 근거: 이름 또는 (이름,일자)의 유일 정책이 없으므로 대리키 외의 후보키를 임의로 가정하지 않았다. 유형명·마일리지 기준은 외부로 분리했다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.mileage_criteria

- 근거: [schema/05_mileage.sql:44](../../schema/05_mileage.sql#L44). 재구축 관측 행 수 **10**.
- 현재 컬럼: `program_id`, `participation_mileage`, `award_mileage`.
- PK/후보키 검토: program_id.
- FD 및 사건 의미: program_id → participation_mileage,award_mileage.
- 1NF~BCNF 근거: 참여와 입상은 서로 다른 고정 업무 속성이며 하나의 문자열/배열 목록이 아니다. 두 점수 사이의 FD는 없다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.mileage_application

- 근거: [schema/05_mileage.sql:69](../../schema/05_mileage.sql#L69). 재구축 관측 행 수 **84**.
- 현재 컬럼: `application_id`, `student_no`, `source_type`, `program_id`, `topcit_score_id`, `registration_path`, `registered_by`, `participation_type`, `requested_mileage`, `applied_at`, `status`, `memo`, `approved_by`, `approved_at`, `comment`.
- PK/후보키 검토: application_id; 활성 부분집합에만 (student_no,program_id) / topcit_score_id.
- FD 및 사건 의미: application_id → 대상·근거·신청 당시 점수·처리 이력.
- 1NF~BCNF 근거: requested_mileage는 신청 당시 기준 스냅샷으로 현재 기준표와 달라도 정당할 수 있다. TOPCIT 부분집합에서 topcit_score_id→student_no가 존재하므로 조건부 중복이며 소유자 일치 검사 없이는 이상이 생긴다. 전체 이력에 부분 UNIQUE를 후보키로 승격하지 않았다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **WARN** · 관련 개선 논점 **N-04**.

### public.attachment

- 근거: [schema/05_mileage.sql:173](../../schema/05_mileage.sql#L173). 재구축 관측 행 수 **80**.
- 현재 컬럼: `attachment_id`, `application_id`, `file_name`, `file_path`, `uploaded_at`.
- PK/후보키 검토: attachment_id.
- FD 및 사건 의미: attachment_id → application_id,file_name,file_path,uploaded_at.
- 1NF~BCNF 근거: 신청당 파일 여러 개는 여러 행으로 저장된다. 파일 경로가 전역 유일인지, 같은 파일 중복 첨부를 허용하는지는 명시되지 않았다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.budget_project

- 근거: [schema/06_budget.sql:5](../../schema/06_budget.sql#L5). 재구축 관측 행 수 **2**.
- 현재 컬럼: `project_id`, `project_year`, `project_phase`, `project_name`, `start_date`, `end_date`, `status`.
- PK/후보키 검토: project_id; (project_year,project_phase).
- FD 및 사건 의미: 각 후보키 → 이름·기간·상태.
- 1NF~BCNF 근거: 연도·차수별 사업이며 phase에만 이름/일자가 고정된다는 정책은 없다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.initial_budget

- 근거: [schema/06_budget.sql:21](../../schema/06_budget.sql#L21). 재구축 관측 행 수 **14**.
- 현재 컬럼: `project_id`, `budget_item_id`, `initial_amount`, `expenditure_limit`, `status`, `created_by`, `created_at`.
- PK/후보키 검토: (project_id,budget_item_id).
- FD 및 사건 의미: 전체 복합 키 → initial_amount,expenditure_limit,status,created_by,created_at.
- 1NF~BCNF 근거: 금액·한도·확정 및 등록 사건은 사업과 항목의 조합에 속한다. 한도≤최초예산은 부등식이며 금액→한도라는 FD가 아니다. 누적 지출·잔액은 저장하지 않는다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.expenditure

- 근거: [schema/06_budget.sql:39](../../schema/06_budget.sql#L39). 재구축 관측 행 수 **42**.
- 현재 컬럼: `expenditure_id`, `project_id`, `budget_item_id`, `program_id`, `expenditure_date`, `subject_type_code`, `professor_id`, `amount`, `description`, `status`, `created_by`, `created_at`, `approved_by`, `approved_at`, `comment`.
- PK/후보키 검토: expenditure_id.
- FD 및 사건 의미: expenditure_id → 예산배정 쌍·프로그램·일자·교수·금액·처리결과.
- 1NF~BCNF 근거: 동일 교수/금액/일자의 여러 합법 지출이 가능하므로 자연 후보키를 임의로 만들지 않았다. 예산잔액을 행에 중복 저장하지 않는다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.survey

- 근거: [schema/07_survey.sql:6](../../schema/07_survey.sql#L6). 재구축 관측 행 수 **6**.
- 현재 컬럼: `survey_id`, `program_id`, `survey_name`, `start_date`, `end_date`, `status`.
- PK/후보키 검토: survey_id; (program_id,survey_name).
- FD 및 사건 의미: 각 후보키 → 기간·상태.
- 1NF~BCNF 근거: 프로그램별 조사 엔티티이다. 조사기간이 프로그램별 모두 같다는 FD는 없다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.survey_question

- 근거: [schema/07_survey.sql:20](../../schema/07_survey.sql#L20). 재구축 관측 행 수 **24**.
- 현재 컬럼: `question_id`, `survey_id`, `category_code`, `display_order`, `question_text`, `question_type`, `scale_max`.
- PK/후보키 검토: question_id; (survey_id,display_order).
- FD 및 사건 의미: 각 후보키 → 분류·문항·유형·척도.
- 1NF~BCNF 근거: 현재 SCALE=5, TEXT=NULL 정책이라 question_type에 따라 scale_max가 결정되는 조건부 중복이 있다. CHECK가 정합성을 강제하므로 일반 갱신 이상은 통제되지만, 척도 고정 정책과 NULL의 비적용 의미 때문에 엄격 3NF 보장을 단정하지 않았다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **WARN** · 관련 개선 논점 **N-05**.

### public.survey_response

- 근거: [schema/07_survey.sql:42](../../schema/07_survey.sql#L42). 재구축 관측 행 수 **132**.
- 현재 컬럼: `response_id`, `survey_id`, `student_no`, `grade_at_response`, `dept_code_at_response`, `responded_at`, `is_completed`.
- PK/후보키 검토: response_id.
- FD 및 사건 의미: response_id → 조사·학생·제출 사건·시점 소속·완료여부.
- 1NF~BCNF 근거: 학생·조사별 재응답을 의도적으로 허용한다. (survey_id,student_no)는 후보키가 아니다. 해당 사건의 학년/학과는 현재 소속과 분리된 시점 사실이다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### public.survey_response_detail

- 근거: [schema/07_survey.sql:58](../../schema/07_survey.sql#L58). 재구축 관측 행 수 **522**.
- 현재 컬럼: `response_id`, `question_id`, `score`, `text_answer`.
- PK/후보키 검토: (response_id,question_id).
- FD 및 사건 의미: (response_id,question_id) → score 또는 text_answer.
- 1NF~BCNF 근거: 응답과 문항 두 키 전체에 답이 종속된다. 문항 텍스트·유형은 question 테이블에만 둔다. 두 답변 속성은 타입 배타성 모델이지 독립 다치 집합이 아니다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.campus

- 근거: [pbl3/10_pbl3_schema.sql:27](../../pbl3/10_pbl3_schema.sql#L27). 재구축 관측 행 수 **2**.
- 현재 컬럼: `campus_code`, `campus_name`.
- PK/후보키 검토: campus_code.
- FD 및 사건 의미: campus_code → campus_name.
- 1NF~BCNF 근거: 합성 세계의 독립 코드 사전이다. public과 같은 명칭이 있어도 별개 데이터 집합이며 공통 스키마 병합 시 별도 매핑이 필요하다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.department

- 근거: [pbl3/10_pbl3_schema.sql:32](../../pbl3/10_pbl3_schema.sql#L32). 재구축 관측 행 수 **8**.
- 현재 컬럼: `dept_code`, `dept_name`, `campus_code`, `track_type`.
- PK/후보키 검토: dept_code.
- FD 및 사건 의미: dept_code → dept_name,campus_code,track_type.
- 1NF~BCNF 근거: 캠퍼스 명칭을 분리했다. 생성 데이터의 campus/track 결합 패턴만으로 영구 FD를 확정할 수 없다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.academic_term

- 근거: [pbl3/10_pbl3_schema.sql:43](../../pbl3/10_pbl3_schema.sql#L43). 재구축 관측 행 수 **8**.
- 현재 컬럼: `term_id`, `term_year`, `term_code`, `start_date`, `end_date`.
- PK/후보키 검토: term_id; (term_year,term_code); start_date와 end_date도 닫힌 비중첩 기간 제약에서 논리적 후보키.
- FD 및 사건 의미: 각 후보키 → start_date,end_date.
- 1NF~BCNF 근거: 독립 합성 세계의 학년도·계절학기 사전이다. 학년도는 단순 달력 연도와 동일하지 않다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.academic_event

- 근거: [pbl3/10_pbl3_schema.sql:56](../../pbl3/10_pbl3_schema.sql#L56). 재구축 관측 행 수 **8**.
- 현재 컬럼: `event_id`, `event_name`, `event_type`, `start_date`, `end_date`.
- PK/후보키 검토: event_id; event_name.
- FD 및 사건 의미: 각 후보키 → event_type,start_date,end_date.
- 1NF~BCNF 근거: 시험기간 사건별 기간을 저장한다. 종류(MIDTERM/FINAL) 하나당 여러 사건이 가능하다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.program_type

- 근거: [pbl3/10_pbl3_schema.sql:67](../../pbl3/10_pbl3_schema.sql#L67). 재구축 관측 행 수 **6**.
- 현재 컬럼: `program_type_code`, `program_type_name`.
- PK/후보키 검토: program_type_code.
- FD 및 사건 의미: program_type_code → program_type_name.
- 1NF~BCNF 근거: 합성 프로그램의 코드 사전이다. 실제 public 코드와 동일한 모집단임을 가정하지 않는다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.survey_question_category

- 근거: [pbl3/10_pbl3_schema.sql:72](../../pbl3/10_pbl3_schema.sql#L72). 재구축 관측 행 수 **6**.
- 현재 컬럼: `category_code`, `category_name`, `description`.
- PK/후보키 검토: category_code.
- FD 및 사건 의미: category_code → category_name,description.
- 1NF~BCNF 근거: 응답 점수와 분류 설명을 분리했다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.budget_item

- 근거: [pbl3/10_pbl3_schema.sql:78](../../pbl3/10_pbl3_schema.sql#L78). 재구축 관측 행 수 **6**.
- 현재 컬럼: `item_code`, `item_name`.
- PK/후보키 검토: item_code.
- FD 및 사건 의미: item_code → item_name.
- 1NF~BCNF 근거: 합성 지출 항목 사전이다. 동일한 항목명을 이유로 서로 다른 코드를 자동 합치지 않는다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.student

- 근거: [pbl3/10_pbl3_schema.sql:88](../../pbl3/10_pbl3_schema.sql#L88). 재구축 관측 행 수 **1596**.
- 현재 컬럼: `student_no`, `dept_code`, `grade`, `enrollment_status`, `status_change_type`, `status_change_date`, `admission_type`, `admission_date`, `sms_opt_in`.
- PK/후보키 검토: student_no.
- FD 및 사건 의미: student_no → 기준일 현재 소속·학년·학적·입학·수신여부.
- 1NF~BCNF 근거: grade는 generation_meta 기준일의 값이라는 명시적 시점 스냅샷이다. 과거 학년은 fn_grade_at으로 계산하므로 현재값과 과거값을 혼동하면 안 된다. 생성 기준일이 여러 행으로 늘면 기준 자체가 모호해지는 위험은 N-06에 연결된다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **WARN** · 관련 개선 논점 **N-06**.

### pbl3.student_info_change_request

- 근거: [pbl3/10_pbl3_schema.sql:107](../../pbl3/10_pbl3_schema.sql#L107). 재구축 관측 행 수 **117**.
- 현재 컬럼: `request_id`, `student_no`, `field_name`, `old_value`, `new_value`, `requested_at`, `status`, `processed_at`.
- PK/후보키 검토: request_id.
- FD 및 사건 의미: request_id → 학생·항목·old/new·요청 및 처리 사건.
- 1NF~BCNF 근거: 승인된 SMS 변경 이력 생성용이며 요청 사건별 old/new는 역사적 값이다. public의 처리자·상태/시각 제약까지 같은 구조인 것은 아니다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.course_timetable

- 근거: [pbl3/10_pbl3_schema.sql:123](../../pbl3/10_pbl3_schema.sql#L123). 재구축 관측 행 수 **1268**.
- 현재 컬럼: `course_id`, `dept_code`, `grade`, `term_id`, `weekday_iso`, `start_time`, `end_time`, `course_label`.
- PK/후보키 검토: course_id; (dept_code,grade,term_id,weekday_iso,start_time).
- FD 및 사건 의미: 각 후보키 → end_time,course_label.
- 1NF~BCNF 근거: 개인별 시간표가 아닌 학과·학년·학기의 공개 교육과정 시간 슬롯이다. course_label은 반복 가능한 강좌명이며 강좌코드가 아니므로 강좌명→학과/학년 등을 임의 가정하지 않았다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.program

- 근거: [pbl3/10_pbl3_schema.sql:145](../../pbl3/10_pbl3_schema.sql#L145). 재구축 관측 행 수 **35**.
- 현재 컬럼: `program_id`, `program_type_code`, `program_name`, `program_date`, `organizer`, `capacity`, `series_key`.
- PK/후보키 검토: program_id; program_name.
- FD 및 사건 의미: 각 후보키 → 유형·대표일자·주관·정원·series_key.
- 1NF~BCNF 근거: 연도별 프로그램과 회차를 분리했다. program_date는 첫 회차 대표일자와 의도적으로 중복되며 자동 동기화는 없다. series_key→유형/주관/정원이 영구 규칙인지 확인이 필요하다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **WARN** · 관련 개선 논점 **N-07**.

### pbl3.mileage_criteria

- 근거: [pbl3/10_pbl3_schema.sql:159](../../pbl3/10_pbl3_schema.sql#L159). 재구축 관측 행 수 **35**.
- 현재 컬럼: `program_id`, `participation_mileage`, `award_mileage`.
- PK/후보키 검토: program_id.
- FD 및 사건 의미: program_id → participation_mileage,award_mileage.
- 1NF~BCNF 근거: 프로그램당 고정 두 지급 구분을 보관한다. 참여·입상 값 사이의 FD를 가정하지 않는다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.program_session

- 근거: [pbl3/10_pbl3_schema.sql:167](../../pbl3/10_pbl3_schema.sql#L167). 재구축 관측 행 수 **184**.
- 현재 컬럼: `session_id`, `program_id`, `session_no`, `session_date`, `start_time`, `end_time`, `campus_code`, `location_name`, `delivery_mode`, `session_status`.
- PK/후보키 검토: session_id; (program_id,session_no).
- FD 및 사건 의미: 각 후보키 → 날짜·시간·캠퍼스·장소·모드·상태.
- 1NF~BCNF 근거: 시리즈와 회차 사건이 분리됐다. 장소명→캠퍼스는 장소 명명체계/장소 코드가 없어 확정할 수 없다. location_name 중복만으로 3NF 위반이라고 판정하지 않았다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.program_participant

- 근거: [pbl3/10_pbl3_schema.sql:189](../../pbl3/10_pbl3_schema.sql#L189). 재구축 관측 행 수 **6759**.
- 현재 컬럼: `session_id`, `student_no`, `attendance_status`, `registered_at`, `attended_at`.
- PK/후보키 검토: (session_id,student_no).
- FD 및 사건 의미: 전체 복합 키 → attendance_status,registered_at,attended_at.
- 1NF~BCNF 근거: 신청/출석 사건은 학생과 회차의 조합에 속한다. 학생·회차 설명을 복사하지 않는다.
- 4NF/5NF 근거: 현재 컬럼들은 참여·권한 등 하나의 관계/부여 사건을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.survey

- 근거: [pbl3/10_pbl3_schema.sql:206](../../pbl3/10_pbl3_schema.sql#L206). 재구축 관측 행 수 **179**.
- 현재 컬럼: `survey_id`, `program_id`, `session_id`, `survey_name`, `start_date`, `end_date`, `status`.
- PK/후보키 검토: survey_id; session_id.
- FD 및 사건 의미: survey_id ↔ session_id; 각 후보키 → program_id,이름,기간,상태.
- 1NF~BCNF 근거: session_id는 UNIQUE NOT NULL 후보키이므로 session_id→program_id 자체는 이 테이블의 3NF/BCNF 위반이 아니다. 다만 참조한 회차에도 program_id가 있어 교차 테이블 중복이며 두 FK만으로 일치를 보장하지 않는다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **WARN** · 관련 개선 논점 **N-08**.

### pbl3.survey_question

- 근거: [pbl3/10_pbl3_schema.sql:222](../../pbl3/10_pbl3_schema.sql#L222). 재구축 관측 행 수 **1074**.
- 현재 컬럼: `question_id`, `survey_id`, `category_code`, `display_order`, `question_text`, `question_type`, `scale_max`.
- PK/후보키 검토: question_id; (survey_id,display_order).
- FD 및 사건 의미: 각 후보키 → 분류·문항·유형·척도.
- 1NF~BCNF 근거: public과 같은 척도 유형의 조건부 중복이 있다. source CHECK는 SCALE의 NULL을 명시적으로 차단하지 않아 자료 정합성 위험도 있으나 정규화와 별개로 03 보고서에서 평가해야 한다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **WARN** · 관련 개선 논점 **N-05**.

### pbl3.survey_response

- 근거: [pbl3/10_pbl3_schema.sql:239](../../pbl3/10_pbl3_schema.sql#L239). 재구축 관측 행 수 **3921**.
- 현재 컬럼: `response_id`, `survey_id`, `student_no`, `grade_at_response`, `dept_code_at_response`, `responded_at`, `started_at`, `is_completed`.
- PK/후보키 검토: response_id; (survey_id,student_no).
- FD 및 사건 의미: 각 후보키 → 응답 시점 소속·시작/제출시각·완료여부.
- 1NF~BCNF 근거: public과 달리 학생·조사 UNIQUE이므로 중복 응답 정책이 다르다. 시점 소속은 학생 현재값의 단순 복사가 아니라 사건 속성이다. 소요시간을 따로 저장하지 않고 두 시각에서 계산한다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.survey_response_detail

- 근거: [pbl3/10_pbl3_schema.sql:257](../../pbl3/10_pbl3_schema.sql#L257). 재구축 관측 행 수 **20034**.
- 현재 컬럼: `response_id`, `question_id`, `score`, `text_answer`.
- PK/후보키 검토: (response_id,question_id).
- FD 및 사건 의미: 전체 복합 키 → score 또는 text_answer.
- 1NF~BCNF 근거: 두 키 전체에 답변이 종속된다. 응답의 조사와 문항의 조사 일치 강제 여부는 별도 참조/업무 무결성 문제이며 2NF 위반으로 혼동하지 않았다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.expenditure

- 근거: [pbl3/10_pbl3_schema.sql:274](../../pbl3/10_pbl3_schema.sql#L274). 재구축 관측 행 수 **417**.
- 현재 컬럼: `expenditure_id`, `program_id`, `session_id`, `budget_item_code`, `expenditure_date`, `amount`, `description`, `status`, `comment`.
- PK/후보키 검토: expenditure_id.
- FD 및 사건 의미: expenditure_id → program_id,선택 session_id,항목,일자,금액,상태.
- 1NF~BCNF 근거: session_id가 있는 부분집합에서는 session_id→program_id가 생긴다. 프로그램 공통 지출(NULL session)도 허용하므로 전체 관계의 무조건 FD로 처리하지 않고 조건부 중복 WARN으로 분류했다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **WARN** · 관련 개선 논점 **N-08**.

### pbl3.generation_meta

- 근거: [pbl3/10_pbl3_schema.sql:294](../../pbl3/10_pbl3_schema.sql#L294). 재구축 관측 행 수 **1**.
- 현재 컬럼: `as_of_date`, `generator_ver`, `generated_at`.
- PK/후보키 검토: 선언된 PK/UNIQUE 없음; singleton 의도만 주석/생성기에서 확인.
- FD 및 사건 의미: 한 생성 실행/기준일 문서라는 의도이나 행 식별자가 없음.
- 1NF~BCNF 근거: 모든 값은 원자적이다. 한 행 생성은 현재 실행 절차의 성질일 뿐 DB 불변식이 아니다. 중복/복수 기준일이면 CROSS JOIN과 SELECT 기준이 달라질 수 있어 적절한 키와 singleton/이력 정책 확정이 필요하다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **WARN** · 관련 개선 논점 **N-06**.

### pbl3_truth.coef

- 근거: [pbl3/10_pbl3_schema.sql:350](../../pbl3/10_pbl3_schema.sql#L350). 재구축 관측 행 수 **1**.
- 현재 컬럼: `reg_intercept`, `reg_engagement`, `reg_class_conflict`, `reg_near_exam`, `reg_vacation`, `reg_session_fatigue`, `reg_prev_content`, `reg_returning`, `ret_content`, `ret_instructor`, `ret_operation`, `reg_cross_campus`, `reg_online`, `reg_friday`, `reg_saturday`, `reg_evening`, `reg_mileage_per_pt`, `reg_program_appeal`, `att_intercept`, `att_engagement`, `att_class_conflict`, `att_near_exam`, `att_online`, `att_cross_campus`, `att_evening`, `cancel_rate`, `sat_mean_content`, `sat_mean_instructor`, `sat_mean_operation`, `sat_mean_facility`, `sat_mean_schedule`, `sat_quality_content`, `sat_quality_instr`, `sat_quality_oper`, `sat_engagement`, `sat_conflict_sched`, `sat_noise_sd`, `straightline_base`, `straightline_low_eng`, `eng_transfer_dai`, `eng_fading_drop`, `fading_ratio`.
- PK/후보키 검토: 선언된 PK/UNIQUE 없음; 단일 효과계수 세트 의도.
- FD 및 사건 의미: 생성 설정 세트 → 각 효과 계수라는 의도이나 세트 식별자 없음.
- 1NF~BCNF 근거: 각 계수는 고정된 서로 다른 설명 변수의 원자적 수치이다. 열이 많다는 이유만으로 반복 그룹 위반이라 하지 않았다. 다만 여러 계수 행/버전을 구분할 키·singleton 강제가 없어 정규화 전제를 증명하지 못한다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **WARN** · 관련 개선 논점 **N-06**.

### pbl3_truth.type_grade_affinity

- 근거: [pbl3/10_pbl3_schema.sql:402](../../pbl3/10_pbl3_schema.sql#L402). 재구축 관측 행 수 **24**.
- 현재 컬럼: `program_type_code`, `grade`, `value`.
- PK/후보키 검토: (program_type_code,grade).
- FD 및 사건 의미: 전체 복합 키 → value.
- 1NF~BCNF 근거: 유형별·학년별 선호 계수이며 어느 한 FK만으로 값을 결정하지 않는다. 독립 목록 저장이 아니라 유형×학년 조합의 실제 함수 값이다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3_truth.student_latent

- 근거: [pbl3/10_pbl3_schema.sql:409](../../pbl3/10_pbl3_schema.sql#L409). 재구축 관측 행 수 **1596**.
- 현재 컬럼: `student_no`, `engagement`, `is_fading`, `fade_start`.
- PK/후보키 검토: student_no.
- FD 및 사건 의미: student_no → engagement,is_fading,fade_start.
- 1NF~BCNF 근거: 하나의 학생에 한 세트의 잠재 변수이다. is_fading=false에서 fade_start NULL이라는 값 영역 규칙을 키가 아닌 일반 FD로 오판하지 않았다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3_truth.program_latent

- 근거: [pbl3/10_pbl3_schema.sql:417](../../pbl3/10_pbl3_schema.sql#L417). 재구축 관측 행 수 **35**.
- 현재 컬럼: `program_id`, `quality`, `appeal`, `story`.
- PK/후보키 검토: program_id.
- FD 및 사건 의미: program_id → quality,appeal,story.
- 1NF~BCNF 근거: 프로그램별 생성 정답이며 관측 만족도 평균과 다른 사실이다. 정답과 통계의 중복이라고 보아 합치면 학습 누수가 생긴다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3_truth.attendee_satisfaction

- 근거: [pbl3/10_pbl3_schema.sql:426](../../pbl3/10_pbl3_schema.sql#L426). 재구축 관측 행 수 **5376**.
- 현재 컬럼: `session_id`, `student_no`, `true_content`, `true_instructor`, `true_operation`, `true_facility`, `true_schedule`, `is_straightliner`, `is_speeder`.
- PK/후보키 검토: (session_id,student_no).
- FD 및 사건 의미: 전체 복합 키 → 분류별 참 만족도·응답 성향.
- 1NF~BCNF 근거: 회차별 학생의 관측되지 않은 만족도를 저장한다. content/instructor 등 고정 분류는 서로 다른 속성이지 학생당 여러 독립 목록이 아니다. 실제 설문 응답 점수와도 다른 사실이다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.survey_insight_setting

- 근거: [pbl3/14_pbl3_survey_insight.sql:19](../../pbl3/14_pbl3_survey_insight.sql#L19). 재구축 관측 행 수 **1**.
- 현재 컬럼: `setting_id`, `absolute_seconds`, `relative_fraction`, `relative_percentile`, `min_cohort`, `min_questions`, `speed_mode`, `fast_penalty`, `straight_penalty`, `interaction_penalty`, `suspicious_below`.
- PK/후보키 검토: setting_id=1.
- FD 및 사건 의미: ∅ → 유일한 품질 판정 설정 전체.
- 1NF~BCNF 근거: PK와 CHECK(setting_id=1)가 최대 한 행을 보장한다. 단일 설정의 각 숫자·모드는 스칼라다. 가능한 관계가 최대 1행이므로 비자명한 FD/MVD/JD도 공집합 키에 의해 지배되어 추가 분해가 필요 없다.
- 4NF/5NF 근거: PK와 상수 CHECK로 최대 1행이므로 공집합 키가 모든 종속을 지배한다. 추가 분해 없이 4NF/5NF PASS이다.
- 최종 **PASS**.

### pbl3.participation_coverage

- 근거: [pbl3/14_pbl3_survey_insight.sql:36](../../pbl3/14_pbl3_survey_insight.sql#L36). 재구축 관측 행 수 **1**.
- 현재 컬럼: `data_source`, `observed_from`, `observed_through`, `evidence`.
- PK/후보키 검토: data_source='pbl3'.
- FD 및 사건 의미: ∅ → 유일한 관찰기간·근거.
- 1NF~BCNF 근거: PK와 CHECK(data_source='pbl3')가 최대 한 행을 보장한다. 범위의 시작과 끝은 다른 시각이며 임의 이행 종속을 가정하지 않는다. 현재 정의의 최대 1행 관계이므로 고차 정규형 추가 분해가 없다.
- 4NF/5NF 근거: PK와 상수 CHECK로 최대 1행이므로 공집합 키가 모든 종속을 지배한다. 추가 분해 없이 4NF/5NF PASS이다.
- 최종 **PASS**.

### pbl3.survey_participation_setting

- 근거: [pbl3/14_pbl3_survey_insight.sql:260](../../pbl3/14_pbl3_survey_insight.sql#L260). 재구축 관측 행 수 **1**.
- 현재 컬럼: `setting_id`, `attendance_connected`, `opportunity_connected`.
- PK/후보키 검토: setting_id=1.
- FD 및 사건 의미: ∅ → 출석/기회 연결 설정.
- 1NF~BCNF 근거: PK와 CHECK(setting_id=1)가 최대 한 행을 강제한다. 두 연결 여부가 서로 같아야 한다는 FD는 없고 각자 독립 설정이지만, 서로 다른 다중 집합이 아닌 단일 원자적 boolean이다.
- 4NF/5NF 근거: PK와 상수 CHECK로 최대 1행이므로 공집합 키가 모든 종속을 지배한다. 추가 분해 없이 4NF/5NF PASS이다.
- 최종 **PASS**.

### pbl3.p2_whatif_target

- 근거: [pbl3/15_pbl3_participation.sql:29](../../pbl3/15_pbl3_participation.sql#L29). 재구축 관측 행 수 **10**.
- 현재 컬럼: `session_id`, `reason`.
- PK/후보키 검토: session_id.
- FD 및 사건 의미: session_id → reason.
- 1NF~BCNF 근거: 시뮬레이션 대상으로 선정한 회차의 단일 사유를 기록한다. 여러 사유가 필요해지면 reason 배열에 붙이기보다 별도 관계가 적절하지만 현재 정의는 단일 설명이다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.p2_model_run

- 근거: [pbl3/15_pbl3_participation.sql:96](../../pbl3/15_pbl3_participation.sql#L96). 재구축 관측 행 수 **1**.
- 현재 컬럼: `run_id`, `created_at`, `model_name`, `train_until`, `n_train`, `n_test`, `test_auc`, `test_session_mae`, `test_session_mape`, `note`.
- PK/후보키 검토: run_id.
- FD 및 사건 의미: run_id → 모델명·학습기간·표본수·검증지표·설명.
- 1NF~BCNF 근거: 동일 모델명·학습 종료일에도 데이터/학습 실행이 달라질 수 있으므로 이를 후보키로 추측하지 않았다. 숫자 지표는 동일 실행에 대한 서로 다른 측정치이다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **NOT VERIFIED**.

### pbl3.p2_effect

- 근거: [pbl3/15_pbl3_participation.sql:109](../../pbl3/15_pbl3_participation.sql#L109). 재구축 관측 행 수 **17**.
- 현재 컬럼: `run_id`, `feature`, `label`, `coef`, `odds_ratio`.
- PK/후보키 검토: (run_id,feature).
- FD 및 사건 의미: 현재 생산 코드에서 feature → label; (run_id,feature) → coef,odds_ratio.
- 1NF~BCNF 근거: LABELS 딕셔너리는 feature별 고정 표시명을 반복한다. 다만 실행별 표시명 버전 스냅샷인지 명시되지 않아 부분 FD를 전체 이력의 확정 위반으로 단정하지 않았다. odds_ratio는 exp(원래 coef)로 산출되나 두 수치를 각자 4자리 반올림하므로 저장 coef만으로 저장 OR가 엄밀히 결정된다고 단정할 수 없다.
- 4NF/5NF 근거: 현재 컬럼들은 기준정보·설정·측정·업무 사건 중 하나의 명확한 행을 표현한다. 독립된 다중 값 목록의 교차곱 또는 다자 관계의 JD가 필요하다는 명시 규칙은 확인되지 않았다. 따라서 추가 분해의 근거를 찾지 못했지만, MVD/JD 전체 요구사항도 확보되지 않아 4NF/5NF는 NOT VERIFIED로 남긴다.
- 최종 **WARN** · 관련 개선 논점 **N-09**.

### pbl3.p2_session_factor

- 근거: [pbl3/15_pbl3_participation.sql:118](../../pbl3/15_pbl3_participation.sql#L118). 재구축 관측 행 수 **1288**.
- 현재 컬럼: `run_id`, `session_id`, `factor`, `label`, `affected_students`, `predicted_now`, `predicted_without`, `lost_registrations`.
- PK/후보키 검토: (run_id,session_id,factor).
- FD 및 사건 의미: (run_id,session_id) → predicted_now; 전체 키 → affected_students,predicted_without,lost_registrations.
- 1NF~BCNF 근거: 생산 코드가 factor 루프 밖에서 p_now를 계산하고 같은 회차별 now 합계를 매 요인 행에 반복한다. predicted_now는 비주요 속성이며 키의 진부분집합에 종속되어 2NF 위반이다. factor 표시명 반복과 손실량 파생 저장도 추가 검토 대상이다.
- 4NF/5NF 근거: 확정된 2NF 위반은 상위 정규형의 선행 조건도 충족하지 못하므로 3NF~5NF를 FAIL로 표시한다. 이는 별도의 다치/결합 종속 위반을 실제 재현했다는 뜻은 아니다.
- 최종 **FAIL** · 관련 개선 논점 **N-10**.

### pbl3.p2_slot_forecast

- 근거: [pbl3/15_pbl3_participation.sql:130](../../pbl3/15_pbl3_participation.sql#L130). 재구축 관측 행 수 **250**.
- 현재 컬럼: `run_id`, `session_id`, `weekday_iso`, `start_time`, `slot_date`, `is_current`, `eligible`, `conflict_rate`, `near_exam`, `predicted_registered`, `predicted_attended`.
- PK/후보키 검토: (run_id,session_id,weekday_iso,start_time).
- FD 및 사건 의미: (run_id,session_id,weekday_iso) → slot_date; (run_id,session_id) → eligible.
- 1NF~BCNF 근거: 원래 회차와 같은 주의 날짜는 후보 시각과 무관하며, 대상 학생도 원래 회차의 mv_candidate를 모든 시간대와 교차해 생성한다. 슬롯 행에 날짜/대상수를 반복하므로 진부분집합 결정자가 비주요 속성을 결정하는 2NF 위반이다.
- 4NF/5NF 근거: 확정된 2NF 위반은 상위 정규형의 선행 조건도 충족하지 못하므로 3NF~5NF를 FAIL로 표시한다. 이는 별도의 다치/결합 종속 위반을 실제 재현했다는 뜻은 아니다.
- 최종 **FAIL** · 관련 개선 논점 **N-11**.

## 정규화 개선 논점과 예상 분해 구조

모든 내용은 제안이며, 이번 검토에서 DDL/기존 데이터를 자동 수정하지 않았다. 아래 데이터 의존 검사는 [normalization_dependencies.sql](../../tests/db_integrity/normalization_dependencies.sql)로 재현할 수 있다. 관측값이 서로 같다는 것만으로 FD가 증명되지는 않으므로 생성 코드 근거도 함께 읽어야 한다.

### 격리 재구축 데이터에서 실행한 의존성 검사

모델 학습 결과를 적재한 격리 DB에서 위 SQL을 읽기 전용 트랜잭션으로 실행했고 종료 코드는 0이었다. [실행 결과](evidence/normalization_data_results.json)는 데이터 관측을 기록하며 운영 DB 검증을 의미하지 않는다. 각 검사의 아래 관측 범위는 PASS이고, 부분 종속 설계의 FAIL 판정과는 별개이다. 실행 시각 자체는 보존되지 않아 카탈로그 시각으로 대체하지 않았다.

| 검사 | 실제 검사 규모 | 관측 결과와 한계 |
|---|---|---|
| NF-D01 요인별 기준 예측 반복 | 1,288행, 실행·회차 184그룹 | 184그룹 모두 반복 저장, 그룹 내 predicted_now 불일치 0. N-10의 코드 기반 부분 FD와 일치한다. |
| NF-D02 시간별 날짜 반복 | 250행, 실행·회차·요일 50그룹 | 50그룹 모두 반복 저장, 날짜 불일치 0. N-11의 날짜 부분 FD와 일치한다. |
| NF-D03 시간대별 대상수 반복 | 250행, 실행·회차 10그룹 | 10그룹 모두 반복 저장, eligible 불일치 0. N-11의 모집단 부분 FD와 일치한다. |
| NF-D04 특성별 표시명 | 17행, 17그룹 | 반복 그룹 0, 불일치 0. 모델 실행 1개라서 여러 실행의 표시명 버전 정책은 NOT VERIFIED이다. |
| NF-D05 설정·메타 단일행 | 5개 대상 표 각 1행 | 현재 단일행 관측은 PASS. generation_meta/coef의 미래 복수행 차단은 없으므로 구조 WARN을 유지한다. |
| NF-D06 회차·프로그램 이중 참조 | 조사 179행, 회차 FK가 있는 지출 417행 | 부모 회차의 프로그램과 불일치 각각 0. 독립 FK 구조의 미래 모순 가능성은 남는다. |
| NF-D07 마일리지 캐시 | 학생 32명과 승인 신청 합계 | 누적 마일리지 불일치 0. 읽은 시점의 일치이며 동시 승인·회수 안전성 증명은 아니다. |
| NF-D08 유형별 척도 | public SCALE 18/TEXT 6, pbl3 SCALE 895/TEXT 179행 | 네 그룹 각각 scale_max 표현 1종류. NULL은 문자열 분류로 포함해 관측했다. 제약 누락이 없다는 증명은 아니다. |
| NF-D09 대표일자 | 프로그램 35개 | 첫 회차 일자와 차이 0. 대표일자를 중복 저장하는 현재 생성 정책과 일치한다. |

### N-01 — 상수 subtype 판별자

- 대상: **public.admin, public.student**.
- 판정/심각도: **WARN / Low/Medium**. 설계 위험 또는 의도적 중복이다. 실제 무결성 위반으로 단정하지 않는다.
- 현재 구조·종속성과 이상 가능성: `∅ → user_type`라는 형식적 중복이다. 하지만 CHECK+복합 FK가 배타성을 강제하기 위해 의도적으로 저장한다. 현재 `admin(staff_no PK,user_type CHECK ADMIN,dept_name)`, `student(student_no PK,user_type CHECK STUDENT,…)`를 검토했다.
- 권장 구조/영향: 판별자를 단순 삭제하지 않는다. 엄격 분해가 필요하면 `app_user` 유형의 배타적 서브타입을 다른 제약 설계로 먼저 대체하고 기존 복합 FK/승인 함수를 이관한다. 실익이 작은 현재 구조는 의도적 중복으로 문서화하는 것이 우선이다.

### N-02 — 자유 입력 소속

- 대상: **public.professor**.
- 판정/심각도: **WARN / Low**. 설계 위험 또는 의도적 중복이다. 실제 무결성 위반으로 단정하지 않는다.
- 현재 구조·종속성과 이상 가능성: 교번→소속 한 값이라는 자체 FD는 정상이다. 다만 `affiliation`에 학과명 문자열을 사용한 시드 때문에 학과 명칭과 별도 변경될 수 있다. 외부 소속도 가능한지 요구사항이 없어 확정적 3NF 위반이라 하지 않는다.
- 권장 구조/영향: 내부 소속만 허용하는 정책이 확인되면 `professor(professor_id,…,dept_code FK)`와 department JOIN으로 명칭을 구한다. 외부 소속도 필요하면 외부 기관 마스터 또는 내부/외부 구분을 추가 검토한다. Q09/교수별 지출 표시 영향.

### N-03 — 누적 마일리지 캐시

- 대상: **public.student**.
- 판정/심각도: **WARN / Medium**. 설계 위험 또는 의도적 중복이다. 실제 무결성 위반으로 단정하지 않는다.
- 현재 구조·종속성과 이상 가능성: `student(student_no,…,cumulative_mileage)`와 `mileage_application(student_no,requested_mileage,status)`에 같은 승인 총액 사실이 두 표현으로 존재한다. 테이블 내부의 비키 FD 위반과는 구분하는 교차 테이블 의도적 반정규화이다.
- 권장 구조/영향: 승인합계를 뷰로 계산하는 `student_mileage_balance(student_no,total)` 형태가 기준 모델이다. 캐시 유지 시 승인·회수 함수의 동일 트랜잭션/잠금과 직접 DML 차단, 주기적 합계 대조가 필요하다. 신청 당시 점수 스냅샷은 제거하지 않는다.

### N-04 — TOPCIT 부분집합의 소유자 중복

- 대상: **public.mileage_application**.
- 판정/심각도: **WARN / Medium**. 설계 위험 또는 의도적 중복이다. 실제 무결성 위반으로 단정하지 않는다.
- 현재 구조·종속성과 이상 가능성: TOPCIT 행에서는 `topcit_score_id → student_no`가 존재한다. PROGRAM 행의 NULL과 과거 반복 신청 때문에 이를 전체 관계의 전역 후보키/전역 FD라고 단정할 수 없다. 위험은 score의 학생과 신청의 학생이 어긋나는 것이다.
- 권장 구조/영향: 조건부 관계를 `topcit_mileage_application(application_id PK FK,score_id FK)`로 분리하여 학생을 score에서 구하거나, 기존 구조를 유지하며 `(topcit_score_id,student_no)` 복합 FK를 검토한다. 프로그램/점수별 활성 신청 정책과 신청·회수 이력은 유지한다.

### N-05 — 유형과 고정 척도 상한

- 대상: **public.survey_question, pbl3.survey_question**.
- 판정/심각도: **WARN / Low**. 설계 위험 또는 의도적 중복이다. 실제 무결성 위반으로 단정하지 않는다.
- 현재 구조·종속성과 이상 가능성: 현재 정책은 SCALE=5, TEXT=해당 없음(NULL)으로 유형이 상한을 사실상 결정한다. 중복은 CHECK로 통제되는 고정 도메인 표현이다. NULL의 비적용 의미를 순수 관계값처럼 다루어 확정적 전역 3NF FAIL이라고 하지 않는다.
- 권장 구조/영향: 5점 고정이면 scale_max를 저장하지 않고 조회에서 5를 부여하거나 `question_type(type PK,scale_max)` 사전으로 이동할 수 있다. 향후 문항마다 척도가 달라지면 question_id에 종속되는 척도로 유지한다. pbl3 CHECK의 SCALE NULL 허용 여부는 별도 무결성 검사 대상이다.

S01/S02 읽기 검사에서 현재 public SCALE18개·PBL3 SCALE895개의 상한 NULL/5점 이탈은 각각 0건이었다. 다만 PBL3 CHECK는 public과 달리 `scale_max IS NOT NULL`이 없어 향후 UNKNOWN 허용 가능성이 남는다. 이는 정규화 FD와 별도인 도메인 보장 문제이며 03/04의 I05/BL05-a에 연결한다. 잘못된 NULL 입력을 실제 DML로 재현한 결과는 아니다.

### N-06 — 식별키·singleton 강제 없음

- 대상: **pbl3.generation_meta, pbl3_truth.coef; pbl3.student의 기준일**.
- 판정/심각도: **WARN / High**. 설계 위험 또는 의도적 중복이다. 실제 무결성 위반으로 단정하지 않는다.
- 현재 구조·종속성과 이상 가능성: 두 관계는 1행을 의도하지만 PK/UNIQUE/CHECK로 이를 보장하지 않는다. 현재 1행이 있다는 관측은 키가 아니다. generation_meta는 기준일을 읽는 조회와 학생 grade 스냅샷의 해석에, coef는 생성기의 모든 확률·효과에 사용된다.
- 권장 구조/영향: 정말 단일 설정이면 `(setting_id PK CHECK(setting_id=1),…)`로 식별 전략을 명시한다. 이력 관리가 필요하면 `generation_run(run_id PK,as_of_date,generator_ver,generated_at)` / `coefficient_set(set_id PK,version,…)`와 참조 FK를 둔다. 여러 기준일을 함께 보관할 때는 학생/생성 사실에 generation_run을 연결한다.

### N-07 — 대표 일자·시리즈 메타데이터 중복

- 대상: **pbl3.program**.
- 판정/심각도: **WARN / Medium**. 설계 위험 또는 의도적 중복이다. 실제 무결성 위반으로 단정하지 않는다.
- 현재 구조·종속성과 이상 가능성: 현재 `program(program_id,…,program_date,series_key)`의 program_date는 생성기의 첫 회차 대표일자이다. `program_session(session_id,program_id,session_no,session_date)`와 교차 중복이다. series_key가 영구적으로 유형/주관/정원을 정하는지는 미확인이다.
- 권장 구조/영향: 대표일자가 1회차 일자라는 정책이면 조회에서 첫 회차를 유도하거나 명시적 대표회차 FK를 둔다. series에 고정 속성이 실제 존재하는 경우에만 `program_series(series_key PK,…고정속성)`로 이동하고 연도별 변동 속성은 program에 남긴다. 학기별 집계/마일리지·예산 비교에 영향.

### N-08 — 회차와 프로그램 이중 참조

- 대상: **pbl3.survey, pbl3.expenditure**.
- 판정/심각도: **WARN / Medium**. 설계 위험 또는 의도적 중복이다. 실제 무결성 위반으로 단정하지 않는다.
- 현재 구조·종속성과 이상 가능성: survey.session_id는 자체 후보키라서 `session_id→program_id`는 survey 내부 3NF 위반이 아니다. 그러나 회차 부모의 program_id와 중복되어 독립 FK만으로 일치가 보장되지 않는다. expenditure는 NULL session 공통 지출을 허용하므로 session이 있는 부분집합에서만 같은 중복이 생긴다.
- 권장 구조/영향: survey에서 program_id를 빼고 JOIN으로 구하는 구조 또는 부모의 `(session_id,program_id)` 참조 키와 복합 FK를 검토한다. expenditure는 공통 지출/회차 지출 분리 또는 선택적 복합 FK로 정합성을 강화한다. JSON 내 프로그램별 비용/만족도 묶음이 영향을 받는다.

### N-09 — 표시명 반복과 계수 파생값

- 대상: **pbl3.p2_effect**.
- 생산 코드 근거: [LABELS 사전](../../pbl3/p2/participation_model.py#L33), [계수·OR 생성](../../pbl3/p2/participation_model.py#L207).
- 판정/심각도: **WARN / Medium**. 설계 위험 또는 의도적 중복이다. 실제 무결성 위반으로 단정하지 않는다.
- 현재 구조·종속성과 이상 가능성: 현재 생산 코드의 LABELS는 feature별 label을 정한다. 이 계약이 실행 버전마다 달라지지 않는다면 복합 PK(run_id,feature)의 일부에 label이 종속되어 2NF 위반이다. 단, 역사적 표시명 스냅샷인지 불명확해 WARN으로 남긴다. OR는 원시 coef에서 exp로 만든 뒤 두 열을 별도 반올림한다.
- 권장 구조/영향: `model_feature(feature_version,feature,label)`와 run의 feature_version을 명시하거나 label을 현재 코드 사전에서 표시한다. OR를 조회에서 유도하려면 원시 계수 정밀도를 보존해야 한다. 이미 반올림된 coef에서 exp를 재계산하면 기존 OR와 조금 달라질 수 있으므로 단순 덮어쓰기를 제안하지 않는다.

### N-10 — 2NF 부분 함수 종속

- 대상: **pbl3.p2_session_factor**.
- 생산 코드 근거: [요인 루프 밖 기준 예측 계산](../../pbl3/p2/participation_model.py#L211), [회차별 합계와 요인 행 저장](../../pbl3/p2/participation_model.py#L221), [예정 회차의 동일 방식](../../pbl3/p2/participation_model.py#L239).
- 실제 관측: NF-D01에서 1,288행/184그룹 모두 기준 예측량이 반복됐고 그룹 내 상충 값은 0이었다. 현재 값의 일관성이 부분 종속 위반을 해소하지는 않는다.
- 판정/심각도: **FAIL / Medium**. 코드로 확인한 설계 위반이며 운영 DB 데이터 손상 재현은 아니다.
- 현재 구조·종속성과 이상 가능성: 현재 구조는 `(run_id,session_id,factor) PK, label, affected_students, predicted_now, predicted_without, lost_registrations`이다. 생성 코드가 동일 회차의 `p_now` 합계를 factor마다 반복하므로 `(run_id,session_id)→predicted_now`가 확정된다. 키의 진부분집합이 비주요 속성을 결정한다. 한 요인 행만 현재 예측량을 고치면 동일 회차의 기준값이 갈라지는 갱신 이상이 가능하다.
- 권장 구조/영향: `p2_session_prediction(run_id,session_id,predicted_now, PK(run_id,session_id))`와 `p2_factor_result(run_id,session_id,factor,affected_students,predicted_without, PK(run_id,session_id,factor), FK(run_id,session_id))`로 분리한다. 표시명은 누락시키지 않고 `p2_run_factor(run_id,factor,label, PK(run_id,factor))`에 실행별로 보존한 뒤 상세에서 복합 FK로 참조한다. lost 값은 정밀 원시값 기준 뷰에서 산출하거나 반올림 정책을 명시한다. 기존 export_schedule_json.sql/웹 JSON 계약은 호환 뷰로 유지할 수 있다.

### N-11 — 2NF 부분 함수 종속 및 날짜 정보 반복

- 대상: **pbl3.p2_slot_forecast**.
- 생산 코드 근거: [동일 회차 후보 학생·시간대 조합](../../pbl3/15_pbl3_participation.sql#L43), [요일별 날짜 생성](../../pbl3/15_pbl3_participation.sql#L69), [슬롯별 집계](../../pbl3/p2/participation_model.py#L231).
- 실제 관측: NF-D02/D03에서 250행의 날짜 50그룹/대상수 10그룹 모두 반복됐고 각 그룹 내 상충 값은 0이었다. 분해가 없어서 현재 모순이 발생했다는 주장은 하지 않는다.
- 판정/심각도: **FAIL / Medium**. 코드로 확인한 설계 위반이며 운영 DB 데이터 손상 재현은 아니다.
- 현재 구조·종속성과 이상 가능성: 현재 구조는 `(run_id,session_id,weekday_iso,start_time) PK, slot_date,is_current,eligible,conflict_rate,near_exam,predicted_registered,predicted_attended`이다. 동일 실행·회차·요일의 모든 시각은 같은 slot_date이고, 대상 학생 집합은 회차별로 고정되어 eligible도 반복된다. 날짜/대상수 일부 행 갱신 시 한 회차 내 시간대별 기준이 갈라진다.
- 권장 구조/영향: `p2_session_population(run_id,session_id,eligible)`와 `p2_candidate_date(run_id,session_id,weekday_iso,slot_date,near_exam)` 및 `p2_slot_prediction(run_id,session_id,weekday_iso,start_time,is_current,conflict_rate,predicted_registered,predicted_attended)`로 분리한다. 모두 해당 전체 키를 PK/FK로 사용하고 실행 당시 일정·달력 스냅샷을 보존한다. 추천뷰/JSON을 호환 JOIN 뷰로 제공한다.

## 의도적 스냅샷·파생 구조의 유지 근거

1. `public.topcit_score.grade_at_exam/dept_code_at_exam`, 두 스키마의 `survey_response.grade_at_response/dept_code_at_response`는 해당 사건 시점 사실이다. 현재 학생 소속과 값이 달라도 곧바로 오류가 아니다.
2. `mileage_application.requested_mileage`는 신청 당시 지급 기준이다. 현재 기준으로 덮어쓰면 과거 승인 근거와 회수 금액이 바뀐다.
3. `change_log.before_value/after_value`와 학생정보 요청 old/new 값은 이력 자체가 의미이다. 현재 업무 행을 JOIN하는 방식으로 대체하면 과거값을 잃는다.
4. `student.cumulative_mileage`는 캐시이므로 원천 승인 이력과의 대조가 필수다. 유지 근거가 있어도 무조건 정규화 PASS로 분류하지 않았다.
5. 분석 materialized view와 모델 결과는 실행 시점 재현용 파생 자료이다. 성능 목적의 중복이 필요할 수 있지만, 버전/스냅샷 계약과 유지 제약이 있어야 한다. 특히 N-10/N-11의 부분 종속은 설계상 존재하며 성능 목적이라고 해서 사라지지 않는다.

## 추가 확인이 필요한 경계

- 운영 DB의 실제 전체 목록·실제 FD 데이터 검사: NOT VERIFIED. 01/03/05 보고서의 대상 환경 구분을 따른다.
- 다른 Git 분기(예: `1215df5`)에는 현재 HEAD에 없는 analytics 품질/참여 설정 확장 정의가 존재한다는 이력 단서가 있다. 운영 DB에 적용되어 있는지는 미확인이다. 이 표의 65개를 그 테이블까지 포함한 운영 DB 전체 목록이라고 주장하지 않는다.
- 고차 정규형 전체 업무 규칙, 교수 소속의 내부/외부 정책, 학과-대학-캠퍼스-계열의 영구 FD, 프로그램 series의 고정 속성 및 실행별 label 버전 정책은 추가 요구사항이 필요하다.
- 어떤 개선안도 자동 실행하지 않았다. 분해 적용 시 기존 FK/함수/뷰/JSON 계약, 데이터 이관, 권한, 동시성 및 회귀 테스트를 별도 변경 작업에서 검증해야 한다.

