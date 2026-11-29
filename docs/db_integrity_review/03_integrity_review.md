# 제약조건·실제 데이터 무결성 검토

**기존 업무 DB: NOT VERIFIED. 이 문서의 실행값은 새 격리 클러스터에 현재 소스를 재구축한 가상 데이터에 한정한다. 현재 설치 DB의 위반 건수는 알 수 없다.**

## 1. 실행 방법·분모·판정

- 전체 65표의 컬럼, 키, 제약, 인덱스, 사용자/내부 트리거, 행 수를 실제 PostgreSQL 시스템 카탈로그로 조사했다. 65표 합계 45,825행; 격리 모델 결과표도 학습 실행 후 포함했다.
- 읽기 검사는 REPEATABLE READ READ ONLY, search_path=pg_catalog,public, 문장·잠금 시간 제한으로 실행했다. `CHECK`는 식이 FALSE인 행만 위반으로 계산한다. SQL의 NULL 허용은 NOT NULL과 별도 검사한다.
- PK/UNIQUE 검사의 위반 단위는 중복 키 그룹 수, FK/NN/CHECK 및 업무 검사는 위반 행 수다. 총 검사 수는 행 수나 서로 다른 오류 수가 아니다.
- 일반 제약 검사 **613개 PASS, FAIL 0, NOT VERIFIED 0**: NN353 / CHECK101 / FK74 / PK63 / UNIQUE22. FK의 NULL 허용은 MATCH SIMPLE 정책을 따른다. 부분 UNIQUE 3개도 각각의 predicate를 적용했다.
- 사용자 정의 CHECK가 없는 업무 불변식은 일반 검사 통과와 별개다. EXCLUDE 3개의 기존 구간 쌍 검사 E01~E03도 모두 0위반이다. TOPCIT 구간의 오류·경계 입력은 T03, public/PBL3 학기 구간은 91의 X01~X04에서 확인했다. E 검사 3건은 일반 613건과 별도 집계한다.
- 업무 데이터 조회 D01~D30: **30개 실행, 모든 위반 0건**. 기존 T01~T13 전 파일 exit0, 표 형식 PASS154 + NOTICE PASS31, FAIL0. Q01~Q12 12파일 exit0.
- Q05/Q08~Q11 주석의 고정 가상 seed 예상값 A01~A15를 실제 실행값과 비교해 **15 PASS**. 가상 정답 스키마와 학생·프로그램·출석 자료의 생성 범위 검사 G01~G06도 **6 PASS/0위반**이다.
- SCALE 척도의 명시적 NULL·범위 검사 S01/S02: **2 PASS/0위반**. PBL3 CHECK의 UNKNOWN 허용 위험과 현재 정상 데이터는 구분한다.
- 별도 업무 복제 DB의 B01~B10: 기대 차단이 되지 않는 반례 10개를 재현했다. 9개는 잘못된 변경을 각 1건 만들었고 B04는 이름 충돌을 확인했다. 스크립트 exit0은 반례가 예정대로 재현됐다는 뜻이며 업무 제약의 PASS가 아니다. 모든 임시 DML은 ROLLBACK했다.

| 범위 | PASS | FAIL | WARN | NOT VERIFIED |
|---|---:|---:|---:|---:|
| 격리 DB의 선언된 일반 제약 데이터 검사(검사 수) | 613 | 0 | 0 | 0 |
| 격리 업무 데이터 검사(검사 수) | 30 | 0 | 0 | 0 |
| 격리 EXCLUDE 실제 구간 검사(검사 수) | 3 | 0 | 0 | 0 |
| 고정 seed 예상값 비교(검사 수) | 15 | 0 | 0 | 0 |
| 가상 정답 데이터 관계·범위 검사(검사 수) | 6 | 0 | 0 | 0 |
| 설문 척도 NULL·범위 검사(검사 수) | 2 | 0 | 0 | 0 |
| 격리 학기 EXCLUDE 정상·오류 경계(검사 수) | 4 | 0 | 0 | 0 |
| 격리 구조·추가 업무 강제까지 합친 표별 판정(테이블 수) | 42 | 7 | 16 | 0 |
| 기존 업무 DB의 실제 설치·저장 데이터(소스 목록 기준 표 수) | 0 | 0 | 0 | 65 |

표별 PASS는 현재 선언된 범위와 확인한 업무 조건에 한정하며 모든 미래 업무를 보장하는 인증이 아니다. 별도 고차 정규형 판정과 서비스 인증 미검증은 [02](02_normalization_review.md)·[04](04_business_logic_review.md)를 따른다.

## 2. 모든 테이블의 결과

| 테이블 | 확인 행 수 | 일반 검사 수 | 위반 | 선언된 범위 | 구조·업무 종합 | 기존 DB |
|---|---:|---:|---:|---|---|---|
| `pbl3.academic_event` | 8 | 9 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.academic_term` | 8 | 9 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.budget_item` | 6 | 3 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.campus` | 2 | 3 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.course_timetable` | 1,268 | 15 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.department` | 8 | 7 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.expenditure` | 417 | 13 | 0 | PASS | FAIL | NOT VERIFIED |
| `pbl3.generation_meta` | 1 | 3 | 0 | PASS | WARN | NOT VERIFIED |
| `pbl3.mileage_criteria` | 35 | 4 | 0 | PASS | FAIL | NOT VERIFIED |
| `pbl3.p2_effect` | 17 | 7 | 0 | PASS | WARN | NOT VERIFIED |
| `pbl3.p2_model_run` | 1 | 7 | 0 | PASS | WARN | NOT VERIFIED |
| `pbl3.p2_session_factor` | 1,288 | 11 | 0 | PASS | WARN | NOT VERIFIED |
| `pbl3.p2_slot_forecast` | 250 | 14 | 0 | PASS | WARN | NOT VERIFIED |
| `pbl3.p2_whatif_target` | 10 | 4 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.participation_coverage` | 1 | 7 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.program` | 35 | 9 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.program_participant` | 6,759 | 9 | 0 | PASS | WARN | NOT VERIFIED |
| `pbl3.program_session` | 184 | 18 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.program_type` | 6 | 3 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.student` | 1,596 | 12 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.student_info_change_request` | 117 | 10 | 0 | PASS | WARN | NOT VERIFIED |
| `pbl3.survey` | 179 | 13 | 0 | PASS | FAIL | NOT VERIFIED |
| `pbl3.survey_insight_setting` | 1 | 23 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.survey_participation_setting` | 1 | 5 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.survey_question` | 1,074 | 12 | 0 | PASS | WARN | NOT VERIFIED |
| `pbl3.survey_question_category` | 6 | 3 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3.survey_response` | 3,921 | 14 | 0 | PASS | WARN | NOT VERIFIED |
| `pbl3.survey_response_detail` | 20,034 | 7 | 0 | PASS | FAIL | NOT VERIFIED |
| `pbl3_truth.attendee_satisfaction` | 5,376 | 10 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3_truth.coef` | 1 | 42 | 0 | PASS | WARN | NOT VERIFIED |
| `pbl3_truth.program_latent` | 35 | 5 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3_truth.student_latent` | 1,596 | 5 | 0 | PASS | PASS | NOT VERIFIED |
| `pbl3_truth.type_grade_affinity` | 24 | 4 | 0 | PASS | PASS | NOT VERIFIED |
| `public.academic_term` | 8 | 9 | 0 | PASS | PASS | NOT VERIFIED |
| `public.admin` | 3 | 5 | 0 | PASS | PASS | NOT VERIFIED |
| `public.app_user` | 35 | 11 | 0 | PASS | PASS | NOT VERIFIED |
| `public.attachment` | 80 | 7 | 0 | PASS | PASS | NOT VERIFIED |
| `public.budget_item` | 7 | 6 | 0 | PASS | PASS | NOT VERIFIED |
| `public.budget_project` | 2 | 13 | 0 | PASS | PASS | NOT VERIFIED |
| `public.campus` | 2 | 4 | 0 | PASS | PASS | NOT VERIFIED |
| `public.change_log` | 305 | 9 | 0 | PASS | WARN | NOT VERIFIED |
| `public.college` | 2 | 4 | 0 | PASS | PASS | NOT VERIFIED |
| `public.department` | 4 | 10 | 0 | PASS | PASS | NOT VERIFIED |
| `public.expenditure` | 42 | 22 | 0 | PASS | WARN | NOT VERIFIED |
| `public.expenditure_subject_type` | 3 | 3 | 0 | PASS | PASS | NOT VERIFIED |
| `public.initial_budget` | 14 | 15 | 0 | PASS | WARN | NOT VERIFIED |
| `public.mileage_application` | 84 | 24 | 0 | PASS | WARN | NOT VERIFIED |
| `public.mileage_criteria` | 10 | 6 | 0 | PASS | PASS | NOT VERIFIED |
| `public.permission` | 20 | 5 | 0 | PASS | PASS | NOT VERIFIED |
| `public.professor` | 4 | 4 | 0 | PASS | PASS | NOT VERIFIED |
| `public.program` | 10 | 7 | 0 | PASS | PASS | NOT VERIFIED |
| `public.program_type` | 4 | 4 | 0 | PASS | PASS | NOT VERIFIED |
| `public.role` | 3 | 4 | 0 | PASS | PASS | NOT VERIFIED |
| `public.role_permission` | 33 | 5 | 0 | PASS | PASS | NOT VERIFIED |
| `public.student` | 32 | 19 | 0 | PASS | WARN | NOT VERIFIED |
| `public.student_info_change_request` | 10 | 13 | 0 | PASS | PASS | NOT VERIFIED |
| `public.survey` | 6 | 11 | 0 | PASS | PASS | NOT VERIFIED |
| `public.survey_question` | 24 | 14 | 0 | PASS | FAIL | NOT VERIFIED |
| `public.survey_question_category` | 4 | 4 | 0 | PASS | PASS | NOT VERIFIED |
| `public.survey_response` | 132 | 12 | 0 | PASS | FAIL | NOT VERIFIED |
| `public.survey_response_detail` | 522 | 7 | 0 | PASS | FAIL | NOT VERIFIED |
| `public.topcit_exam_round` | 4 | 5 | 0 | PASS | PASS | NOT VERIFIED |
| `public.topcit_mileage_criteria` | 6 | 6 | 0 | PASS | PASS | NOT VERIFIED |
| `public.topcit_score` | 110 | 18 | 0 | PASS | WARN | NOT VERIFIED |
| `public.user_role` | 35 | 7 | 0 | PASS | PASS | NOT VERIFIED |

## 3. 테이블별 검사 근거·누락·수정 권고

### pbl3.academic_event

- 대상 **8행**, 실행한 일반 검사 **9개** (CHECK 2, NOT NULL 5, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.academic_term

- 대상 **8행**, 실행한 일반 검사 **9개** (CHECK 2, NOT NULL 5, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: E02=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.budget_item

- 대상 **6행**, 실행한 일반 검사 **3개** (NOT NULL 2, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.campus

- 대상 **2행**, 실행한 일반 검사 **3개** (NOT NULL 2, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.course_timetable

- 대상 **1,268행**, 실행한 일반 검사 **15개** (CHECK 3, FK 2, NOT NULL 8, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.department

- 대상 **8행**, 실행한 일반 검사 **7개** (CHECK 1, FK 1, NOT NULL 4, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.expenditure

- 대상 **417행**, 실행한 일반 검사 **13개** (CHECK 2, FK 3, NOT NULL 7, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D14=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 FAIL**: I06: 회차-프로그램 비용 귀속 반례
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.generation_meta

- 대상 **1행**, 실행한 일반 검사 **3개** (NOT NULL 3). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D29=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 없음; 현재 1행이어도 식별/최대 1행은 보장되지 않음. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I20: 식별키·singleton 강제 없음
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.mileage_criteria

- 대상 **35행**, 실행한 일반 검사 **4개** (CHECK 1, FK 1, NOT NULL 1, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D22=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 FAIL**: I07: 음수 지급 기준 반례
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.p2_effect

- 대상 **17행**, 실행한 일반 검사 **7개** (FK 1, NOT NULL 5, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I27/I34: 파생값 정책·계수/오즈비 범위 보장 미흡
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.p2_model_run

- 대상 **1행**, 실행한 일반 검사 **7개** (NOT NULL 6, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D25=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I17/I34: 실행 귀속 경쟁, 성능 범위 CHECK 부족
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.p2_session_factor

- 대상 **1,288행**, 실행한 일반 검사 **11개** (FK 2, NOT NULL 8, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D27=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I28/I34: 중복 기준 예측, 음수/차이식 CHECK 미강제
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.p2_slot_forecast

- 대상 **250행**, 실행한 일반 검사 **14개** (FK 2, NOT NULL 11, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D26=0, D28=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I29/I34: 중복 날짜·모집단, 예측 범위 CHECK 미강제
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.p2_whatif_target

- 대상 **10행**, 실행한 일반 검사 **4개** (FK 1, NOT NULL 2, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.participation_coverage

- 대상 **1행**, 실행한 일반 검사 **7개** (CHECK 2, NOT NULL 4, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.program

- 대상 **35행**, 실행한 일반 검사 **9개** (CHECK 1, FK 1, NOT NULL 5, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.program_participant

- 대상 **6,759행**, 실행한 일반 검사 **9개** (CHECK 2, FK 2, NOT NULL 4, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D19=0, D20=0, D24=0, G02=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I08: 회차와의 시간 논리 미강제
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.program_session

- 대상 **184행**, 실행한 일반 검사 **18개** (CHECK 5, FK 2, NOT NULL 9, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D21=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.program_type

- 대상 **6행**, 실행한 일반 검사 **3개** (NOT NULL 2, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.student

- 대상 **1,596행**, 실행한 일반 검사 **12개** (CHECK 4, FK 1, NOT NULL 6, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.student_info_change_request

- 대상 **117행**, 실행한 일반 검사 **10개** (CHECK 2, FK 1, NOT NULL 6, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D23=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I07: 처리상태·처리시각·처리자 정책 미흡
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.survey

- 대상 **179행**, 실행한 일반 검사 **13개** (CHECK 2, FK 2, NOT NULL 7, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D13=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 FAIL**: I05: 회차-프로그램 불일치 반례
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.survey_insight_setting

- 대상 **1행**, 실행한 일반 검사 **23개** (CHECK 11, NOT NULL 11, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.survey_participation_setting

- 대상 **1행**, 실행한 일반 검사 **5개** (CHECK 1, NOT NULL 3, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.survey_question

- 대상 **1,074행**, 실행한 일반 검사 **12개** (CHECK 2, FK 2, NOT NULL 6, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: S02=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I05/I18: 역방향 유형 검증·척도 CHECK의 NULL 허용·CONTENT 문항 키 가정
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.survey_question_category

- 대상 **6행**, 실행한 일반 검사 **3개** (NOT NULL 2, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.survey_response

- 대상 **3,921행**, 실행한 일반 검사 **14개** (CHECK 2, FK 3, NOT NULL 7, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D17=0, D18=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I05: 완료·동일 조사·출석자 입력 규칙을 DB에서 완전 강제하지 않음
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3.survey_response_detail

- 대상 **20,034행**, 실행한 일반 검사 **7개** (CHECK 2, FK 2, NOT NULL 2, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D15=0, D16=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 FAIL**: I05: 다른 조사 문항의 응답 반례
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3_truth.attendee_satisfaction

- 대상 **5,376행**, 실행한 일반 검사 **10개** (NOT NULL 9, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: G01=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3_truth.coef

- 대상 **1행**, 실행한 일반 검사 **42개** (NOT NULL 42). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D30=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 없음; 현재 1행이어도 식별/최대 1행은 보장되지 않음. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I20: 식별키·singleton 강제 없음
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3_truth.program_latent

- 대상 **35행**, 실행한 일반 검사 **5개** (FK 1, NOT NULL 3, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: G04=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3_truth.student_latent

- 대상 **1,596행**, 실행한 일반 검사 **5개** (FK 1, NOT NULL 3, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: G03=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### pbl3_truth.type_grade_affinity

- 대상 **24행**, 실행한 일반 검사 **4개** (NOT NULL 3, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: G05=0, G06=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.academic_term

- 대상 **8행**, 실행한 일반 검사 **9개** (CHECK 2, NOT NULL 5, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: E01=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.admin

- 대상 **3행**, 실행한 일반 검사 **5개** (CHECK 1, FK 1, NOT NULL 2, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.app_user

- 대상 **35행**, 실행한 일반 검사 **11개** (CHECK 1, NOT NULL 7, PK 1, UNIQUE 2). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D12=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.attachment

- 대상 **80행**, 실행한 일반 검사 **7개** (FK 1, NOT NULL 5, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.budget_item

- 대상 **7행**, 실행한 일반 검사 **6개** (NOT NULL 4, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.budget_project

- 대상 **2행**, 실행한 일반 검사 **13개** (CHECK 4, NOT NULL 7, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.campus

- 대상 **2행**, 실행한 일반 검사 **4개** (NOT NULL 3, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.change_log

- 대상 **305행**, 실행한 일반 검사 **9개** (CHECK 1, FK 1, NOT NULL 6, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I35: 다형적 대상 ID는 FK가 없고 실제 원본 존재를 자동 강제하지 않음
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.college

- 대상 **2행**, 실행한 일반 검사 **4개** (NOT NULL 3, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.department

- 대상 **4행**, 실행한 일반 검사 **10개** (CHECK 1, FK 2, NOT NULL 6, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.expenditure

- 대상 **42행**, 실행한 일반 검사 **22개** (CHECK 4, FK 6, NOT NULL 11, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D05=0, D07=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I12: 취소·직접 갱신의 한도/이력 정책
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.expenditure_subject_type

- 대상 **3행**, 실행한 일반 검사 **3개** (NOT NULL 2, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.initial_budget

- 대상 **14행**, 실행한 일반 검사 **15개** (CHECK 4, FK 3, NOT NULL 7, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D06=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I12: 예산 변경 전용 이력 경로 미흡
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.mileage_application

- 대상 **84행**, 실행한 일반 검사 **24개** (CHECK 8, FK 5, NOT NULL 8, PK 1, UNIQUE 2). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D02=0, D03=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I24: TOPCIT 소유자는 함수에서 검사
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.mileage_criteria

- 대상 **10행**, 실행한 일반 검사 **6개** (CHECK 3, FK 1, NOT NULL 1, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.permission

- 대상 **20행**, 실행한 일반 검사 **5개** (NOT NULL 3, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.professor

- 대상 **4행**, 실행한 일반 검사 **4개** (NOT NULL 3, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.program

- 대상 **10행**, 실행한 일반 검사 **7개** (CHECK 1, FK 1, NOT NULL 4, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.program_type

- 대상 **4행**, 실행한 일반 검사 **4개** (NOT NULL 3, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.role

- 대상 **3행**, 실행한 일반 검사 **4개** (NOT NULL 2, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.role_permission

- 대상 **33행**, 실행한 일반 검사 **5개** (FK 2, NOT NULL 2, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.student

- 대상 **32행**, 실행한 일반 검사 **19개** (CHECK 7, FK 2, NOT NULL 9, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D01=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I23: 마일리지 캐시의 직접 쓰기 보호 미흡
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.student_info_change_request

- 대상 **10행**, 실행한 일반 검사 **13개** (CHECK 3, FK 2, NOT NULL 6, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D04=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.survey

- 대상 **6행**, 실행한 일반 검사 **11개** (CHECK 2, FK 1, NOT NULL 6, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.survey_question

- 대상 **24행**, 실행한 일반 검사 **14개** (CHECK 4, FK 2, NOT NULL 6, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: S01=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 FAIL**: I03: 기존 응답과 유형 불일치 반례
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.survey_question_category

- 대상 **4행**, 실행한 일반 검사 **4개** (NOT NULL 3, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.survey_response

- 대상 **132행**, 실행한 일반 검사 **12개** (CHECK 1, FK 3, NOT NULL 7, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D10=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 FAIL**: I01/I02: 완료 응답 불변식 반례
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.survey_response_detail

- 대상 **522행**, 실행한 일반 검사 **7개** (CHECK 2, FK 2, NOT NULL 2, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D08=0, D09=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 FAIL**: I01/I02/I03: 소유·유형 변경의 반례
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.topcit_exam_round

- 대상 **4행**, 실행한 일반 검사 **5개** (NOT NULL 3, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.topcit_mileage_criteria

- 대상 **6행**, 실행한 일반 검사 **6개** (CHECK 2, NOT NULL 3, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: E03=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.topcit_score

- 대상 **110행**, 실행한 일반 검사 **18개** (CHECK 3, FK 5, NOT NULL 8, PK 1, UNIQUE 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: D11=0. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 WARN**: I11: 수정 로그 자동 보장 없음
- 원인·해결: 관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

### public.user_role

- 대상 **35행**, 실행한 일반 검사 **7개** (FK 3, NOT NULL 3, PK 1). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.
- 추가 조회: 별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.
- PK: 존재·NULL 및 중복 0. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.
- **종합 PASS**: 조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상.
- 원인·해결: 즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지.
- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.

## 4. 업무 데이터 조회 SQL과 실제 결과

실행 파일: [03_business_data_readonly.sql](../../tests/db_integrity/03_business_data_readonly.sql). 아래 행 수는 해당 대상표의 전체 검사 모집단이다. JOIN·조건별 실제 대조 대상은 SQL을 따르므로 모든 행이 모든 조건에 해당하는 것은 아니다. 개인정보 행을 출력하지 않고 오류 개수만 수집했다.

| ID | 대상 | 대상표 전체 행 수 | 기대 위반 | 실제 위반 | 판정 |
|---|---|---:|---:|---:|---|
| D01 | `public.student` | 32 | 0 | 0 | PASS |
| D02 | `public.mileage_application` | 84 | 0 | 0 | PASS |
| D03 | `public.mileage_application` | 84 | 0 | 0 | PASS |
| D04 | `public.student_info_change_request` | 10 | 0 | 0 | PASS |
| D05 | `public.expenditure` | 42 | 0 | 0 | PASS |
| D06 | `public.initial_budget` | 14 | 0 | 0 | PASS |
| D07 | `public.expenditure` | 42 | 0 | 0 | PASS |
| D08 | `public.survey_response_detail` | 522 | 0 | 0 | PASS |
| D09 | `public.survey_response_detail` | 522 | 0 | 0 | PASS |
| D10 | `public.survey_response` | 132 | 0 | 0 | PASS |
| D11 | `public.topcit_score` | 110 | 0 | 0 | PASS |
| D12 | `public.app_user` | 35 | 0 | 0 | PASS |
| D13 | `pbl3.survey` | 179 | 0 | 0 | PASS |
| D14 | `pbl3.expenditure` | 417 | 0 | 0 | PASS |
| D15 | `pbl3.survey_response_detail` | 20,034 | 0 | 0 | PASS |
| D16 | `pbl3.survey_response_detail` | 20,034 | 0 | 0 | PASS |
| D17 | `pbl3.survey_response` | 3,921 | 0 | 0 | PASS |
| D18 | `pbl3.survey_response` | 3,921 | 0 | 0 | PASS |
| D19 | `pbl3.program_participant` | 6,759 | 0 | 0 | PASS |
| D20 | `pbl3.program_participant` | 6,759 | 0 | 0 | PASS |
| D21 | `pbl3.program_session` | 184 | 0 | 0 | PASS |
| D22 | `pbl3.mileage_criteria` | 35 | 0 | 0 | PASS |
| D23 | `pbl3.student_info_change_request` | 117 | 0 | 0 | PASS |
| D24 | `pbl3.program_participant` | 6,759 | 0 | 0 | PASS |
| D25 | `pbl3.p2_model_run` | 1 | 0 | 0 | PASS |
| D26 | `pbl3.p2_slot_forecast` | 250 | 0 | 0 | PASS |
| D27 | `pbl3.p2_session_factor` | 1,288 | 0 | 0 | PASS |
| D28 | `pbl3.p2_slot_forecast` | 250 | 0 | 0 | PASS |
| D29 | `pbl3.generation_meta` | 1 | 0 | 0 | PASS |
| D30 | `pbl3_truth.coef` | 1 | 0 | 0 | PASS |

D01 캐시-승인원장, D02 TOPCIT 소유자, D03~D05 처리시각, D06 한도-승인지출, D07 사업기간, D08~D10 public 설문 소속·유형·완료, D11 정정시각, D12 하위유형, D13~D18 PBL3 설문·비용·참가자, D19~D24 회차·시간·정원·마일리지·요청상태·분석후보, D25~D28 모델·예측범위·차이식·현재시간대, D29~D30 singleton 행 수를 검사했다. D29/D30은 초과 행만 세므로 0행 누락은 별도 카탈로그 행 수 1로 확인했다.

### 4.1 EXCLUDE 및 가상 정답 관계

실행 SQL: [04_exclusion_readonly.sql](../../tests/db_integrity/04_exclusion_readonly.sql), [06_truth_coverage_readonly.sql](../../tests/db_integrity/06_truth_coverage_readonly.sql). E는 서로 겹치는 구간 쌍을 센다. G01은 정답 5,376행이 실제 출석에 속하는지, G02는 참가 이력 6,759행 중 출석자의 정답 누락 여부, G03/G04는 학생 1,596명/프로그램 35개의 잠재변수 누락, G05/G06은 24개 유형·학년 조합과 6유형×4학년 전체 조합을 대조한다.

| ID | 대상 | 기대 위반 | 실제 위반 | 판정 |
|---|---|---:|---:|---|
| E01 | `public.academic_term` | 0 | 0 | PASS |
| E02 | `pbl3.academic_term` | 0 | 0 | PASS |
| E03 | `public.topcit_mileage_criteria` | 0 | 0 | PASS |
| G01 | `pbl3_truth.attendee_satisfaction` | 0 | 0 | PASS |
| G02 | `pbl3.program_participant` | 0 | 0 | PASS |
| G03 | `pbl3_truth.student_latent` | 0 | 0 | PASS |
| G04 | `pbl3_truth.program_latent` | 0 | 0 | PASS |
| G05 | `pbl3_truth.type_grade_affinity` | 0 | 0 | PASS |
| G06 | `pbl3_truth.type_grade_affinity` | 0 | 0 | PASS |

가상 `true_content` 등은 연속 잠재값이며 응답 생성 시 1~5로 잘라 변환한다. 따라서 정답 표 자체의 값에 설문 척도 1~5를 강제하는 검사는 **N/A**다. 이 설계를 이유 없이 점수 범위 위반으로 오판하지 않았다.

[07_survey_scale_readonly.sql](../../tests/db_integrity/07_survey_scale_readonly.sql)의 S01/S02는 각각 public 문항 24행/SCALE18개, PBL3 문항 1,074행/SCALE895개의 척도 NULL·5점 이탈을 확인했다. 결과는 각각 0위반이다. public CHECK는 명시적 IS NOT NULL을 포함하지만 PBL3 CHECK는 SCALE+NULL을 UNKNOWN으로 허용할 수 있다. 해당 잘못된 입력의 DML 반례는 실행하지 않아 구조 WARN으로 구분하며 I05에 포함했다.

[91_sandbox_exclusion_boundaries.sql](../../tests/db_integrity/91_sandbox_exclusion_boundaries.sql)의 X01~X04는 별도 격리 업무 DB에서만 실행했다. 두 스키마 모두 종료일을 공유하는 새 구간은 exclusion_violation으로 거절하고 다음날 시작 구간은 허용했다. 결과 4 PASS, 마지막 ROLLBACK. 근거는 evidence/exclusion_boundary_results.json이다. 이 파일도 이름 guard만으로 일반 DB의 안전성을 증명하지 않으므로 새 클러스터에서만 실행한다.

### 4.2 예상값·실제값 비교

실행 SQL: [05_seed_expected_readonly.sql](../../tests/db_integrity/05_seed_expected_readonly.sql). 예상값은 Q05/Q08/Q09/Q10/Q11의 초기 seed 주석에서 가져왔다. 최신 응답은 원래 Q의 DISTINCT ON 대신 더 최신 완료 행의 부재로 선택해 대조했다. 이 상수들은 새로 재구축한 seed의 회귀 기준이며 다른 업무 데이터가 이 숫자와 다르다는 이유로 오류라고 판정해서는 안 된다.

| ID | 지표 | 예상 | 실제 | 판정 |
|---|---|---:|---:|---|
| A01 | student_count | 32 | 32 | PASS |
| A02 | approved_mileage | 2825 | 2825 | PASS |
| A03 | zero_mileage_students | 10 | 10 | PASS |
| A04 | initial_budget | 1310000000 | 1310000000 | PASS |
| A05 | expenditure_limit | 1217000000 | 1217000000 | PASS |
| A06 | approved_expenditure | 106750000 | 106750000 | PASS |
| A07 | approved_expenditure_count | 19 | 19 | PASS |
| A08 | balance_initial_minus_approved | 1203250000 | 1203250000 | PASS |
| A09 | remaining_limit | 1110250000 | 1110250000 | PASS |
| A10 | latest_complete_submissions | 128 | 128 | PASS |
| A11 | latest_scale_answers | 384 | 384 | PASS |
| A12 | latest_scale_mean | 2.99 | 2.99 | PASS |
| A13 | latest_text_answers | 128 | 128 | PASS |
| A14 | first_survey_q1_latest_count | 21 | 21 | PASS |
| A15 | first_survey_q1_latest_mean | 2.90 | 2.90 | PASS |

`docs/시드데이터.md`의 잔액 1,110,250,000원은 한도잔여를 가리킨다. 최초예산 기준 잔액은 1,203,250,000원이다. Q08/설계보완 문서와 실제 데이터는 후자를 잔액으로 사용하며, 문서 혼용은 I32에 기록했다.

| 기존 조회 파일 | 각 SELECT 결과 행 수 | 종료 코드 |
|---|---|---:|
| Q01_student_info.sql | 1, 1 | 0 |
| Q02_student_change_history.sql | 3, 6 | 0 |
| Q03_topcit_score_trend.sql | 4 | 0 |
| Q04_topcit_average.sql | 34 | 0 |
| Q05_cumulative_mileage.sql | 32, 1 | 0 |
| Q06_mileage_by_program_period.sql | 12, 12 | 0 |
| Q07_pending_mileage.sql | 15 | 0 |
| Q08_budget_balance.sql | 16 | 0 |
| Q09_expenditure_by_professor.sql | 20 | 0 |
| Q10_survey_by_question.sql | 24, 2 | 0 |
| Q11_survey_by_dept_grade.sql | 25, 24 | 0 |
| Q12_change_log.sql | 3, 21 | 0 |

위 Q 파일은 기본 매개변수로 읽기 전용 실행했다. 행 수에는 소계·전체행이 포함될 수 있어 원장 행 수와 같아야 하는 값이 아니다. 실행 성공은 모든 예상값 비교를 대신하지 않으며, 이 감사의 수치 비교 범위는 A01~A15·D 검사·기존 T의 assertion으로 명시했다.

## 5. 실제 반례와 정규화 의존성 관측

[90_sandbox_regressions.sql](../../tests/db_integrity/90_sandbox_regressions.sql)은 테스트 DB 이름을 검사한다. B01~03/B09~10은 public 설문의 수정 경로, B04는 search_path, B05~08은 신규 PBL3의 복합 관계·범위 공백이다. `evidence/business_results.json`에 실제 실행 결과를 보존했다. 전체 SQL·기대/실제·문제 위치·해결은 [04 §4](04_business_logic_review.md)에 있다. 원래 DB 위반 수는 null/미검증이다.

정규화 조회는 `normalization_dependencies.sql`, `evidence/normalization_data_results.json`으로 재현 가능하다. 요인 1,288행에서 기준 예측 184그룹 반복, 시간대 250행에서 날짜 50그룹·모집단 10그룹 반복을 확인했다. 모든 상충 개수는 0이지만 소스의 FD가 확정한 2NF 위반 2표를 PASS로 바꾸지 않았다.

## 6. 자동 강제와 애플리케이션/함수 검사

| 규칙 | DB 선언/트리거 | 함수·분석 경로에 한정 | 한계 |
|---|---|---|---|
| 로그인·학번·회차·활성 마일리지 신청 중복 | PK/UQ/부분 UNIQUE | 사용자 입력 전처리 | 인증된 요청자 연결은 없음 |
| 승인·원장·캐시·로그 원자성 | PK/FK/도메인 CHECK/변경로그 변경금지 | 승인 함수의 잠금·상태검사·로그 | 직접 DML 차단 경계 별도 필요 |
| public 설문 소속·유형·완료 | 입력/완료 트리거 | 최신 완료 응답 선택 뷰 | 역방향 수정 B01~03/B09~10 미차단 |
| pbl3 복합 소속·음수 마일리지 | 개별 FK·일부 CHECK | 생성기 정상 입력에 의존 | B05~08 재현 |
| 예산 한도 초과 | 단일 행 금액 범위 | 승인 함수에서 잠금 후 합계 | 직접 상태·한도 수정 시 우회 가능 |
| 모델 확률·성능·차이식 | 주로 PK/FK/NN | Python 계산·D25~28 감사 | 미래 직접 잘못된 값의 저장을 완전히 차단하지 않음 |

## 7. 미검증과 재실행 조건

기존 DB 접속, 스키마 적용 drift, 실제 개인정보 데이터, 삭제 후 이력 요구 적합성, 실제 로그인 역할·API 인증, 파일 저장소, 다중 세션 경쟁/장애 복구, 기존 DB와 게시 JSON의 동시점 비교는 미검증이다. 샌드박스에서의 경계값 테스트는 T01~13, B01~10, X01~X04에 한정되며 모든 조합/동시성/장애를 전수 실행하지 않았다.

실제 DB에서는 카탈로그·SELECT만 먼저 실행한다. DML을 포함하는 기존 T파일·90파일·reset·seed는 실행하지 않는다. 재현 순서와 환경 분리는 [tests/db_integrity/README.md](../../tests/db_integrity/README.md) 참조. PostgreSQL CHECK의 NULL 허용과 행간 조건의 한계는 [PostgreSQL 16 제약 문서](https://www.postgresql.org/docs/16/ddl-constraints.html)에 근거했다.
