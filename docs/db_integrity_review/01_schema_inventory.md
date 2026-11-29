# 스키마·전체 테이블 조사

**검사일 2026-11-25. 기존 업무 DB는 인증할 수 없어 실제 설치 목록·데이터는 NOT VERIFIED다. 아래 65개는 현재 저장소 정의와, 그 소스를 새 임시 PostgreSQL 클러스터에 재구축하여 조회한 실제 카탈로그의 일치 범위다. 기존 업무 DB에 65개만 존재한다고 주장하지 않는다.**

## 1. 범위와 조사 근거

- 기준 소스: 현재 HEAD `089bc9d`; 미션2 비교 기준 `ee8f2ec`. 이력 근거는 [06](06_history_and_service_evidence.md).
- 재구축 DB: PostgreSQL 16.15, 독립 임시 클러스터, 검증 전용 두 DB. 카탈로그 시각 `2026-11-25 01:58:09.406664+09:00`.
- 기존 서비스 5432에는 인증 시도만 수행했다. 저장소의 과거 테스트 접속 대상은 미기동 상태였다. 원래 DB에서 스키마/데이터 조회·DDL·DML·테스트·마이그레이션을 실행하지 않았다. 감사 종료 후 새 검증 클러스터는 중지했고 기존 서비스의 접속 응답은 유지됨을 확인했다.
- `01_schema.sql` → `02_seed.sql` → `pbl3/reset_pbl3.sql`은 새로 만든 격리 DB에서만 실행했다. 모델도 격리 DB에서만 실행하여 결과표 4개를 채웠다.
- 자료: README, `schema/01~09`, `seed/`, `queries/Q01~Q12`, `tests/T01~T13`, `migrations/`, `pbl3/`, ERD PDF, `docs/data`와 탭 JS, Git 이력. ERD는 설계 참고이며 실제 DDL 목록과 구분했다.

| 스키마 | 일반 테이블 | 일반 뷰 | 역할 |
|---|---:|---:|---|
| public | 32 | 0 | 미션2 업무 원장·승인·권한 |
| analytics | 0 | 3 | public의 읽기 전용 분석 뷰 |
| pbl3 | 28 | 10 | 미션3 독립 가상 운영·분석 |
| pbl3_truth | 5 | 1 | 가상 생성 정답·잠재변수 |

총 **65 일반 테이블, 14 일반 뷰, 2 물리화 뷰, 사용자 정의 함수 31개**. 65표 전체 구조 및 행 수를 수집했고 누락된 소스 정의 표는 없다. 모델 생성 후 0행 표는 없다. 전체 일반표의 가상 행 수 합계는 **45,825**이며 서로 다른 업무 레코드를 합한 참고 수치다.

## 2. 확정한 전체 테이블 목록

| 테이블 | 용도 | 격리 DB 행 수 | 미션2 대비 | 관련 기능 |
|---|---|---:|---|---|
| `pbl3.academic_event` | 시험·행사 등 참여 제약 일정 | 8 | 미션3 신규 | 시간대·출석 분석 → schedule JSON/회차 일정 점검 |
| `pbl3.academic_term` | 학년도·학기·기간 기준정보 | 8 | 미션3 신규 | 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음 |
| `pbl3.budget_item` | 예산 항목 기준정보 | 6 | 미션3 신규 | SQL 비용 분석; 현재 budget.js의 두 프로그램 시연값과 직접 연결되지 않음 |
| `pbl3.campus` | 캠퍼스 기준정보 | 2 | 미션3 신규 | 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음 |
| `pbl3.course_timetable` | 학생별 학기 수업 시간표 | 1,268 | 미션3 신규 | 시간대·출석 분석 → schedule JSON/회차 일정 점검 |
| `pbl3.department` | 학과 기준정보 | 8 | 미션3 신규 | 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음 |
| `pbl3.expenditure` | 지출 내역 및 비용 귀속 | 417 | 미션3 신규 | SQL 비용 분석; 현재 budget.js의 두 프로그램 시연값과 직접 연결되지 않음 |
| `pbl3.generation_meta` | 가상 데이터 생성 기준일·버전 메타정보 | 1 | 미션3 신규 | 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음 |
| `pbl3.mileage_criteria` | 프로그램별 참여·수상 마일리지 기준 | 35 | 미션3 신규 | 참여·추천 특징/학생 활동 JSON; 만족도·일정 분석에서도 사용 |
| `pbl3.p2_effect` | 실행별 계수·표시명·오즈비 | 17 | 미션3 신규 | 시간대·출석 분석 → schedule JSON/회차 일정 점검 |
| `pbl3.p2_model_run` | 참여 예측 모델 실행·학습 범위·성능 | 1 | 미션3 신규 | 시간대·출석 분석 → schedule JSON/회차 일정 점검 |
| `pbl3.p2_session_factor` | 실행·회차·요인별 신청 감소 추정 | 1,288 | 미션3 신규 | 시간대·출석 분석 → schedule JSON/회차 일정 점검 |
| `pbl3.p2_slot_forecast` | 실행·회차·시간대별 예측 | 250 | 미션3 신규 | 시간대·출석 분석 → schedule JSON/회차 일정 점검 |
| `pbl3.p2_whatif_target` | 시간대 비교 대상 회차 | 10 | 미션3 신규 | 시간대·출석 분석 → schedule JSON/회차 일정 점검 |
| `pbl3.participation_coverage` | 참여 분석의 관측 범위 설정 | 1 | 미션3 신규 | 시간대·출석 분석 → schedule JSON/회차 일정 점검 |
| `pbl3.program` | 프로그램·행사 기준정보 | 35 | 미션3 신규 | 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음 |
| `pbl3.program_participant` | 회차별 신청·취소·출석 이력 | 6,759 | 미션3 신규 | 참여·추천 특징/학생 활동 JSON; 만족도·일정 분석에서도 사용 |
| `pbl3.program_session` | 프로그램의 개별 회차·시간·상태 | 184 | 미션3 신규 | 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음 |
| `pbl3.program_type` | 프로그램 유형 기준정보 | 6 | 미션3 신규 | 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음 |
| `pbl3.student` | 학생 소속·연락·동의 및 학적 정보 | 1,596 | 미션3 신규 | 참여·추천 특징/학생 활동 JSON; 만족도·일정 분석에서도 사용 |
| `pbl3.student_info_change_request` | 학생 정보 변경 요청과 처리 이력 | 117 | 미션3 신규 | 참여·추천 특징/학생 활동 JSON; 만족도·일정 분석에서도 사용 |
| `pbl3.survey` | 설문 조사 헤더 | 179 | 미션3 신규 | 만족도 분석 뷰·내보내기 → 만족도 진단 |
| `pbl3.survey_insight_setting` | 만족도 응답 품질 분석 설정 | 1 | 미션3 신규 | 만족도 분석 뷰·내보내기 → 만족도 진단 |
| `pbl3.survey_participation_setting` | 만족도·참여 연계 분석 설정 | 1 | 미션3 신규 | 만족도 분석 뷰·내보내기 → 만족도 진단 |
| `pbl3.survey_question` | 조사별 문항·유형·척도 | 1,074 | 미션3 신규 | 만족도 분석 뷰·내보내기 → 만족도 진단 |
| `pbl3.survey_question_category` | 문항 분류 기준정보 | 6 | 미션3 신규 | 만족도 분석 뷰·내보내기 → 만족도 진단 |
| `pbl3.survey_response` | 학생 응답 헤더·완료 상태 | 3,921 | 미션3 신규 | 만족도 분석 뷰·내보내기 → 만족도 진단 |
| `pbl3.survey_response_detail` | 응답별 문항의 점수 또는 서술 | 20,034 | 미션3 신규 | 만족도 분석 뷰·내보내기 → 만족도 진단 |
| `pbl3_truth.attendee_satisfaction` | 출석자별 가상 만족도 잠재 정답 | 5,376 | 미션3 신규 | 가상 생성·평가 전용; 직접 웹 API 없음 |
| `pbl3_truth.coef` | 가상 생성기의 계수 묶음 | 1 | 미션3 신규 | 가상 생성·평가 전용; 직접 웹 API 없음 |
| `pbl3_truth.program_latent` | 프로그램의 가상 잠재 속성 | 35 | 미션3 신규 | 가상 생성·평가 전용; 직접 웹 API 없음 |
| `pbl3_truth.student_latent` | 학생의 가상 잠재 속성 | 1,596 | 미션3 신규 | 가상 생성·평가 전용; 직접 웹 API 없음 |
| `pbl3_truth.type_grade_affinity` | 유형·학년별 가상 선호도 | 24 | 미션3 신규 | 가상 생성·평가 전용; 직접 웹 API 없음 |
| `public.academic_term` | 학년도·학기·기간 기준정보 | 8 | 기존·DDL 변경 없음 | Q01·Q02, 학생정보 승인·마일리지·소속별 집계의 기준정보 |
| `public.admin` | 관리자 하위유형 | 3 | 기존·DDL 변경 없음 | Q01 조회 조건, fn_assert_admin/permission, 승인 함수 |
| `public.app_user` | 로그인 계정·사용자 슈퍼타입 | 35 | 기존·DDL 변경 없음 | Q01 조회 조건, fn_assert_admin/permission, 승인 함수 |
| `public.attachment` | 신청 증빙파일 메타데이터 | 80 | 기존·DDL 변경 없음 | Q05~Q07, 마일리지 생성·승인·반려·취소·회수 함수 |
| `public.budget_item` | 예산 항목 기준정보 | 7 | 기존·DDL 변경 없음 | Q08·Q09, 지출 생성·승인·반려 함수 |
| `public.budget_project` | 예산 사업 및 운영 기간 | 2 | 기존·DDL 변경 없음 | Q08·Q09, 지출 생성·승인·반려 함수 |
| `public.campus` | 캠퍼스 기준정보 | 2 | 기존·DDL 변경 없음 | Q01·Q02, 학생정보 승인·마일리지·소속별 집계의 기준정보 |
| `public.change_log` | 업무 변경의 before/after 감사 원장 | 305 | 기존·DDL 변경 없음 | 모든 업무 함수의 변경 원장·T11 롤백 검증 |
| `public.college` | 단과대학 기준정보 | 2 | 기존·DDL 변경 없음 | Q01·Q02, 학생정보 승인·마일리지·소속별 집계의 기준정보 |
| `public.department` | 학과 기준정보 | 4 | 기존·DDL 변경 없음 | Q01·Q02, 학생정보 승인·마일리지·소속별 집계의 기준정보 |
| `public.expenditure` | 지출 내역 및 비용 귀속 | 42 | 기존·DDL 변경 없음 | Q08·Q09, 지출 생성·승인·반려 함수 |
| `public.expenditure_subject_type` | 지출 대상 유형 기준정보 | 3 | 기존·DDL 변경 없음 | Q08·Q09, 지출 생성·승인·반려 함수 |
| `public.initial_budget` | 사업·항목별 최초 예산과 집행 한도 | 14 | 기존·DDL 변경 없음 | Q08·Q09, 지출 생성·승인·반려 함수 |
| `public.mileage_application` | 신청 금액 스냅샷·승인·회수 원장 | 84 | 기존·DDL 변경 없음 | Q05~Q07, 마일리지 생성·승인·반려·취소·회수 함수 |
| `public.mileage_criteria` | 프로그램별 참여·수상 마일리지 기준 | 10 | 기존·DDL 변경 없음 | Q05~Q07, 마일리지 생성·승인·반려·취소·회수 함수 |
| `public.permission` | 업무 권한 기준정보 | 20 | 기존·DDL 변경 없음 | Q01 조회 조건, fn_assert_admin/permission, 승인 함수 |
| `public.professor` | 지출 관련 교수 기준정보 | 4 | 기존·DDL 변경 없음 | Q08·Q09, 지출 생성·승인·반려 함수 |
| `public.program` | 프로그램·행사 기준정보 | 10 | 기존·DDL 변경 없음 | Q05~Q07, 마일리지 생성·승인·반려·취소·회수 함수 |
| `public.program_type` | 프로그램 유형 기준정보 | 4 | 기존·DDL 변경 없음 | Q05~Q07, 마일리지 생성·승인·반려·취소·회수 함수 |
| `public.role` | 역할 기준정보 | 3 | 기존·DDL 변경 없음 | Q01 조회 조건, fn_assert_admin/permission, 승인 함수 |
| `public.role_permission` | 역할별 권한 연결 | 33 | 기존·DDL 변경 없음 | Q01 조회 조건, fn_assert_admin/permission, 승인 함수 |
| `public.student` | 학생 소속·연락·동의 및 학적 정보 | 32 | 기존·DDL 변경 없음 | Q01·Q02, 학생정보 승인·마일리지·소속별 집계의 기준정보 |
| `public.student_info_change_request` | 학생 정보 변경 요청과 처리 이력 | 10 | 기존·DDL 변경 없음 | Q01·Q02, 학생정보 승인·마일리지·소속별 집계의 기준정보 |
| `public.survey` | 설문 조사 헤더 | 6 | 기존·DDL 변경 없음 | Q10·Q11, analytics 만족도 뷰, 설문 검증 트리거 |
| `public.survey_question` | 조사별 문항·유형·척도 | 24 | 기존·DDL 변경 없음 | Q10·Q11, analytics 만족도 뷰, 설문 검증 트리거 |
| `public.survey_question_category` | 문항 분류 기준정보 | 4 | 기존·DDL 변경 없음 | Q10·Q11, analytics 만족도 뷰, 설문 검증 트리거 |
| `public.survey_response` | 학생 응답 헤더·완료 상태 | 132 | 기존·DDL 변경 없음 | Q10·Q11, analytics 만족도 뷰, 설문 검증 트리거 |
| `public.survey_response_detail` | 응답별 문항의 점수 또는 서술 | 522 | 기존·DDL 변경 없음 | Q10·Q11, analytics 만족도 뷰, 설문 검증 트리거 |
| `public.topcit_exam_round` | TOPCIT 시험 회차 | 4 | 기존·DDL 변경 없음 | Q03·Q04·Q12, TOPCIT 기반 마일리지 함수 |
| `public.topcit_mileage_criteria` | TOPCIT 점수 구간별 지급 기준 | 6 | 기존·DDL 변경 없음 | Q03·Q04·Q12, TOPCIT 기반 마일리지 함수 |
| `public.topcit_score` | 학생별 회차 성적 및 응시 당시 소속 스냅샷 | 110 | 기존·DDL 변경 없음 | Q03·Q04·Q12, TOPCIT 기반 마일리지 함수 |
| `public.user_role` | 사용자별 역할 연결 | 35 | 기존·DDL 변경 없음 | Q01 조회 조건, fn_assert_admin/permission, 승인 함수 |

## 3. 테이블별 전체 컬럼·키·관계·인덱스

컬럼의 NN은 NOT NULL이다. 후보키는 선언된 최소 키와 업무 의미를 구분한 정규화 검토의 결과이며, 모든 UNIQUE가 최소 후보키라는 의미는 아니다. 부분 UNIQUE는 해당 상태에만 적용된다. FK 74개는 참조 양쪽의 자료형 OID가 모두 일치하며 ON DELETE/UPDATE는 전부 NO ACTION이다. 부모 이력 보존에는 유리하지만 삭제 절차는 별도 정책이 필요하다.

제약 260개 = PK 63 + UNIQUE 19 + FK 74 + CHECK 101 + EXCLUDE 3. NN 353개는 별도 컬럼 속성이다. 인덱스는 일반표 123개, 물리화 뷰 3개. 사용자 트리거 5개, FK 내부 트리거 296개가 모두 O(일반 세션 활성), session_replication_role=origin. 미검증 제약·무효 인덱스·비활성 트리거는 재구축 카탈로그에서 0개다. 운영 설정의 검증 결과가 아니다.

### pbl3.academic_event

- 역할: 시험·행사 등 참여 제약 일정. 행 수 **8** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:56](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: event_id; event_name.
- 사용: 시간대·출석 분석 → schedule JSON/회차 일정 점검. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `event_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `event_name` | `character varying(80)` | Y | — |
| `event_type` | `character varying(20)` | Y | — |
| `start_date` | `date` | Y | — |
| `end_date` | `date` | Y | — |

주요 제약·관계:

- `academic_event_pkey`: `PRIMARY KEY (event_id)`; validated=True.
- `ck_p3_event_period`: `CHECK ((end_date >= start_date))`; validated=True.
- `ck_p3_event_type`: `CHECK (((event_type)::text = ANY ((ARRAY['MIDTERM'::character varying, 'FINAL'::character varying, 'OTHER'::character varying])::text[])))`; validated=True.
- `uq_p3_event`: `UNIQUE (event_name)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX academic_event_pkey ON pbl3.academic_event USING btree (event_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_p3_event ON pbl3.academic_event USING btree (event_name)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 0개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.academic_term

- 역할: 학년도·학기·기간 기준정보. 행 수 **8** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:43](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: term_id; (term_year,term_code); start_date와 end_date도 닫힌 비중첩 기간 제약에서 논리적 후보키.
- 사용: 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `term_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `term_year` | `smallint` | Y | — |
| `term_code` | `character varying(2)` | Y | — |
| `start_date` | `date` | Y | — |
| `end_date` | `date` | Y | — |

주요 제약·관계:

- `academic_term_pkey`: `PRIMARY KEY (term_id)`; validated=True.
- `ck_p3_term_code`: `CHECK (((term_code)::text = ANY ((ARRAY['1'::character varying, 'S'::character varying, '2'::character varying, 'W'::character varying])::text[])))`; validated=True.
- `ck_p3_term_period`: `CHECK ((end_date >= start_date))`; validated=True.
- `ex_p3_term_no_overlap`: `EXCLUDE USING gist (daterange(start_date, end_date, '[]'::text) WITH &&)`; validated=True.
- `uq_p3_term_year_code`: `UNIQUE (term_year, term_code)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX academic_term_pkey ON pbl3.academic_term USING btree (term_id)`; valid=True, ready=True.
- `CREATE INDEX ex_p3_term_no_overlap ON pbl3.academic_term USING gist (daterange(start_date, end_date, '[]'::text))`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_p3_term_year_code ON pbl3.academic_term USING btree (term_year, term_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.budget_item

- 역할: 예산 항목 기준정보. 행 수 **6** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:78](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: item_code.
- 사용: SQL 비용 분석; 현재 budget.js의 두 프로그램 시연값과 직접 연결되지 않음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `item_code` | `character varying(20)` | Y | — |
| `item_name` | `character varying(100)` | Y | — |

주요 제약·관계:

- `budget_item_pkey`: `PRIMARY KEY (item_code)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX budget_item_pkey ON pbl3.budget_item USING btree (item_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.campus

- 역할: 캠퍼스 기준정보. 행 수 **2** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:27](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: campus_code.
- 사용: 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `campus_code` | `character varying(10)` | Y | — |
| `campus_name` | `character varying(100)` | Y | — |

주요 제약·관계:

- `campus_pkey`: `PRIMARY KEY (campus_code)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX campus_pkey ON pbl3.campus USING btree (campus_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 4개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.course_timetable

- 역할: 학생별 학기 수업 시간표. 행 수 **1,268** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:123](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: course_id; (dept_code,grade,term_id,weekday_iso,start_time).
- 사용: 시간대·출석 분석 → schedule JSON/회차 일정 점검. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `course_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `dept_code` | `character varying(10)` | Y | — |
| `grade` | `smallint` | Y | — |
| `term_id` | `integer` | Y | — |
| `weekday_iso` | `smallint` | Y | — |
| `start_time` | `time without time zone` | Y | — |
| `end_time` | `time without time zone` | Y | — |
| `course_label` | `character varying(80)` | Y | — |

주요 제약·관계:

- `ck_p3_course_grade`: `CHECK (((grade >= 1) AND (grade <= 4)))`; validated=True.
- `ck_p3_course_time`: `CHECK ((end_time > start_time))`; validated=True.
- `ck_p3_course_weekday`: `CHECK (((weekday_iso >= 1) AND (weekday_iso <= 7)))`; validated=True.
- `course_timetable_pkey`: `PRIMARY KEY (course_id)`; validated=True.
- `fk_p3_course_dept`: `FOREIGN KEY (dept_code) REFERENCES pbl3.department(dept_code)`; validated=True; 참조 `pbl3.department`, 자료형 일치=True.
- `fk_p3_course_term`: `FOREIGN KEY (term_id) REFERENCES pbl3.academic_term(term_id)`; validated=True; 참조 `pbl3.academic_term`, 자료형 일치=True.
- `uq_p3_course_slot`: `UNIQUE (dept_code, grade, term_id, weekday_iso, start_time)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX course_timetable_pkey ON pbl3.course_timetable USING btree (course_id)`; valid=True, ready=True.
- `CREATE INDEX ix_p3_course_term ON pbl3.course_timetable USING btree (term_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_p3_course_slot ON pbl3.course_timetable USING btree (dept_code, grade, term_id, weekday_iso, start_time)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 4개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.department

- 역할: 학과 기준정보. 행 수 **8** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:32](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: dept_code.
- 사용: 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `dept_code` | `character varying(10)` | Y | — |
| `dept_name` | `character varying(100)` | Y | — |
| `campus_code` | `character varying(10)` | Y | — |
| `track_type` | `character(3)` | Y | — |

주요 제약·관계:

- `ck_p3_department_track`: `CHECK ((track_type = ANY (ARRAY['ENG'::bpchar, 'DAI'::bpchar])))`; validated=True.
- `department_pkey`: `PRIMARY KEY (dept_code)`; validated=True.
- `fk_p3_department_campus`: `FOREIGN KEY (campus_code) REFERENCES pbl3.campus(campus_code)`; validated=True; 참조 `pbl3.campus`, 자료형 일치=True.

인덱스:

- `CREATE UNIQUE INDEX department_pkey ON pbl3.department USING btree (dept_code)`; valid=True, ready=True.
- `CREATE INDEX ix_p3_department_campus ON pbl3.department USING btree (campus_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 8개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.expenditure

- 역할: 지출 내역 및 비용 귀속. 행 수 **417** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:274](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: expenditure_id.
- 사용: SQL 비용 분석; 현재 budget.js의 두 프로그램 시연값과 직접 연결되지 않음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `expenditure_id` | `bigint` | Y | ` IDENTITY ALWAYS` |
| `program_id` | `integer` | Y | — |
| `session_id` | `integer` | N | — |
| `budget_item_code` | `character varying(20)` | Y | — |
| `expenditure_date` | `date` | Y | — |
| `amount` | `bigint` | Y | — |
| `description` | `character varying(200)` | Y | — |
| `status` | `character varying(10)` | Y | — |
| `comment` | `character varying(200)` | N | — |

주요 제약·관계:

- `ck_p3_exp_amount`: `CHECK ((amount > 0))`; validated=True.
- `ck_p3_exp_status`: `CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying, 'REJECTED'::character varying, 'CANCELLED'::character varying])::text[])))`; validated=True.
- `expenditure_pkey`: `PRIMARY KEY (expenditure_id)`; validated=True.
- `fk_p3_exp_item`: `FOREIGN KEY (budget_item_code) REFERENCES pbl3.budget_item(item_code)`; validated=True; 참조 `pbl3.budget_item`, 자료형 일치=True.
- `fk_p3_exp_program`: `FOREIGN KEY (program_id) REFERENCES pbl3.program(program_id)`; validated=True; 참조 `pbl3.program`, 자료형 일치=True.
- `fk_p3_exp_session`: `FOREIGN KEY (session_id) REFERENCES pbl3.program_session(session_id)`; validated=True; 참조 `pbl3.program_session`, 자료형 일치=True.

인덱스:

- `CREATE UNIQUE INDEX expenditure_pkey ON pbl3.expenditure USING btree (expenditure_id)`; valid=True, ready=True.
- `CREATE INDEX ix_p3_exp_program ON pbl3.expenditure USING btree (program_id)`; valid=True, ready=True.
- `CREATE INDEX ix_p3_exp_session ON pbl3.expenditure USING btree (session_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 6개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.generation_meta

- 역할: 가상 데이터 생성 기준일·버전 메타정보. 행 수 **1** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:294](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: 선언된 PK/UNIQUE 없음; singleton 의도만 주석/생성기에서 확인.
- 사용: 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `as_of_date` | `date` | Y | — |
| `generator_ver` | `character varying(20)` | Y | — |
| `generated_at` | `timestamp with time zone` | Y | `now()` |

주요 제약·관계:

- 선언된 PK/UNIQUE/FK/CHECK/EXCLUDE 없음.

인덱스:

- 없음.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 0개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.mileage_criteria

- 역할: 프로그램별 참여·수상 마일리지 기준. 행 수 **35** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:159](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: program_id.
- 사용: 참여·추천 특징/학생 활동 JSON; 만족도·일정 분석에서도 사용. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `program_id` | `integer` | Y | — |
| `participation_mileage` | `integer` | N | — |
| `award_mileage` | `integer` | N | — |

주요 제약·관계:

- `ck_p3_mc_value`: `CHECK (((participation_mileage IS NOT NULL) OR (award_mileage IS NOT NULL)))`; validated=True.
- `fk_p3_mc_program`: `FOREIGN KEY (program_id) REFERENCES pbl3.program(program_id)`; validated=True; 참조 `pbl3.program`, 자료형 일치=True.
- `mileage_criteria_pkey`: `PRIMARY KEY (program_id)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX mileage_criteria_pkey ON pbl3.mileage_criteria USING btree (program_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.p2_effect

- 역할: 실행별 계수·표시명·오즈비. 행 수 **17** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/15_pbl3_participation.sql:109](../../pbl3/15_pbl3_participation.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: (run_id,feature).
- 사용: 시간대·출석 분석 → schedule JSON/회차 일정 점검. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `run_id` | `integer` | Y | — |
| `feature` | `character varying(60)` | Y | — |
| `label` | `character varying(60)` | Y | — |
| `coef` | `numeric(8,4)` | Y | — |
| `odds_ratio` | `numeric(8,4)` | Y | — |

주요 제약·관계:

- `p2_effect_run_id_fkey`: `FOREIGN KEY (run_id) REFERENCES pbl3.p2_model_run(run_id)`; validated=True; 참조 `pbl3.p2_model_run`, 자료형 일치=True.
- `pk_p2_effect`: `PRIMARY KEY (run_id, feature)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX pk_p2_effect ON pbl3.p2_effect USING btree (run_id, feature)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.p2_model_run

- 역할: 참여 예측 모델 실행·학습 범위·성능. 행 수 **1** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/15_pbl3_participation.sql:96](../../pbl3/15_pbl3_participation.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: run_id.
- 사용: 시간대·출석 분석 → schedule JSON/회차 일정 점검. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `run_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `created_at` | `timestamp with time zone` | Y | `now()` |
| `model_name` | `character varying(60)` | Y | — |
| `train_until` | `date` | Y | — |
| `n_train` | `integer` | Y | — |
| `n_test` | `integer` | Y | — |
| `test_auc` | `numeric(5,3)` | N | — |
| `test_session_mae` | `numeric(8,2)` | N | — |
| `test_session_mape` | `numeric(6,3)` | N | — |
| `note` | `text` | N | — |

주요 제약·관계:

- `p2_model_run_pkey`: `PRIMARY KEY (run_id)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX p2_model_run_pkey ON pbl3.p2_model_run USING btree (run_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 6개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.p2_session_factor

- 역할: 실행·회차·요인별 신청 감소 추정. 행 수 **1,288** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/15_pbl3_participation.sql:118](../../pbl3/15_pbl3_participation.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: (run_id,session_id,factor).
- 사용: 시간대·출석 분석 → schedule JSON/회차 일정 점검. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `run_id` | `integer` | Y | — |
| `session_id` | `integer` | Y | — |
| `factor` | `character varying(40)` | Y | — |
| `label` | `character varying(60)` | Y | — |
| `affected_students` | `integer` | Y | — |
| `predicted_now` | `numeric(8,2)` | Y | — |
| `predicted_without` | `numeric(8,2)` | Y | — |
| `lost_registrations` | `numeric(8,2)` | Y | — |

주요 제약·관계:

- `p2_session_factor_run_id_fkey`: `FOREIGN KEY (run_id) REFERENCES pbl3.p2_model_run(run_id)`; validated=True; 참조 `pbl3.p2_model_run`, 자료형 일치=True.
- `p2_session_factor_session_id_fkey`: `FOREIGN KEY (session_id) REFERENCES pbl3.program_session(session_id)`; validated=True; 참조 `pbl3.program_session`, 자료형 일치=True.
- `pk_p2_session_factor`: `PRIMARY KEY (run_id, session_id, factor)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX pk_p2_session_factor ON pbl3.p2_session_factor USING btree (run_id, session_id, factor)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 4개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.p2_slot_forecast

- 역할: 실행·회차·시간대별 예측. 행 수 **250** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/15_pbl3_participation.sql:130](../../pbl3/15_pbl3_participation.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: (run_id,session_id,weekday_iso,start_time).
- 사용: 시간대·출석 분석 → schedule JSON/회차 일정 점검. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `run_id` | `integer` | Y | — |
| `session_id` | `integer` | Y | — |
| `weekday_iso` | `smallint` | Y | — |
| `start_time` | `time without time zone` | Y | — |
| `slot_date` | `date` | Y | — |
| `is_current` | `boolean` | Y | — |
| `eligible` | `integer` | Y | — |
| `conflict_rate` | `numeric(5,3)` | Y | — |
| `near_exam` | `boolean` | Y | — |
| `predicted_registered` | `numeric(8,2)` | Y | — |
| `predicted_attended` | `numeric(8,2)` | Y | — |

주요 제약·관계:

- `p2_slot_forecast_run_id_fkey`: `FOREIGN KEY (run_id) REFERENCES pbl3.p2_model_run(run_id)`; validated=True; 참조 `pbl3.p2_model_run`, 자료형 일치=True.
- `p2_slot_forecast_session_id_fkey`: `FOREIGN KEY (session_id) REFERENCES pbl3.program_session(session_id)`; validated=True; 참조 `pbl3.program_session`, 자료형 일치=True.
- `pk_p2_slot_forecast`: `PRIMARY KEY (run_id, session_id, weekday_iso, start_time)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX pk_p2_slot_forecast ON pbl3.p2_slot_forecast USING btree (run_id, session_id, weekday_iso, start_time)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 4개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.p2_whatif_target

- 역할: 시간대 비교 대상 회차. 행 수 **10** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/15_pbl3_participation.sql:29](../../pbl3/15_pbl3_participation.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: session_id.
- 사용: 시간대·출석 분석 → schedule JSON/회차 일정 점검. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `session_id` | `integer` | Y | — |
| `reason` | `character varying(100)` | Y | — |

주요 제약·관계:

- `p2_whatif_target_pkey`: `PRIMARY KEY (session_id)`; validated=True.
- `p2_whatif_target_session_id_fkey`: `FOREIGN KEY (session_id) REFERENCES pbl3.program_session(session_id)`; validated=True; 참조 `pbl3.program_session`, 자료형 일치=True.

인덱스:

- `CREATE UNIQUE INDEX p2_whatif_target_pkey ON pbl3.p2_whatif_target USING btree (session_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.participation_coverage

- 역할: 참여 분석의 관측 범위 설정. 행 수 **1** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/14_pbl3_survey_insight.sql:36](../../pbl3/14_pbl3_survey_insight.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: data_source='pbl3'.
- 사용: 시간대·출석 분석 → schedule JSON/회차 일정 점검. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `data_source` | `text` | Y | — |
| `observed_from` | `timestamp with time zone` | Y | — |
| `observed_through` | `timestamp with time zone` | Y | — |
| `evidence` | `text` | Y | — |

주요 제약·관계:

- `participation_coverage_check`: `CHECK ((observed_from <= observed_through))`; validated=True.
- `participation_coverage_data_source_check`: `CHECK ((data_source = 'pbl3'::text))`; validated=True.
- `participation_coverage_pkey`: `PRIMARY KEY (data_source)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX participation_coverage_pkey ON pbl3.participation_coverage USING btree (data_source)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 0개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.program

- 역할: 프로그램·행사 기준정보. 행 수 **35** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:145](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: program_id; program_name.
- 사용: 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `program_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `program_type_code` | `character varying(20)` | Y | — |
| `program_name` | `character varying(100)` | Y | — |
| `program_date` | `date` | Y | — |
| `organizer` | `character varying(50)` | N | — |
| `capacity` | `integer` | N | — |
| `series_key` | `character varying(40)` | Y | — |

주요 제약·관계:

- `ck_p3_program_capacity`: `CHECK (((capacity IS NULL) OR (capacity > 0)))`; validated=True.
- `fk_p3_program_type`: `FOREIGN KEY (program_type_code) REFERENCES pbl3.program_type(program_type_code)`; validated=True; 참조 `pbl3.program_type`, 자료형 일치=True.
- `program_pkey`: `PRIMARY KEY (program_id)`; validated=True.
- `uq_p3_program_name`: `UNIQUE (program_name)`; validated=True.

인덱스:

- `CREATE INDEX ix_p3_program_type ON pbl3.program USING btree (program_type_code)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX program_pkey ON pbl3.program USING btree (program_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_p3_program_name ON pbl3.program USING btree (program_name)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 12개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.program_participant

- 역할: 회차별 신청·취소·출석 이력. 행 수 **6,759** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:189](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: (session_id,student_no).
- 사용: 참여·추천 특징/학생 활동 JSON; 만족도·일정 분석에서도 사용. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `session_id` | `integer` | Y | — |
| `student_no` | `character varying(20)` | Y | — |
| `attendance_status` | `character varying(12)` | Y | — |
| `registered_at` | `timestamp with time zone` | Y | — |
| `attended_at` | `timestamp with time zone` | N | — |

주요 제약·관계:

- `ck_p3_participant_attended`: `CHECK ((((attendance_status)::text = 'ATTENDED'::text) = (attended_at IS NOT NULL)))`; validated=True.
- `ck_p3_participant_status`: `CHECK (((attendance_status)::text = ANY ((ARRAY['REGISTERED'::character varying, 'ATTENDED'::character varying, 'NO_SHOW'::character varying, 'CANCELLED'::character varying])::text[])))`; validated=True.
- `fk_p3_participant_session`: `FOREIGN KEY (session_id) REFERENCES pbl3.program_session(session_id)`; validated=True; 참조 `pbl3.program_session`, 자료형 일치=True.
- `fk_p3_participant_student`: `FOREIGN KEY (student_no) REFERENCES pbl3.student(student_no)`; validated=True; 참조 `pbl3.student`, 자료형 일치=True.
- `pk_p3_participant`: `PRIMARY KEY (session_id, student_no)`; validated=True.

인덱스:

- `CREATE INDEX ix_p3_participant_student ON pbl3.program_participant USING btree (student_no, attendance_status)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX pk_p3_participant ON pbl3.program_participant USING btree (session_id, student_no)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 4개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.program_session

- 역할: 프로그램의 개별 회차·시간·상태. 행 수 **184** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:167](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: session_id; (program_id,session_no).
- 사용: 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `session_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `program_id` | `integer` | Y | — |
| `session_no` | `smallint` | Y | — |
| `session_date` | `date` | Y | — |
| `start_time` | `time without time zone` | Y | — |
| `end_time` | `time without time zone` | Y | — |
| `campus_code` | `character varying(10)` | N | — |
| `location_name` | `character varying(80)` | Y | — |
| `delivery_mode` | `character varying(10)` | Y | — |
| `session_status` | `character varying(10)` | Y | — |

주요 제약·관계:

- `ck_p3_session_campus`: `CHECK ((((delivery_mode)::text = 'ONLINE'::text) = (campus_code IS NULL)))`; validated=True.
- `ck_p3_session_mode`: `CHECK (((delivery_mode)::text = ANY ((ARRAY['OFFLINE'::character varying, 'ONLINE'::character varying])::text[])))`; validated=True.
- `ck_p3_session_no`: `CHECK ((session_no >= 1))`; validated=True.
- `ck_p3_session_status`: `CHECK (((session_status)::text = ANY ((ARRAY['COMPLETED'::character varying, 'SCHEDULED'::character varying])::text[])))`; validated=True.
- `ck_p3_session_time`: `CHECK ((end_time > start_time))`; validated=True.
- `fk_p3_session_campus`: `FOREIGN KEY (campus_code) REFERENCES pbl3.campus(campus_code)`; validated=True; 참조 `pbl3.campus`, 자료형 일치=True.
- `fk_p3_session_program`: `FOREIGN KEY (program_id) REFERENCES pbl3.program(program_id)`; validated=True; 참조 `pbl3.program`, 자료형 일치=True.
- `program_session_pkey`: `PRIMARY KEY (session_id)`; validated=True.
- `uq_p3_session`: `UNIQUE (program_id, session_no)`; validated=True.

인덱스:

- `CREATE INDEX ix_p3_session_date ON pbl3.program_session USING btree (session_date)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX program_session_pkey ON pbl3.program_session USING btree (session_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_p3_session ON pbl3.program_session USING btree (program_id, session_no)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 16개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.program_type

- 역할: 프로그램 유형 기준정보. 행 수 **6** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:67](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: program_type_code.
- 사용: 미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `program_type_code` | `character varying(20)` | Y | — |
| `program_type_name` | `character varying(50)` | Y | — |

주요 제약·관계:

- `program_type_pkey`: `PRIMARY KEY (program_type_code)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX program_type_pkey ON pbl3.program_type USING btree (program_type_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.student

- 역할: 학생 소속·연락·동의 및 학적 정보. 행 수 **1,596** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:88](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: student_no.
- 사용: 참여·추천 특징/학생 활동 JSON; 만족도·일정 분석에서도 사용. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `student_no` | `character varying(20)` | Y | — |
| `dept_code` | `character varying(10)` | Y | — |
| `grade` | `smallint` | N | — |
| `enrollment_status` | `character varying(10)` | Y | — |
| `status_change_type` | `character varying(20)` | N | — |
| `status_change_date` | `date` | N | — |
| `admission_type` | `character varying(10)` | Y | — |
| `admission_date` | `date` | Y | — |
| `sms_opt_in` | `boolean` | Y | `true` |

주요 제약·관계:

- `ck_p3_student_admission`: `CHECK (((admission_type)::text = ANY ((ARRAY['NEW'::character varying, 'TRANSFER'::character varying])::text[])))`; validated=True.
- `ck_p3_student_change_pair`: `CHECK (((status_change_type IS NULL) = (status_change_date IS NULL)))`; validated=True.
- `ck_p3_student_grade`: `CHECK (((grade IS NULL) OR ((grade >= 1) AND (grade <= 4))))`; validated=True.
- `ck_p3_student_status`: `CHECK (((enrollment_status)::text = ANY ((ARRAY['ENROLLED'::character varying, 'ON_LEAVE'::character varying, 'GRADUATED'::character varying, 'WITHDRAWN'::character varying])::text[])))`; validated=True.
- `fk_p3_student_department`: `FOREIGN KEY (dept_code) REFERENCES pbl3.department(dept_code)`; validated=True; 참조 `pbl3.department`, 자료형 일치=True.
- `student_pkey`: `PRIMARY KEY (student_no)`; validated=True.

인덱스:

- `CREATE INDEX ix_p3_student_dept ON pbl3.student USING btree (dept_code)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX student_pkey ON pbl3.student USING btree (student_no)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 10개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.student_info_change_request

- 역할: 학생 정보 변경 요청과 처리 이력. 행 수 **117** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:107](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: request_id.
- 사용: 참여·추천 특징/학생 활동 JSON; 만족도·일정 분석에서도 사용. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `request_id` | `bigint` | Y | ` IDENTITY ALWAYS` |
| `student_no` | `character varying(20)` | Y | — |
| `field_name` | `character varying(30)` | Y | — |
| `old_value` | `character varying(200)` | N | — |
| `new_value` | `character varying(200)` | Y | — |
| `requested_at` | `timestamp with time zone` | Y | — |
| `status` | `character varying(10)` | Y | — |
| `processed_at` | `timestamp with time zone` | N | — |

주요 제약·관계:

- `ck_p3_sicr_field`: `CHECK (((field_name)::text = ANY ((ARRAY['phone_number'::character varying, 'email'::character varying, 'sms_opt_in'::character varying])::text[])))`; validated=True.
- `ck_p3_sicr_status`: `CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying, 'REJECTED'::character varying])::text[])))`; validated=True.
- `fk_p3_sicr_student`: `FOREIGN KEY (student_no) REFERENCES pbl3.student(student_no)`; validated=True; 참조 `pbl3.student`, 자료형 일치=True.
- `student_info_change_request_pkey`: `PRIMARY KEY (request_id)`; validated=True.

인덱스:

- `CREATE INDEX ix_p3_sicr_student ON pbl3.student_info_change_request USING btree (student_no)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX student_info_change_request_pkey ON pbl3.student_info_change_request USING btree (request_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.survey

- 역할: 설문 조사 헤더. 행 수 **179** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:206](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: survey_id; session_id.
- 사용: 만족도 분석 뷰·내보내기 → 만족도 진단. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `survey_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `program_id` | `integer` | Y | — |
| `session_id` | `integer` | Y | — |
| `survey_name` | `character varying(100)` | Y | — |
| `start_date` | `date` | Y | — |
| `end_date` | `date` | Y | — |
| `status` | `character varying(10)` | Y | — |

주요 제약·관계:

- `ck_p3_survey_period`: `CHECK ((end_date >= start_date))`; validated=True.
- `ck_p3_survey_status`: `CHECK (((status)::text = ANY ((ARRAY['DRAFT'::character varying, 'OPEN'::character varying, 'CLOSED'::character varying])::text[])))`; validated=True.
- `fk_p3_survey_program`: `FOREIGN KEY (program_id) REFERENCES pbl3.program(program_id)`; validated=True; 참조 `pbl3.program`, 자료형 일치=True.
- `fk_p3_survey_session`: `FOREIGN KEY (session_id) REFERENCES pbl3.program_session(session_id)`; validated=True; 참조 `pbl3.program_session`, 자료형 일치=True.
- `survey_pkey`: `PRIMARY KEY (survey_id)`; validated=True.
- `uq_p3_survey_session`: `UNIQUE (session_id)`; validated=True.

인덱스:

- `CREATE INDEX ix_p3_survey_program ON pbl3.survey USING btree (program_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX survey_pkey ON pbl3.survey USING btree (survey_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_p3_survey_session ON pbl3.survey USING btree (session_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 8개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.survey_insight_setting

- 역할: 만족도 응답 품질 분석 설정. 행 수 **1** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/14_pbl3_survey_insight.sql:19](../../pbl3/14_pbl3_survey_insight.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: setting_id=1.
- 사용: 만족도 분석 뷰·내보내기 → 만족도 진단. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `setting_id` | `smallint` | Y | `1` |
| `absolute_seconds` | `double precision` | Y | `2` |
| `relative_fraction` | `double precision` | Y | `0.25` |
| `relative_percentile` | `double precision` | Y | `0.1` |
| `min_cohort` | `integer` | Y | `10` |
| `min_questions` | `integer` | Y | `4` |
| `speed_mode` | `text` | Y | `'either'::text` |
| `fast_penalty` | `integer` | Y | `40` |
| `straight_penalty` | `integer` | Y | `15` |
| `interaction_penalty` | `integer` | Y | `20` |
| `suspicious_below` | `integer` | Y | `70` |

주요 제약·관계:

- `survey_insight_setting_absolute_seconds_check`: `CHECK (((absolute_seconds > (0)::double precision) AND (absolute_seconds < (600)::double precision)))`; validated=True.
- `survey_insight_setting_fast_penalty_check`: `CHECK (((fast_penalty >= 0) AND (fast_penalty <= 100)))`; validated=True.
- `survey_insight_setting_interaction_penalty_check`: `CHECK (((interaction_penalty >= 0) AND (interaction_penalty <= 100)))`; validated=True.
- `survey_insight_setting_min_cohort_check`: `CHECK ((min_cohort >= 2))`; validated=True.
- `survey_insight_setting_min_questions_check`: `CHECK ((min_questions >= 2))`; validated=True.
- `survey_insight_setting_pkey`: `PRIMARY KEY (setting_id)`; validated=True.
- `survey_insight_setting_relative_fraction_check`: `CHECK (((relative_fraction > (0)::double precision) AND (relative_fraction < (1)::double precision)))`; validated=True.
- `survey_insight_setting_relative_percentile_check`: `CHECK (((relative_percentile > (0)::double precision) AND (relative_percentile < (1)::double precision)))`; validated=True.
- `survey_insight_setting_setting_id_check`: `CHECK ((setting_id = 1))`; validated=True.
- `survey_insight_setting_speed_mode_check`: `CHECK ((speed_mode = ANY (ARRAY['absolute'::text, 'relative'::text, 'either'::text, 'both'::text])))`; validated=True.
- `survey_insight_setting_straight_penalty_check`: `CHECK (((straight_penalty >= 0) AND (straight_penalty <= 100)))`; validated=True.
- `survey_insight_setting_suspicious_below_check`: `CHECK (((suspicious_below >= 0) AND (suspicious_below <= 100)))`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX survey_insight_setting_pkey ON pbl3.survey_insight_setting USING btree (setting_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 0개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.survey_participation_setting

- 역할: 만족도·참여 연계 분석 설정. 행 수 **1** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/14_pbl3_survey_insight.sql:260](../../pbl3/14_pbl3_survey_insight.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: setting_id=1.
- 사용: 만족도 분석 뷰·내보내기 → 만족도 진단. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `setting_id` | `smallint` | Y | `1` |
| `attendance_connected` | `boolean` | Y | `true` |
| `opportunity_connected` | `boolean` | Y | `true` |

주요 제약·관계:

- `survey_participation_setting_pkey`: `PRIMARY KEY (setting_id)`; validated=True.
- `survey_participation_setting_setting_id_check`: `CHECK ((setting_id = 1))`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX survey_participation_setting_pkey ON pbl3.survey_participation_setting USING btree (setting_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 0개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.survey_question

- 역할: 조사별 문항·유형·척도. 행 수 **1,074** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:222](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: question_id; (survey_id,display_order).
- 사용: 만족도 분석 뷰·내보내기 → 만족도 진단. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `question_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `survey_id` | `integer` | Y | — |
| `category_code` | `character varying(20)` | Y | — |
| `display_order` | `smallint` | Y | — |
| `question_text` | `character varying(200)` | Y | — |
| `question_type` | `character varying(15)` | Y | — |
| `scale_max` | `smallint` | N | — |

주요 제약·관계:

- `ck_p3_question_scale`: `CHECK (((((question_type)::text = 'SCALE'::text) AND (scale_max = 5)) OR (((question_type)::text = 'TEXT'::text) AND (scale_max IS NULL))))`; validated=True.
- `ck_p3_question_type`: `CHECK (((question_type)::text = ANY ((ARRAY['SCALE'::character varying, 'TEXT'::character varying])::text[])))`; validated=True.
- `fk_p3_question_category`: `FOREIGN KEY (category_code) REFERENCES pbl3.survey_question_category(category_code)`; validated=True; 참조 `pbl3.survey_question_category`, 자료형 일치=True.
- `fk_p3_question_survey`: `FOREIGN KEY (survey_id) REFERENCES pbl3.survey(survey_id)`; validated=True; 참조 `pbl3.survey`, 자료형 일치=True.
- `survey_question_pkey`: `PRIMARY KEY (question_id)`; validated=True.
- `uq_p3_question_order`: `UNIQUE (survey_id, display_order)`; validated=True.

인덱스:

- `CREATE INDEX ix_p3_question_category ON pbl3.survey_question USING btree (category_code)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX survey_question_pkey ON pbl3.survey_question USING btree (question_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_p3_question_order ON pbl3.survey_question USING btree (survey_id, display_order)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 6개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.survey_question_category

- 역할: 문항 분류 기준정보. 행 수 **6** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:72](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: category_code.
- 사용: 만족도 분석 뷰·내보내기 → 만족도 진단. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `category_code` | `character varying(20)` | Y | — |
| `category_name` | `character varying(50)` | Y | — |
| `description` | `character varying(200)` | N | — |

주요 제약·관계:

- `survey_question_category_pkey`: `PRIMARY KEY (category_code)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX survey_question_category_pkey ON pbl3.survey_question_category USING btree (category_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.survey_response

- 역할: 학생 응답 헤더·완료 상태. 행 수 **3,921** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:239](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: response_id; (survey_id,student_no).
- 사용: 만족도 분석 뷰·내보내기 → 만족도 진단. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `response_id` | `bigint` | Y | ` IDENTITY ALWAYS` |
| `survey_id` | `integer` | Y | — |
| `student_no` | `character varying(20)` | Y | — |
| `grade_at_response` | `smallint` | Y | — |
| `dept_code_at_response` | `character varying(10)` | Y | — |
| `responded_at` | `timestamp with time zone` | Y | — |
| `started_at` | `timestamp with time zone` | N | — |
| `is_completed` | `boolean` | Y | — |

주요 제약·관계:

- `ck_p3_response_grade`: `CHECK (((grade_at_response >= 1) AND (grade_at_response <= 4)))`; validated=True.
- `ck_p3_response_started`: `CHECK (((started_at IS NULL) OR (started_at < responded_at)))`; validated=True.
- `fk_p3_response_dept`: `FOREIGN KEY (dept_code_at_response) REFERENCES pbl3.department(dept_code)`; validated=True; 참조 `pbl3.department`, 자료형 일치=True.
- `fk_p3_response_student`: `FOREIGN KEY (student_no) REFERENCES pbl3.student(student_no)`; validated=True; 참조 `pbl3.student`, 자료형 일치=True.
- `fk_p3_response_survey`: `FOREIGN KEY (survey_id) REFERENCES pbl3.survey(survey_id)`; validated=True; 참조 `pbl3.survey`, 자료형 일치=True.
- `survey_response_pkey`: `PRIMARY KEY (response_id)`; validated=True.
- `uq_p3_response`: `UNIQUE (survey_id, student_no)`; validated=True.

인덱스:

- `CREATE INDEX ix_p3_response_student ON pbl3.survey_response USING btree (student_no)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX survey_response_pkey ON pbl3.survey_response USING btree (response_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_p3_response ON pbl3.survey_response USING btree (survey_id, student_no)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 8개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3.survey_response_detail

- 역할: 응답별 문항의 점수 또는 서술. 행 수 **20,034** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:257](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: (response_id,question_id).
- 사용: 만족도 분석 뷰·내보내기 → 만족도 진단. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `response_id` | `bigint` | Y | — |
| `question_id` | `integer` | Y | — |
| `score` | `smallint` | N | — |
| `text_answer` | `character varying(500)` | N | — |

주요 제약·관계:

- `ck_p3_detail_answer`: `CHECK ((((score IS NOT NULL) AND (text_answer IS NULL)) OR ((score IS NULL) AND (text_answer IS NOT NULL))))`; validated=True.
- `ck_p3_detail_score`: `CHECK (((score IS NULL) OR ((score >= 1) AND (score <= 5))))`; validated=True.
- `fk_p3_detail_question`: `FOREIGN KEY (question_id) REFERENCES pbl3.survey_question(question_id)`; validated=True; 참조 `pbl3.survey_question`, 자료형 일치=True.
- `fk_p3_detail_response`: `FOREIGN KEY (response_id) REFERENCES pbl3.survey_response(response_id)`; validated=True; 참조 `pbl3.survey_response`, 자료형 일치=True.
- `pk_p3_detail`: `PRIMARY KEY (response_id, question_id)`; validated=True.

인덱스:

- `CREATE INDEX ix_p3_detail_question ON pbl3.survey_response_detail USING btree (question_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX pk_p3_detail ON pbl3.survey_response_detail USING btree (response_id, question_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 4개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3_truth.attendee_satisfaction

- 역할: 출석자별 가상 만족도 잠재 정답. 행 수 **5,376** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:426](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: (session_id,student_no).
- 사용: 가상 생성·평가 전용; 직접 웹 API 없음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `session_id` | `integer` | Y | — |
| `student_no` | `character varying(20)` | Y | — |
| `true_content` | `numeric` | Y | — |
| `true_instructor` | `numeric` | Y | — |
| `true_operation` | `numeric` | Y | — |
| `true_facility` | `numeric` | Y | — |
| `true_schedule` | `numeric` | Y | — |
| `is_straightliner` | `boolean` | Y | — |
| `is_speeder` | `boolean` | Y | — |

주요 제약·관계:

- `pk_p3t_sat`: `PRIMARY KEY (session_id, student_no)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX pk_p3t_sat ON pbl3_truth.attendee_satisfaction USING btree (session_id, student_no)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 0개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3_truth.coef

- 역할: 가상 생성기의 계수 묶음. 행 수 **1** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:350](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: 선언된 PK/UNIQUE 없음; 단일 효과계수 세트 의도.
- 사용: 가상 생성·평가 전용; 직접 웹 API 없음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `reg_intercept` | `numeric` | Y | — |
| `reg_engagement` | `numeric` | Y | — |
| `reg_class_conflict` | `numeric` | Y | — |
| `reg_near_exam` | `numeric` | Y | — |
| `reg_vacation` | `numeric` | Y | — |
| `reg_session_fatigue` | `numeric` | Y | — |
| `reg_prev_content` | `numeric` | Y | — |
| `reg_returning` | `numeric` | Y | — |
| `ret_content` | `numeric` | Y | — |
| `ret_instructor` | `numeric` | Y | — |
| `ret_operation` | `numeric` | Y | — |
| `reg_cross_campus` | `numeric` | Y | — |
| `reg_online` | `numeric` | Y | — |
| `reg_friday` | `numeric` | Y | — |
| `reg_saturday` | `numeric` | Y | — |
| `reg_evening` | `numeric` | Y | — |
| `reg_mileage_per_pt` | `numeric` | Y | — |
| `reg_program_appeal` | `numeric` | Y | — |
| `att_intercept` | `numeric` | Y | — |
| `att_engagement` | `numeric` | Y | — |
| `att_class_conflict` | `numeric` | Y | — |
| `att_near_exam` | `numeric` | Y | — |
| `att_online` | `numeric` | Y | — |
| `att_cross_campus` | `numeric` | Y | — |
| `att_evening` | `numeric` | Y | — |
| `cancel_rate` | `numeric` | Y | — |
| `sat_mean_content` | `numeric` | Y | — |
| `sat_mean_instructor` | `numeric` | Y | — |
| `sat_mean_operation` | `numeric` | Y | — |
| `sat_mean_facility` | `numeric` | Y | — |
| `sat_mean_schedule` | `numeric` | Y | — |
| `sat_quality_content` | `numeric` | Y | — |
| `sat_quality_instr` | `numeric` | Y | — |
| `sat_quality_oper` | `numeric` | Y | — |
| `sat_engagement` | `numeric` | Y | — |
| `sat_conflict_sched` | `numeric` | Y | — |
| `sat_noise_sd` | `numeric` | Y | — |
| `straightline_base` | `numeric` | Y | — |
| `straightline_low_eng` | `numeric` | Y | — |
| `eng_transfer_dai` | `numeric` | Y | — |
| `eng_fading_drop` | `numeric` | Y | — |
| `fading_ratio` | `numeric` | Y | — |

주요 제약·관계:

- 선언된 PK/UNIQUE/FK/CHECK/EXCLUDE 없음.

인덱스:

- 없음.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 0개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3_truth.program_latent

- 역할: 프로그램의 가상 잠재 속성. 행 수 **35** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:417](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: program_id.
- 사용: 가상 생성·평가 전용; 직접 웹 API 없음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `program_id` | `integer` | Y | — |
| `quality` | `numeric` | Y | — |
| `appeal` | `numeric` | Y | — |
| `story` | `character varying(200)` | N | — |

주요 제약·관계:

- `fk_p3t_program`: `FOREIGN KEY (program_id) REFERENCES pbl3.program(program_id)`; validated=True; 참조 `pbl3.program`, 자료형 일치=True.
- `program_latent_pkey`: `PRIMARY KEY (program_id)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX program_latent_pkey ON pbl3_truth.program_latent USING btree (program_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3_truth.student_latent

- 역할: 학생의 가상 잠재 속성. 행 수 **1,596** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:409](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: student_no.
- 사용: 가상 생성·평가 전용; 직접 웹 API 없음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `student_no` | `character varying(20)` | Y | — |
| `engagement` | `numeric` | Y | — |
| `is_fading` | `boolean` | Y | — |
| `fade_start` | `date` | N | — |

주요 제약·관계:

- `fk_p3t_student`: `FOREIGN KEY (student_no) REFERENCES pbl3.student(student_no)`; validated=True; 참조 `pbl3.student`, 자료형 일치=True.
- `student_latent_pkey`: `PRIMARY KEY (student_no)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX student_latent_pkey ON pbl3_truth.student_latent USING btree (student_no)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### pbl3_truth.type_grade_affinity

- 역할: 유형·학년별 가상 선호도. 행 수 **24** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [pbl3/10_pbl3_schema.sql:402](../../pbl3/10_pbl3_schema.sql). 미션3 신규; 도입 커밋·날짜는 06의 이력표 참조.
- 후보키/식별 전략: (program_type_code,grade).
- 사용: 가상 생성·평가 전용; 직접 웹 API 없음. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `program_type_code` | `character varying(20)` | Y | — |
| `grade` | `smallint` | Y | — |
| `value` | `numeric` | Y | — |

주요 제약·관계:

- `pk_p3t_affinity`: `PRIMARY KEY (program_type_code, grade)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX pk_p3t_affinity ON pbl3_truth.type_grade_affinity USING btree (program_type_code, grade)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 0개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.academic_term

- 역할: 학년도·학기·기간 기준정보. 행 수 **8** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/02_master.sql:70](../../schema/02_master.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: term_id; (term_year,term_code); start_date와 end_date도 NOT NULL·닫힌 비중첩 기간 제약에서 논리적 후보키.
- 사용: Q01·Q02, 학생정보 승인·마일리지·소속별 집계의 기준정보. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `term_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `term_year` | `smallint` | Y | — |
| `term_code` | `character varying(2)` | Y | — |
| `start_date` | `date` | Y | — |
| `end_date` | `date` | Y | — |

주요 제약·관계:

- `academic_term_pkey`: `PRIMARY KEY (term_id)`; validated=True.
- `ck_academic_term_code`: `CHECK (((term_code)::text = ANY ((ARRAY['1'::character varying, 'S'::character varying, '2'::character varying, 'W'::character varying])::text[])))`; validated=True.
- `ck_academic_term_period`: `CHECK ((end_date >= start_date))`; validated=True.
- `ex_academic_term_no_overlap`: `EXCLUDE USING gist (daterange(start_date, end_date, '[]'::text) WITH &&)`; validated=True.
- `uq_academic_term_year_code`: `UNIQUE (term_year, term_code)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX academic_term_pkey ON public.academic_term USING btree (term_id)`; valid=True, ready=True.
- `CREATE INDEX ex_academic_term_no_overlap ON public.academic_term USING gist (daterange(start_date, end_date, '[]'::text))`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_academic_term_year_code ON public.academic_term USING btree (term_year, term_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 0개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.admin

- 역할: 관리자 하위유형. 행 수 **3** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/01_common.sql:31](../../schema/01_common.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: staff_no.
- 사용: Q01 조회 조건, fn_assert_admin/permission, 승인 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `staff_no` | `character varying(20)` | Y | — |
| `user_type` | `character varying(10)` | Y | `'ADMIN'::character varying` |
| `dept_name` | `character varying(100)` | N | — |

주요 제약·관계:

- `admin_pkey`: `PRIMARY KEY (staff_no)`; validated=True.
- `ck_admin_user_type`: `CHECK (((user_type)::text = 'ADMIN'::text))`; validated=True.
- `fk_admin_app_user`: `FOREIGN KEY (staff_no, user_type) REFERENCES app_user(user_id, user_type)`; validated=True; 참조 `public.app_user`, 자료형 일치=True.

인덱스:

- `CREATE UNIQUE INDEX admin_pkey ON public.admin USING btree (staff_no)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.app_user

- 역할: 로그인 계정·사용자 슈퍼타입. 행 수 **35** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/01_common.sql:8](../../schema/01_common.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: user_id; login_id.
- 사용: Q01 조회 조건, fn_assert_admin/permission, 승인 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `user_id` | `character varying(20)` | Y | — |
| `login_id` | `character varying(50)` | Y | — |
| `password_hash` | `character varying(255)` | Y | — |
| `password_changed_at` | `timestamp with time zone` | N | — |
| `user_name` | `character varying(50)` | Y | — |
| `user_type` | `character varying(10)` | Y | — |
| `is_active` | `boolean` | Y | `true` |
| `created_at` | `timestamp with time zone` | Y | `now()` |
| `updated_at` | `timestamp with time zone` | N | — |

주요 제약·관계:

- `app_user_pkey`: `PRIMARY KEY (user_id)`; validated=True.
- `ck_app_user_user_type`: `CHECK (((user_type)::text = ANY ((ARRAY['STUDENT'::character varying, 'ADMIN'::character varying])::text[])))`; validated=True.
- `uq_app_user_id_type`: `UNIQUE (user_id, user_type)`; validated=True.
- `uq_app_user_login_id`: `UNIQUE (login_id)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX app_user_pkey ON public.app_user USING btree (user_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_app_user_id_type ON public.app_user USING btree (user_id, user_type)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_app_user_login_id ON public.app_user USING btree (login_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 26개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.attachment

- 역할: 신청 증빙파일 메타데이터. 행 수 **80** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/05_mileage.sql:173](../../schema/05_mileage.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: attachment_id.
- 사용: Q05~Q07, 마일리지 생성·승인·반려·취소·회수 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `attachment_id` | `bigint` | Y | ` IDENTITY ALWAYS` |
| `application_id` | `bigint` | Y | — |
| `file_name` | `character varying(200)` | Y | — |
| `file_path` | `character varying(500)` | Y | — |
| `uploaded_at` | `timestamp with time zone` | Y | `now()` |

주요 제약·관계:

- `fk_attachment_mileage_application`: `FOREIGN KEY (application_id) REFERENCES mileage_application(application_id)`; validated=True; 참조 `public.mileage_application`, 자료형 일치=True.
- `pk_attachment`: `PRIMARY KEY (attachment_id)`; validated=True.

인덱스:

- `CREATE INDEX ix_attachment_application_id ON public.attachment USING btree (application_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX pk_attachment ON public.attachment USING btree (attachment_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.budget_item

- 역할: 예산 항목 기준정보. 행 수 **7** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/02_master.sql:45](../../schema/02_master.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: budget_item_id; item_code.
- 사용: Q08·Q09, 지출 생성·승인·반려 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `budget_item_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `item_code` | `character varying(20)` | Y | — |
| `item_name` | `character varying(100)` | Y | — |
| `is_active` | `boolean` | Y | `true` |

주요 제약·관계:

- `budget_item_pkey`: `PRIMARY KEY (budget_item_id)`; validated=True.
- `uq_budget_item_code`: `UNIQUE (item_code)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX budget_item_pkey ON public.budget_item USING btree (budget_item_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_budget_item_code ON public.budget_item USING btree (item_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.budget_project

- 역할: 예산 사업 및 운영 기간. 행 수 **2** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/06_budget.sql:5](../../schema/06_budget.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: project_id; (project_year,project_phase).
- 사용: Q08·Q09, 지출 생성·승인·반려 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `project_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `project_year` | `smallint` | Y | — |
| `project_phase` | `smallint` | Y | — |
| `project_name` | `character varying(100)` | Y | — |
| `start_date` | `date` | Y | — |
| `end_date` | `date` | Y | — |
| `status` | `character varying(10)` | Y | `'PLANNED'::character varying` |

주요 제약·관계:

- `ck_budget_project_dates`: `CHECK ((end_date >= start_date))`; validated=True.
- `ck_budget_project_phase`: `CHECK ((project_phase > 0))`; validated=True.
- `ck_budget_project_status`: `CHECK (((status)::text = ANY ((ARRAY['PLANNED'::character varying, 'ACTIVE'::character varying, 'COMPLETED'::character varying, 'CANCELLED'::character varying])::text[])))`; validated=True.
- `ck_budget_project_year`: `CHECK (((project_year >= 2000) AND (project_year <= 2100)))`; validated=True.
- `pk_budget_project`: `PRIMARY KEY (project_id)`; validated=True.
- `uq_budget_project_year_phase`: `UNIQUE (project_year, project_phase)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX pk_budget_project ON public.budget_project USING btree (project_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_budget_project_year_phase ON public.budget_project USING btree (project_year, project_phase)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.campus

- 역할: 캠퍼스 기준정보. 행 수 **2** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/02_master.sql:15](../../schema/02_master.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: campus_code.
- 사용: Q01·Q02, 학생정보 승인·마일리지·소속별 집계의 기준정보. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `campus_code` | `character varying(10)` | Y | — |
| `campus_name` | `character varying(100)` | Y | — |
| `is_active` | `boolean` | Y | `true` |

주요 제약·관계:

- `campus_pkey`: `PRIMARY KEY (campus_code)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX campus_pkey ON public.campus USING btree (campus_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.change_log

- 역할: 업무 변경의 before/after 감사 원장. 행 수 **305** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/01_common.sql:83](../../schema/01_common.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: log_id.
- 사용: 모든 업무 함수의 변경 원장·T11 롤백 검증. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `log_id` | `bigint` | Y | ` IDENTITY ALWAYS` |
| `target_type` | `character varying(50)` | Y | — |
| `target_id` | `character varying(50)` | Y | — |
| `action_type` | `character varying(10)` | Y | — |
| `before_value` | `jsonb` | N | — |
| `after_value` | `jsonb` | N | — |
| `processed_by` | `character varying(20)` | Y | — |
| `processed_at` | `timestamp with time zone` | Y | `now()` |
| `reason` | `text` | N | — |

주요 제약·관계:

- `change_log_pkey`: `PRIMARY KEY (log_id)`; validated=True.
- `ck_change_log_action_type`: `CHECK (((action_type)::text = ANY ((ARRAY['CREATE'::character varying, 'UPDATE'::character varying, 'APPROVE'::character varying, 'REJECT'::character varying, 'CANCEL'::character varying, 'DELETE'::character varying, 'REVOKE'::character varying])::text[])))`; validated=True.
- `fk_change_log_processed_by`: `FOREIGN KEY (processed_by) REFERENCES app_user(user_id)`; validated=True; 참조 `public.app_user`, 자료형 일치=True.

인덱스:

- `CREATE UNIQUE INDEX change_log_pkey ON public.change_log USING btree (log_id)`; valid=True, ready=True.
- `CREATE INDEX ix_change_log_processed_by ON public.change_log USING btree (processed_by)`; valid=True, ready=True.
- `CREATE INDEX ix_change_log_target ON public.change_log USING btree (target_type, target_id)`; valid=True, ready=True.

트리거·관련 루틴:

- `CREATE TRIGGER trg_change_log_immutable BEFORE DELETE OR UPDATE ON public.change_log FOR EACH ROW EXECUTE FUNCTION fn_block_change_log_modify()`; enabled=O.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.college

- 역할: 단과대학 기준정보. 행 수 **2** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/02_master.sql:9](../../schema/02_master.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: college_code.
- 사용: Q01·Q02, 학생정보 승인·마일리지·소속별 집계의 기준정보. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `college_code` | `character varying(10)` | Y | — |
| `college_name` | `character varying(100)` | Y | — |
| `is_active` | `boolean` | Y | `true` |

주요 제약·관계:

- `college_pkey`: `PRIMARY KEY (college_code)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX college_pkey ON public.college USING btree (college_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.department

- 역할: 학과 기준정보. 행 수 **4** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/02_master.sql:21](../../schema/02_master.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: dept_code.
- 사용: Q01·Q02, 학생정보 승인·마일리지·소속별 집계의 기준정보. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `dept_code` | `character varying(10)` | Y | — |
| `dept_name` | `character varying(100)` | Y | — |
| `college_code` | `character varying(10)` | Y | — |
| `campus_code` | `character varying(10)` | Y | — |
| `track_type` | `character(3)` | Y | — |
| `is_active` | `boolean` | Y | `true` |

주요 제약·관계:

- `ck_department_track_type`: `CHECK ((track_type = ANY (ARRAY['ENG'::bpchar, 'DAI'::bpchar])))`; validated=True.
- `department_pkey`: `PRIMARY KEY (dept_code)`; validated=True.
- `fk_department_campus`: `FOREIGN KEY (campus_code) REFERENCES campus(campus_code)`; validated=True; 참조 `public.campus`, 자료형 일치=True.
- `fk_department_college`: `FOREIGN KEY (college_code) REFERENCES college(college_code)`; validated=True; 참조 `public.college`, 자료형 일치=True.

인덱스:

- `CREATE UNIQUE INDEX department_pkey ON public.department USING btree (dept_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 10개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.expenditure

- 역할: 지출 내역 및 비용 귀속. 행 수 **42** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/06_budget.sql:39](../../schema/06_budget.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: expenditure_id.
- 사용: Q08·Q09, 지출 생성·승인·반려 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `expenditure_id` | `bigint` | Y | ` IDENTITY ALWAYS` |
| `project_id` | `integer` | Y | — |
| `budget_item_id` | `integer` | Y | — |
| `program_id` | `integer` | N | — |
| `expenditure_date` | `date` | Y | — |
| `subject_type_code` | `character varying(20)` | Y | — |
| `professor_id` | `character varying(20)` | Y | — |
| `amount` | `bigint` | Y | — |
| `description` | `character varying(200)` | Y | — |
| `status` | `character varying(10)` | Y | `'PENDING'::character varying` |
| `created_by` | `character varying(20)` | Y | — |
| `created_at` | `timestamp with time zone` | Y | `now()` |
| `approved_by` | `character varying(20)` | N | — |
| `approved_at` | `timestamp with time zone` | N | — |
| `comment` | `character varying(200)` | N | — |

주요 제약·관계:

- `ck_expenditure_amount`: `CHECK ((amount > 0))`; validated=True.
- `ck_expenditure_description`: `CHECK ((btrim((description)::text) <> ''::text))`; validated=True.
- `ck_expenditure_processing`: `CHECK (((((status)::text = ANY ((ARRAY['PENDING'::character varying, 'CANCELLED'::character varying])::text[])) AND (approved_by IS NULL) AND (approved_at IS NULL)) OR (((status)::text = ANY ((ARRAY['APPROVED'::character varying, 'REJECTED'::character varying])::text[])) AND (approved_by IS NOT NULL) AND (approved_at IS NOT NULL))))`; validated=True.
- `ck_expenditure_status`: `CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying, 'REJECTED'::character varying, 'CANCELLED'::character varying])::text[])))`; validated=True.
- `fk_expenditure_approved_by`: `FOREIGN KEY (approved_by) REFERENCES app_user(user_id)`; validated=True; 참조 `public.app_user`, 자료형 일치=True.
- `fk_expenditure_created_by`: `FOREIGN KEY (created_by) REFERENCES app_user(user_id)`; validated=True; 참조 `public.app_user`, 자료형 일치=True.
- `fk_expenditure_initial_budget`: `FOREIGN KEY (project_id, budget_item_id) REFERENCES initial_budget(project_id, budget_item_id)`; validated=True; 참조 `public.initial_budget`, 자료형 일치=True.
- `fk_expenditure_professor`: `FOREIGN KEY (professor_id) REFERENCES professor(professor_id)`; validated=True; 참조 `public.professor`, 자료형 일치=True.
- `fk_expenditure_program`: `FOREIGN KEY (program_id) REFERENCES program(program_id)`; validated=True; 참조 `public.program`, 자료형 일치=True.
- `fk_expenditure_subject_type`: `FOREIGN KEY (subject_type_code) REFERENCES expenditure_subject_type(subject_type_code)`; validated=True; 참조 `public.expenditure_subject_type`, 자료형 일치=True.
- `pk_expenditure`: `PRIMARY KEY (expenditure_id)`; validated=True.

인덱스:

- `CREATE INDEX ix_expenditure_budget_status ON public.expenditure USING btree (project_id, budget_item_id, status)`; valid=True, ready=True.
- `CREATE INDEX ix_expenditure_date ON public.expenditure USING btree (expenditure_date)`; valid=True, ready=True.
- `CREATE INDEX ix_expenditure_professor_subject ON public.expenditure USING btree (professor_id, subject_type_code)`; valid=True, ready=True.
- `CREATE INDEX ix_expenditure_program ON public.expenditure USING btree (program_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX pk_expenditure ON public.expenditure USING btree (expenditure_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 12개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.expenditure_subject_type

- 역할: 지출 대상 유형 기준정보. 행 수 **3** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/02_master.sql:55](../../schema/02_master.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: subject_type_code.
- 사용: Q08·Q09, 지출 생성·승인·반려 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `subject_type_code` | `character varying(20)` | Y | — |
| `subject_type_name` | `character varying(50)` | Y | — |

주요 제약·관계:

- `expenditure_subject_type_pkey`: `PRIMARY KEY (subject_type_code)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX expenditure_subject_type_pkey ON public.expenditure_subject_type USING btree (subject_type_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.initial_budget

- 역할: 사업·항목별 최초 예산과 집행 한도. 행 수 **14** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/06_budget.sql:21](../../schema/06_budget.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: (project_id,budget_item_id).
- 사용: Q08·Q09, 지출 생성·승인·반려 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `project_id` | `integer` | Y | — |
| `budget_item_id` | `integer` | Y | — |
| `initial_amount` | `bigint` | Y | — |
| `expenditure_limit` | `bigint` | Y | — |
| `status` | `character varying(15)` | Y | `'UNCONFIRMED'::character varying` |
| `created_by` | `character varying(20)` | Y | — |
| `created_at` | `timestamp with time zone` | Y | `now()` |

주요 제약·관계:

- `ck_initial_budget_expenditure_limit`: `CHECK ((expenditure_limit >= 0))`; validated=True.
- `ck_initial_budget_initial_amount`: `CHECK ((initial_amount >= 0))`; validated=True.
- `ck_initial_budget_limit`: `CHECK ((expenditure_limit <= initial_amount))`; validated=True.
- `ck_initial_budget_status`: `CHECK (((status)::text = ANY ((ARRAY['UNCONFIRMED'::character varying, 'CONFIRMED'::character varying])::text[])))`; validated=True.
- `fk_initial_budget_budget_item`: `FOREIGN KEY (budget_item_id) REFERENCES budget_item(budget_item_id)`; validated=True; 참조 `public.budget_item`, 자료형 일치=True.
- `fk_initial_budget_created_by`: `FOREIGN KEY (created_by) REFERENCES app_user(user_id)`; validated=True; 참조 `public.app_user`, 자료형 일치=True.
- `fk_initial_budget_project`: `FOREIGN KEY (project_id) REFERENCES budget_project(project_id)`; validated=True; 참조 `public.budget_project`, 자료형 일치=True.
- `pk_initial_budget`: `PRIMARY KEY (project_id, budget_item_id)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX pk_initial_budget ON public.initial_budget USING btree (project_id, budget_item_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 8개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.mileage_application

- 역할: 신청 금액 스냅샷·승인·회수 원장. 행 수 **84** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/05_mileage.sql:69](../../schema/05_mileage.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: application_id; 활성 부분집합에만 (student_no,program_id) / topcit_score_id.
- 사용: Q05~Q07, 마일리지 생성·승인·반려·취소·회수 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `application_id` | `bigint` | Y | ` IDENTITY ALWAYS` |
| `student_no` | `character varying(20)` | Y | — |
| `source_type` | `character varying(10)` | Y | — |
| `program_id` | `integer` | N | — |
| `topcit_score_id` | `bigint` | N | — |
| `registration_path` | `character varying(20)` | Y | — |
| `registered_by` | `character varying(20)` | Y | — |
| `participation_type` | `character varying(15)` | N | — |
| `requested_mileage` | `integer` | Y | — |
| `applied_at` | `timestamp with time zone` | Y | `now()` |
| `status` | `character varying(10)` | Y | `'PENDING'::character varying` |
| `memo` | `character varying(200)` | N | — |
| `approved_by` | `character varying(20)` | N | — |
| `approved_at` | `timestamp with time zone` | N | — |
| `comment` | `character varying(200)` | N | — |

주요 제약·관계:

- `ck_mileage_application_participation_type`: `CHECK (((participation_type IS NULL) OR ((participation_type)::text = ANY ((ARRAY['PARTICIPATION'::character varying, 'AWARD'::character varying])::text[]))))`; validated=True.
- `ck_mileage_application_processing`: `CHECK (((((status)::text = ANY ((ARRAY['PENDING'::character varying, 'CANCELLED'::character varying])::text[])) AND (approved_by IS NULL) AND (approved_at IS NULL)) OR (((status)::text = ANY ((ARRAY['APPROVED'::character varying, 'REJECTED'::character varying, 'REVOKED'::character varying])::text[])) AND (approved_by IS NOT NULL) AND (approved_at IS NOT NULL))))`; validated=True.
- `ck_mileage_application_registration_path`: `CHECK (((registration_path)::text = ANY ((ARRAY['STUDENT_REQUEST'::character varying, 'ADMIN_DIRECT'::character varying])::text[])))`; validated=True.
- `ck_mileage_application_requested_mileage`: `CHECK ((requested_mileage > 0))`; validated=True.
- `ck_mileage_application_source_reference`: `CHECK (((((source_type)::text = 'PROGRAM'::text) AND (program_id IS NOT NULL) AND (topcit_score_id IS NULL) AND (participation_type IS NOT NULL)) OR (((source_type)::text = 'TOPCIT'::text) AND (program_id IS NULL) AND (topcit_score_id IS NOT NULL) AND (participation_type IS NULL))))`; validated=True.
- `ck_mileage_application_source_type`: `CHECK (((source_type)::text = ANY ((ARRAY['PROGRAM'::character varying, 'TOPCIT'::character varying])::text[])))`; validated=True.
- `ck_mileage_application_status`: `CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying, 'REJECTED'::character varying, 'CANCELLED'::character varying, 'REVOKED'::character varying])::text[])))`; validated=True.
- `ck_mileage_application_student_registration`: `CHECK ((((registration_path)::text <> 'STUDENT_REQUEST'::text) OR ((registered_by)::text = (student_no)::text)))`; validated=True.
- `fk_mileage_application_approved_by_app_user`: `FOREIGN KEY (approved_by) REFERENCES app_user(user_id)`; validated=True; 참조 `public.app_user`, 자료형 일치=True.
- `fk_mileage_application_program`: `FOREIGN KEY (program_id) REFERENCES program(program_id)`; validated=True; 참조 `public.program`, 자료형 일치=True.
- `fk_mileage_application_registered_by_app_user`: `FOREIGN KEY (registered_by) REFERENCES app_user(user_id)`; validated=True; 참조 `public.app_user`, 자료형 일치=True.
- `fk_mileage_application_student`: `FOREIGN KEY (student_no) REFERENCES student(student_no)`; validated=True; 참조 `public.student`, 자료형 일치=True.
- `fk_mileage_application_topcit_score`: `FOREIGN KEY (topcit_score_id) REFERENCES topcit_score(score_id)`; validated=True; 참조 `public.topcit_score`, 자료형 일치=True.
- `pk_mileage_application`: `PRIMARY KEY (application_id)`; validated=True.

인덱스:

- `CREATE INDEX ix_mileage_application_pendig ON public.mileage_application USING btree (applied_at) WHERE ((status)::text = 'PENDING'::text)`; valid=True, ready=True.
- `CREATE INDEX ix_mileage_application_program_id ON public.mileage_application USING btree (program_id)`; valid=True, ready=True.
- `CREATE INDEX ix_mileage_application_student_no ON public.mileage_application USING btree (student_no)`; valid=True, ready=True.
- `CREATE INDEX ix_mileage_application_topcit_score_id ON public.mileage_application USING btree (topcit_score_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX pk_mileage_application ON public.mileage_application USING btree (application_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_mileage_application_active_program ON public.mileage_application USING btree (student_no, program_id) WHERE (((source_type)::text = 'PROGRAM'::text) AND ((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying])::text[])))`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_mileage_application_active_topcit ON public.mileage_application USING btree (topcit_score_id) WHERE (((source_type)::text = 'TOPCIT'::text) AND ((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying])::text[])))`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 12개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.mileage_criteria

- 역할: 프로그램별 참여·수상 마일리지 기준. 행 수 **10** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/05_mileage.sql:44](../../schema/05_mileage.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: program_id.
- 사용: Q05~Q07, 마일리지 생성·승인·반려·취소·회수 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `program_id` | `integer` | Y | — |
| `participation_mileage` | `integer` | N | — |
| `award_mileage` | `integer` | N | — |

주요 제약·관계:

- `ck_mileage_criteria_award_mileage`: `CHECK (((award_mileage IS NULL) OR (award_mileage >= 0)))`; validated=True.
- `ck_mileage_criteria_participation_mileage`: `CHECK (((participation_mileage IS NULL) OR (participation_mileage >= 0)))`; validated=True.
- `ck_mileage_criteria_value_required`: `CHECK (((participation_mileage IS NOT NULL) OR (award_mileage IS NOT NULL)))`; validated=True.
- `fk_mileage_criteria_program`: `FOREIGN KEY (program_id) REFERENCES program(program_id)`; validated=True; 참조 `public.program`, 자료형 일치=True.
- `pk_mileage_criteria`: `PRIMARY KEY (program_id)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX pk_mileage_criteria ON public.mileage_criteria USING btree (program_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.permission

- 역할: 업무 권한 기준정보. 행 수 **20** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/01_common.sql:50](../../schema/01_common.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: permission_id; permission_code.
- 사용: Q01 조회 조건, fn_assert_admin/permission, 승인 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `permission_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `permission_code` | `character varying(50)` | Y | — |
| `permission_name` | `character varying(100)` | Y | — |

주요 제약·관계:

- `permission_pkey`: `PRIMARY KEY (permission_id)`; validated=True.
- `uq_permission_code`: `UNIQUE (permission_code)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX permission_pkey ON public.permission USING btree (permission_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_permission_code ON public.permission USING btree (permission_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.professor

- 역할: 지출 관련 교수 기준정보. 행 수 **4** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/02_master.sql:37](../../schema/02_master.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: professor_id.
- 사용: Q08·Q09, 지출 생성·승인·반려 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `professor_id` | `character varying(20)` | Y | — |
| `professor_name` | `character varying(50)` | Y | — |
| `affiliation` | `character varying(100)` | N | — |
| `is_active` | `boolean` | Y | `true` |

주요 제약·관계:

- `professor_pkey`: `PRIMARY KEY (professor_id)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX professor_pkey ON public.professor USING btree (professor_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.program

- 역할: 프로그램·행사 기준정보. 행 수 **10** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/05_mileage.sql:16](../../schema/05_mileage.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: program_id.
- 사용: Q05~Q07, 마일리지 생성·승인·반려·취소·회수 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `program_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `program_type_code` | `character varying(20)` | Y | — |
| `program_name` | `character varying(100)` | Y | — |
| `program_date` | `date` | Y | — |
| `organizer` | `character varying(50)` | N | — |
| `capacity` | `integer` | N | — |

주요 제약·관계:

- `ck_program_capacity`: `CHECK (((capacity IS NULL) OR (capacity > 0)))`; validated=True.
- `fk_program_program_type`: `FOREIGN KEY (program_type_code) REFERENCES program_type(program_type_code)`; validated=True; 참조 `public.program_type`, 자료형 일치=True.
- `pk_program`: `PRIMARY KEY (program_id)`; validated=True.

인덱스:

- `CREATE INDEX ix_program_program_date ON public.program USING btree (program_date)`; valid=True, ready=True.
- `CREATE INDEX ix_program_program_type_code ON public.program USING btree (program_type_code)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX pk_program ON public.program USING btree (program_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 10개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.program_type

- 역할: 프로그램 유형 기준정보. 행 수 **4** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/02_master.sql:87](../../schema/02_master.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: program_type_code.
- 사용: Q05~Q07, 마일리지 생성·승인·반려·취소·회수 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `program_type_code` | `character varying(20)` | Y | — |
| `program_type_name` | `character varying(50)` | Y | — |
| `is_active` | `boolean` | Y | `true` |

주요 제약·관계:

- `program_type_pkey`: `PRIMARY KEY (program_type_code)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX program_type_pkey ON public.program_type USING btree (program_type_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.role

- 역할: 역할 기준정보. 행 수 **3** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/01_common.sql:42](../../schema/01_common.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: role_id; role_name.
- 사용: Q01 조회 조건, fn_assert_admin/permission, 승인 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `role_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `role_name` | `character varying(50)` | Y | — |
| `description` | `character varying(200)` | N | — |

주요 제약·관계:

- `role_pkey`: `PRIMARY KEY (role_id)`; validated=True.
- `uq_role_role_name`: `UNIQUE (role_name)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX role_pkey ON public.role USING btree (role_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_role_role_name ON public.role USING btree (role_name)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 4개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.role_permission

- 역할: 역할별 권한 연결. 행 수 **33** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/01_common.sql:58](../../schema/01_common.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: (role_id,permission_id).
- 사용: Q01 조회 조건, fn_assert_admin/permission, 승인 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `role_id` | `integer` | Y | — |
| `permission_id` | `integer` | Y | — |

주요 제약·관계:

- `fk_role_permission_permission`: `FOREIGN KEY (permission_id) REFERENCES permission(permission_id)`; validated=True; 참조 `public.permission`, 자료형 일치=True.
- `fk_role_permission_role`: `FOREIGN KEY (role_id) REFERENCES role(role_id)`; validated=True; 참조 `public.role`, 자료형 일치=True.
- `pk_role_permission`: `PRIMARY KEY (role_id, permission_id)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX pk_role_permission ON public.role_permission USING btree (role_id, permission_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 4개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.student

- 역할: 학생 소속·연락·동의 및 학적 정보. 행 수 **32** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/03_student.sql:12](../../schema/03_student.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: student_no.
- 사용: Q01·Q02, 학생정보 승인·마일리지·소속별 집계의 기준정보. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `student_no` | `character varying(20)` | Y | — |
| `user_type` | `character varying(10)` | Y | `'STUDENT'::character varying` |
| `dept_code` | `character varying(10)` | Y | — |
| `grade` | `smallint` | Y | — |
| `enrollment_status` | `character varying(10)` | Y | — |
| `status_change_type` | `character varying(20)` | N | — |
| `status_change_date` | `date` | N | — |
| `admission_type` | `character varying(10)` | Y | — |
| `admission_date` | `date` | Y | — |
| `phone_number` | `character varying(20)` | N | — |
| `sms_opt_in` | `boolean` | Y | `true` |
| `email` | `character varying(100)` | N | — |
| `cumulative_mileage` | `integer` | Y | `0` |

주요 제약·관계:

- `ck_student_admission_type`: `CHECK (((admission_type)::text = ANY ((ARRAY['NEW'::character varying, 'TRANSFER'::character varying])::text[])))`; validated=True.
- `ck_student_cumulative_mileage`: `CHECK ((cumulative_mileage >= 0))`; validated=True.
- `ck_student_email`: `CHECK (((email IS NULL) OR ((email)::text ~~ '%_@_%'::text)))`; validated=True.
- `ck_student_enrollment_status`: `CHECK (((enrollment_status)::text = ANY ((ARRAY['ENROLLED'::character varying, 'ON_LEAVE'::character varying, 'GRADUATED'::character varying, 'WITHDRAWN'::character varying])::text[])))`; validated=True.
- `ck_student_grade`: `CHECK (((grade >= 1) AND (grade <= 4)))`; validated=True.
- `ck_student_status_change_pair`: `CHECK (((status_change_type IS NULL) = (status_change_date IS NULL)))`; validated=True.
- `ck_student_user_type`: `CHECK (((user_type)::text = 'STUDENT'::text))`; validated=True.
- `fk_student_app_user`: `FOREIGN KEY (student_no, user_type) REFERENCES app_user(user_id, user_type)`; validated=True; 참조 `public.app_user`, 자료형 일치=True.
- `fk_student_department`: `FOREIGN KEY (dept_code) REFERENCES department(dept_code)`; validated=True; 참조 `public.department`, 자료형 일치=True.
- `student_pkey`: `PRIMARY KEY (student_no)`; validated=True.

인덱스:

- `CREATE INDEX ix_student_dept_code ON public.student USING btree (dept_code)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX student_pkey ON public.student USING btree (student_no)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 12개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.student_info_change_request

- 역할: 학생 정보 변경 요청과 처리 이력. 행 수 **10** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/03_student.sql:52](../../schema/03_student.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: request_id; (student_no,field_name)는 PENDING 부분집합에서만 유일.
- 사용: Q01·Q02, 학생정보 승인·마일리지·소속별 집계의 기준정보. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `request_id` | `bigint` | Y | ` IDENTITY ALWAYS` |
| `student_no` | `character varying(20)` | Y | — |
| `field_name` | `character varying(30)` | Y | — |
| `old_value` | `character varying(200)` | N | — |
| `new_value` | `character varying(200)` | Y | — |
| `requested_at` | `timestamp with time zone` | Y | `now()` |
| `status` | `character varying(10)` | Y | `'PENDING'::character varying` |
| `processed_by` | `character varying(20)` | N | — |
| `processed_at` | `timestamp with time zone` | N | — |
| `comment` | `character varying(200)` | N | — |

주요 제약·관계:

- `ck_sicr_field_name`: `CHECK (((field_name)::text = ANY ((ARRAY['phone_number'::character varying, 'email'::character varying, 'sms_opt_in'::character varying])::text[])))`; validated=True.
- `ck_sicr_processed`: `CHECK (((((status)::text = 'PENDING'::text) AND (processed_by IS NULL) AND (processed_at IS NULL)) OR (((status)::text <> 'PENDING'::text) AND (processed_by IS NOT NULL) AND (processed_at IS NOT NULL))))`; validated=True.
- `ck_sicr_status`: `CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'APPROVED'::character varying, 'REJECTED'::character varying])::text[])))`; validated=True.
- `fk_sicr_processed_by`: `FOREIGN KEY (processed_by) REFERENCES app_user(user_id)`; validated=True; 참조 `public.app_user`, 자료형 일치=True.
- `fk_sicr_student`: `FOREIGN KEY (student_no) REFERENCES student(student_no)`; validated=True; 참조 `public.student`, 자료형 일치=True.
- `student_info_change_request_pkey`: `PRIMARY KEY (request_id)`; validated=True.

인덱스:

- `CREATE INDEX ix_sicr_student_no ON public.student_info_change_request USING btree (student_no)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX student_info_change_request_pkey ON public.student_info_change_request USING btree (request_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_sicr_one_pending ON public.student_info_change_request USING btree (student_no, field_name) WHERE ((status)::text = 'PENDING'::text)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 4개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.survey

- 역할: 설문 조사 헤더. 행 수 **6** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/07_survey.sql:6](../../schema/07_survey.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: survey_id; (program_id,survey_name).
- 사용: Q10·Q11, analytics 만족도 뷰, 설문 검증 트리거. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `survey_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `program_id` | `integer` | Y | — |
| `survey_name` | `character varying(100)` | Y | — |
| `start_date` | `date` | Y | — |
| `end_date` | `date` | Y | — |
| `status` | `character varying(10)` | Y | `'DRAFT'::character varying` |

주요 제약·관계:

- `ck_survey_period`: `CHECK ((end_date >= start_date))`; validated=True.
- `ck_survey_status`: `CHECK (((status)::text = ANY ((ARRAY['DRAFT'::character varying, 'OPEN'::character varying, 'CLOSED'::character varying])::text[])))`; validated=True.
- `fk_survey_program`: `FOREIGN KEY (program_id) REFERENCES program(program_id)`; validated=True; 참조 `public.program`, 자료형 일치=True.
- `pk_survey`: `PRIMARY KEY (survey_id)`; validated=True.
- `uq_survey_program_name`: `UNIQUE (program_id, survey_name)`; validated=True.

인덱스:

- `CREATE INDEX ix_survey_program ON public.survey USING btree (program_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX pk_survey ON public.survey USING btree (survey_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_survey_program_name ON public.survey USING btree (program_id, survey_name)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 6개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.survey_question

- 역할: 조사별 문항·유형·척도. 행 수 **24** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/07_survey.sql:20](../../schema/07_survey.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: question_id; (survey_id,display_order).
- 사용: Q10·Q11, analytics 만족도 뷰, 설문 검증 트리거. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `question_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `survey_id` | `integer` | Y | — |
| `category_code` | `character varying(20)` | Y | — |
| `display_order` | `smallint` | Y | — |
| `question_text` | `character varying(200)` | Y | — |
| `question_type` | `character varying(15)` | Y | — |
| `scale_max` | `smallint` | N | — |

주요 제약·관계:

- `ck_survey_question_display_order`: `CHECK ((display_order > 0))`; validated=True.
- `ck_survey_question_scale`: `CHECK (((((question_type)::text = 'SCALE'::text) AND (scale_max IS NOT NULL) AND (scale_max = 5)) OR (((question_type)::text = 'TEXT'::text) AND (scale_max IS NULL))))`; validated=True.
- `ck_survey_question_text`: `CHECK ((btrim((question_text)::text) <> ''::text))`; validated=True.
- `ck_survey_question_type`: `CHECK (((question_type)::text = ANY ((ARRAY['SCALE'::character varying, 'TEXT'::character varying])::text[])))`; validated=True.
- `fk_survey_question_category`: `FOREIGN KEY (category_code) REFERENCES survey_question_category(category_code)`; validated=True; 참조 `public.survey_question_category`, 자료형 일치=True.
- `fk_survey_question_survey`: `FOREIGN KEY (survey_id) REFERENCES survey(survey_id)`; validated=True; 참조 `public.survey`, 자료형 일치=True.
- `pk_survey_question`: `PRIMARY KEY (question_id)`; validated=True.
- `uq_survey_question_order`: `UNIQUE (survey_id, display_order)`; validated=True.

인덱스:

- `CREATE INDEX ix_survey_question_category ON public.survey_question USING btree (category_code)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX pk_survey_question ON public.survey_question USING btree (question_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_survey_question_order ON public.survey_question USING btree (survey_id, display_order)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 6개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.survey_question_category

- 역할: 문항 분류 기준정보. 행 수 **4** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/02_master.sql:94](../../schema/02_master.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: category_code.
- 사용: Q10·Q11, analytics 만족도 뷰, 설문 검증 트리거. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `category_code` | `character varying(20)` | Y | — |
| `category_name` | `character varying(50)` | Y | — |
| `description` | `character varying(200)` | N | — |
| `is_active` | `boolean` | Y | `true` |

주요 제약·관계:

- `survey_question_category_pkey`: `PRIMARY KEY (category_code)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX survey_question_category_pkey ON public.survey_question_category USING btree (category_code)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.survey_response

- 역할: 학생 응답 헤더·완료 상태. 행 수 **132** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/07_survey.sql:42](../../schema/07_survey.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: response_id.
- 사용: Q10·Q11, analytics 만족도 뷰, 설문 검증 트리거. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `response_id` | `bigint` | Y | ` IDENTITY ALWAYS` |
| `survey_id` | `integer` | Y | — |
| `student_no` | `character varying(20)` | Y | — |
| `grade_at_response` | `smallint` | Y | — |
| `dept_code_at_response` | `character varying(10)` | Y | — |
| `responded_at` | `timestamp with time zone` | Y | `now()` |
| `is_completed` | `boolean` | Y | `false` |

주요 제약·관계:

- `ck_survey_response_grade`: `CHECK (((grade_at_response >= 1) AND (grade_at_response <= 4)))`; validated=True.
- `fk_survey_response_department`: `FOREIGN KEY (dept_code_at_response) REFERENCES department(dept_code)`; validated=True; 참조 `public.department`, 자료형 일치=True.
- `fk_survey_response_student`: `FOREIGN KEY (student_no) REFERENCES student(student_no)`; validated=True; 참조 `public.student`, 자료형 일치=True.
- `fk_survey_response_survey`: `FOREIGN KEY (survey_id) REFERENCES survey(survey_id)`; validated=True; 참조 `public.survey`, 자료형 일치=True.
- `pk_survey_response`: `PRIMARY KEY (response_id)`; validated=True.

인덱스:

- `CREATE INDEX ix_survey_response_dept_grade ON public.survey_response USING btree (dept_code_at_response, grade_at_response)`; valid=True, ready=True.
- `CREATE INDEX ix_survey_response_latest ON public.survey_response USING btree (survey_id, student_no, responded_at DESC, response_id DESC) WHERE (is_completed = true)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX pk_survey_response ON public.survey_response USING btree (response_id)`; valid=True, ready=True.

트리거·관련 루틴:

- `CREATE TRIGGER trg_survey_response_check_complete BEFORE INSERT OR UPDATE ON public.survey_response FOR EACH ROW EXECUTE FUNCTION fn_survey_response_check_complete()`; enabled=O.
- `CREATE TRIGGER trg_survey_response_fill_snapshot BEFORE INSERT ON public.survey_response FOR EACH ROW EXECUTE FUNCTION fn_survey_response_fill_snapshot()`; enabled=O.
- 내부 FK 트리거 8개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.survey_response_detail

- 역할: 응답별 문항의 점수 또는 서술. 행 수 **522** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/07_survey.sql:58](../../schema/07_survey.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: (response_id,question_id).
- 사용: Q10·Q11, analytics 만족도 뷰, 설문 검증 트리거. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `response_id` | `bigint` | Y | — |
| `question_id` | `integer` | Y | — |
| `score` | `smallint` | N | — |
| `text_answer` | `character varying(500)` | N | — |

주요 제약·관계:

- `ck_survey_detail_answer`: `CHECK ((((score IS NOT NULL) AND (text_answer IS NULL)) OR ((score IS NULL) AND (text_answer IS NOT NULL) AND (btrim((text_answer)::text) <> ''::text))))`; validated=True.
- `ck_survey_detail_score`: `CHECK (((score IS NULL) OR ((score >= 1) AND (score <= 5))))`; validated=True.
- `fk_survey_detail_question`: `FOREIGN KEY (question_id) REFERENCES survey_question(question_id)`; validated=True; 참조 `public.survey_question`, 자료형 일치=True.
- `fk_survey_detail_response`: `FOREIGN KEY (response_id) REFERENCES survey_response(response_id)`; validated=True; 참조 `public.survey_response`, 자료형 일치=True.
- `pk_survey_response_detail`: `PRIMARY KEY (response_id, question_id)`; validated=True.

인덱스:

- `CREATE INDEX ix_survey_detail_question ON public.survey_response_detail USING btree (question_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX pk_survey_response_detail ON public.survey_response_detail USING btree (response_id, question_id)`; valid=True, ready=True.

트리거·관련 루틴:

- `CREATE TRIGGER trg_survey_detail_validate BEFORE INSERT OR DELETE OR UPDATE ON public.survey_response_detail FOR EACH ROW EXECUTE FUNCTION fn_survey_detail_validate()`; enabled=O.
- 내부 FK 트리거 4개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.topcit_exam_round

- 역할: TOPCIT 시험 회차. 행 수 **4** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/04_topcit.sql:15](../../schema/04_topcit.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: round_id; round_name.
- 사용: Q03·Q04·Q12, TOPCIT 기반 마일리지 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `round_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `round_name` | `character varying(30)` | Y | — |
| `exam_date` | `date` | Y | — |

주요 제약·관계:

- `pk_topcit_exam_round`: `PRIMARY KEY (round_id)`; validated=True.
- `uq_topcit_exam_round_name`: `UNIQUE (round_name)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX pk_topcit_exam_round ON public.topcit_exam_round USING btree (round_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_topcit_exam_round_name ON public.topcit_exam_round USING btree (round_name)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 2개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.topcit_mileage_criteria

- 역할: TOPCIT 점수 구간별 지급 기준. 행 수 **6** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/04_topcit.sql:106](../../schema/04_topcit.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: criteria_id; min_score (비어 있지 않은 구간+비중첩 EXCLUDE에 의해 같은 시작 경계의 두 행이 불가능).
- 사용: Q03·Q04·Q12, TOPCIT 기반 마일리지 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `criteria_id` | `integer` | Y | ` IDENTITY ALWAYS` |
| `min_score` | `integer` | Y | — |
| `max_score` | `integer` | N | — |
| `mileage_awarded` | `integer` | Y | — |

주요 제약·관계:

- `ck_topcit_mileage_criteria_mileage_awarded`: `CHECK ((mileage_awarded >= 0))`; validated=True.
- `ck_topcit_mileage_criteria_score_range`: `CHECK ((((min_score >= 0) AND (min_score <= 1000)) AND ((max_score IS NULL) OR ((max_score <= 1000) AND (min_score < max_score)))))`; validated=True.
- `ex_topcit_mileage_criteria_score_overlap`: `EXCLUDE USING gist (int4range(min_score, max_score, '[)'::text) WITH &&)`; validated=True.
- `pk_topcit_mileage_criteria`: `PRIMARY KEY (criteria_id)`; validated=True.

인덱스:

- `CREATE INDEX ex_topcit_mileage_criteria_score_overlap ON public.topcit_mileage_criteria USING gist (int4range(min_score, max_score, '[)'::text))`; valid=True, ready=True.
- `CREATE UNIQUE INDEX pk_topcit_mileage_criteria ON public.topcit_mileage_criteria USING btree (criteria_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 0개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.topcit_score

- 역할: 학생별 회차 성적 및 응시 당시 소속 스냅샷. 행 수 **110** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/04_topcit.sql:33](../../schema/04_topcit.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: score_id; (student_no,round_id).
- 사용: Q03·Q04·Q12, TOPCIT 기반 마일리지 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `score_id` | `bigint` | Y | ` IDENTITY ALWAYS` |
| `student_no` | `character varying(20)` | Y | — |
| `round_id` | `integer` | Y | — |
| `total_score` | `integer` | Y | — |
| `grade_at_exam` | `smallint` | Y | — |
| `dept_code_at_exam` | `character varying(10)` | Y | — |
| `created_by` | `character varying(20)` | Y | — |
| `created_at` | `timestamp with time zone` | Y | `now()` |
| `updated_by` | `character varying(20)` | N | — |
| `updated_at` | `timestamp with time zone` | N | — |
| `note` | `character varying(200)` | N | — |

주요 제약·관계:

- `ck_topcit_score_grade_at_exam`: `CHECK (((grade_at_exam >= 1) AND (grade_at_exam <= 4)))`; validated=True.
- `ck_topcit_score_total_score`: `CHECK (((total_score >= 0) AND (total_score <= 1000)))`; validated=True.
- `ck_topcit_score_updated_pair`: `CHECK (((updated_by IS NULL) = (updated_at IS NULL)))`; validated=True.
- `fk_topcit_score_created_by_app_user`: `FOREIGN KEY (created_by) REFERENCES app_user(user_id)`; validated=True; 참조 `public.app_user`, 자료형 일치=True.
- `fk_topcit_score_department`: `FOREIGN KEY (dept_code_at_exam) REFERENCES department(dept_code)`; validated=True; 참조 `public.department`, 자료형 일치=True.
- `fk_topcit_score_student`: `FOREIGN KEY (student_no) REFERENCES student(student_no)`; validated=True; 참조 `public.student`, 자료형 일치=True.
- `fk_topcit_score_topcit_exam_round`: `FOREIGN KEY (round_id) REFERENCES topcit_exam_round(round_id)`; validated=True; 참조 `public.topcit_exam_round`, 자료형 일치=True.
- `fk_topcit_score_updated_by_app_user`: `FOREIGN KEY (updated_by) REFERENCES app_user(user_id)`; validated=True; 참조 `public.app_user`, 자료형 일치=True.
- `pk_topcit_score`: `PRIMARY KEY (score_id)`; validated=True.
- `uq_topcit_score_student_round`: `UNIQUE (student_no, round_id)`; validated=True.

인덱스:

- `CREATE INDEX ix_topcit_score_dept_code_at_exam_grade_at_exam ON public.topcit_score USING btree (dept_code_at_exam, grade_at_exam)`; valid=True, ready=True.
- `CREATE INDEX ix_topcit_score_round_id ON public.topcit_score USING btree (round_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX pk_topcit_score ON public.topcit_score USING btree (score_id)`; valid=True, ready=True.
- `CREATE UNIQUE INDEX uq_topcit_score_student_round ON public.topcit_score USING btree (student_no, round_id)`; valid=True, ready=True.

트리거·관련 루틴:

- `CREATE TRIGGER trg_topcit_score_fill_snapshot BEFORE INSERT ON public.topcit_score FOR EACH ROW EXECUTE FUNCTION fn_topcit_score_fill_snapshot()`; enabled=O.
- 내부 FK 트리거 12개. 전체 정의는 `evidence/catalog.json`에 수록.

### public.user_role

- 역할: 사용자별 역할 연결. 행 수 **35** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.
- DDL 근거: [schema/01_common.sql:67](../../schema/01_common.sql). 미션2부터 유지; 해당 DDL diff 없음.
- 후보키/식별 전략: (user_id,role_id).
- 사용: Q01 조회 조건, fn_assert_admin/permission, 승인 함수. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.

| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |
|---|---|:---:|---|
| `user_id` | `character varying(20)` | Y | — |
| `role_id` | `integer` | Y | — |
| `granted_by` | `character varying(20)` | N | — |
| `granted_at` | `timestamp with time zone` | Y | `now()` |

주요 제약·관계:

- `fk_user_role_granted_by`: `FOREIGN KEY (granted_by) REFERENCES app_user(user_id)`; validated=True; 참조 `public.app_user`, 자료형 일치=True.
- `fk_user_role_role`: `FOREIGN KEY (role_id) REFERENCES role(role_id)`; validated=True; 참조 `public.role`, 자료형 일치=True.
- `fk_user_role_user`: `FOREIGN KEY (user_id) REFERENCES app_user(user_id)`; validated=True; 참조 `public.app_user`, 자료형 일치=True.
- `pk_user_role`: `PRIMARY KEY (user_id, role_id)`; validated=True.

인덱스:

- `CREATE UNIQUE INDEX pk_user_role ON public.user_role USING btree (user_id, role_id)`; valid=True, ready=True.

트리거·관련 루틴:

- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.
- 내부 FK 트리거 6개. 전체 정의는 `evidence/catalog.json`에 수록.

## 4. 일반 뷰·물리화 뷰·함수·역할

| 일반 뷰 |
|---|
| `analytics.v_satisfaction_summary` |
| `analytics.v_student_features` |
| `analytics.v_survey_response_final` |
| `pbl3.v_p2_recommendation` |
| `pbl3.v_program_attendance_count` |
| `pbl3.v_program_cost` |
| `pbl3.v_response_scored` |
| `pbl3.v_session_overview` |
| `pbl3.v_student_activity` |
| `pbl3.v_student_term_activity` |
| `pbl3.v_survey_insight_base` |
| `pbl3.v_survey_insight_category` |
| `pbl3.v_survey_insight_program` |
| `pbl3_truth.v_p2_recovery` |

| 물리화 뷰 | 행 수 | 용도 |
|---|---:|---|
| `pbl3.mv_candidate` | 223,257 | 후보 학생 특징 / 시간대 비교 후보의 저장 스냅샷 |
| `pbl3.mv_p2_whatif` | 297,125 | 후보 학생 특징 / 시간대 비교 후보의 저장 스냅샷 |

| 함수 시그니처 | SECURITY DEFINER | 고정 설정 |
|---|:---:|---|
| `pbl3.fn_academic_year(p_date date)` | False | — |
| `pbl3.fn_class_conflict(p_dept text, p_grade integer, p_date date, p_start time without time zone, p_end time without time zone)` | False | — |
| `pbl3.fn_grade_at(p_admission_date date, p_admission_type text, p_date date)` | False | — |
| `pbl3.fn_in_semester(p_date date)` | False | — |
| `pbl3.fn_near_exam(p_date date)` | False | — |
| `pbl3.fn_survey_followup(p_asof timestamp with time zone, p_source text, p_include_same_program boolean)` | False | ['search_path=pg_catalog, pbl3'] |
| `pbl3.fn_survey_quality(p_config jsonb, p_source text)` | False | ['search_path=pg_catalog, pbl3'] |
| `pbl3.fn_survey_summary(p_config jsonb, p_source text)` | False | ['search_path=pg_catalog, pbl3'] |
| `pbl3_truth.fn_n(p_key text)` | False | — |
| `pbl3_truth.fn_sigmoid(x double precision)` | False | — |
| `pbl3_truth.fn_u(p_key text)` | False | — |
| `public.fn_approve_expenditure(p_expenditure_id bigint, p_admin text, p_comment text, p_processed_at timestamp with time zone)` | False | — |
| `public.fn_approve_mileage_application(p_application_id bigint, p_admin text, p_comment text, p_processed_at timestamp with time zone)` | False | — |
| `public.fn_approve_student_info_change(p_request_id bigint, p_admin text, p_comment text, p_processed_at timestamp with time zone)` | False | — |
| `public.fn_assert_admin(p_user_id text)` | False | — |
| `public.fn_assert_permission(p_user_id text, p_permission_code text)` | False | — |
| `public.fn_block_change_log_modify()` | False | — |
| `public.fn_cancel_mileage_application(p_application_id bigint, p_processed_by text, p_comment text, p_processed_at timestamp with time zone)` | False | — |
| `public.fn_confirm_initial_budget(p_project_id integer, p_budget_item_id integer, p_admin text, p_comment text, p_processed_at timestamp with time zone)` | False | — |
| `public.fn_create_expenditure(p_project_id integer, p_budget_item_id integer, p_expenditure_date date, p_subject_type_code text, p_professor_id text, p_amount bigint, p_description text, p_admin text, p_program_id integer, p_created_at timestamp with time zone)` | False | — |
| `public.fn_create_mileage_application(p_student_no text, p_source_type text, p_registered_by text, p_registration_path text, p_program_id integer, p_topcit_score_id bigint, p_participation_type text, p_memo text, p_applied_at timestamp with time zone)` | False | — |
| `public.fn_create_student_info_change_request(p_student_no text, p_field_name text, p_new_value text, p_requested_at timestamp with time zone)` | False | — |
| `public.fn_reject_expenditure(p_expenditure_id bigint, p_admin text, p_comment text, p_processed_at timestamp with time zone)` | False | — |
| `public.fn_reject_mileage_application(p_application_id bigint, p_admin text, p_comment text, p_processed_at timestamp with time zone)` | False | — |
| `public.fn_reject_student_info_change(p_request_id bigint, p_admin text, p_comment text, p_processed_at timestamp with time zone)` | False | — |
| `public.fn_revoke_mileage_application(p_application_id bigint, p_admin text, p_comment text, p_processed_at timestamp with time zone)` | False | — |
| `public.fn_survey_detail_validate()` | False | — |
| `public.fn_survey_response_check_complete()` | False | — |
| `public.fn_survey_response_fill_snapshot()` | False | — |
| `public.fn_topcit_score_fill_snapshot()` | False | — |
| `public.fn_write_change_log(p_target_type text, p_target_id text, p_action_type text, p_before_value jsonb, p_after_value jsonb, p_processed_by text, p_reason text, p_processed_at timestamp with time zone)` | False | — |

최종 카탈로그에는 별도 저장 프로시저(CALL 대상)가 없다. `pbl3/11_pbl3_generate.sql`은 생성 과정에서 `pbl3_truth.sp_generate_participation()`을 임시 생성(402행)·호출(594행)한 뒤 삭제(646행)한다. 업무 승인 루틴은 함수다. 관련 함수 본문은 `schema/08_procedures.sql`, 설문·TOPCIT 트리거는 각 도메인 DDL, PBL3 함수는 12/14/15 SQL에 있다. 이 목록은 확장 모듈 제공 함수를 제외한다.

검증 클러스터의 audit_owner는 새 클러스터 소유자이며 운영 역할이 아니다. analytics_reader는 NOLOGIN·NOSUPERUSER·NOBYPASSRLS였다. 실제 운영 로그인 역할·권한·RLS·서버 API는 미검증이다. 카탈로그 역할 목록은 비밀번호나 접속 문자열을 저장하지 않는다.

## 5. 미션2 변경 및 미확인 영역

public 32표의 컬럼·관계·제약 DDL은 미션2 기준과 동일하다. pbl3 28표와 pbl3_truth 5표가 별도 스키마에 추가됐으며 public→pbl3의 원장 동기화 FK나 서비스는 없다. 같은 이름의 표는 다른 역할/정책을 가진다. 특히 public의 재응답 허용·최신 완료 집계와 pbl3의 학생/조사 UNIQUE는 다르다.

현재 적용된 마이그레이션 이력 표는 소스에 없으며 기존 DB의 적용 순서는 확인할 수 없다. ERD의 analytics.model_run/program_forecast/student_recommendation은 설계 제안이고 현재 DDL의 표가 아니다. 다른 이력 가지의 analytics extra5는 현재 HEAD에 포함되지 않으며 기존 DB에 실제 설치돼 있는지는 미검증이다. 없는 dbml과 역사 분석 소스에 대한 경로는 [06](06_history_and_service_evidence.md)에 기록했다.

원래 DB에 추가 스키마·사용자 표·수동 DDL·삭제된 표·미검증 FK·비활성 트리거·다른 행 수가 있는지 확인하지 못했다. 접속 정보가 안전하게 제공되면 `run_readonly.py`의 전 스키마 열거를 먼저 실행해 이 65표와 집합 차이를 확인해야 한다. 이 보고서는 그 절차를 완료했다고 표시하지 않는다.
