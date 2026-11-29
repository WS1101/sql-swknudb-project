# 이력·설계자료·웹 서비스 데이터 연계 근거

검토일: 2026-11-25. 현재 작업 트리의 기준 커밋은 `089bc9d`이다. 이 문서의 **Git·DDL·JSON 검사**는 실제로 수행했지만, 실제 운영 DB 조회 결과를 대신하지 않는다. 실제 시스템 카탈로그 및 데이터 검사 결과는 `01_schema_inventory.md`, `03_integrity_review.md`, 업무 재현은 `04_business_logic_review.md`를 따른다.

## 1. 자료 범위와 확인 수준

| 자료 | 실제 확인 내용 | 판정 및 한계 |
|---|---|---|
| `README.md` | 미션2 스키마 32표, Q01~Q12, T01~T13, 권한·누적 마일리지 정책 및 미구현 항목 | PASS: 문서 확인. 기재된 과거 PASS를 이번 실행 결과로 전용하지 않음 |
| `docs/설계보완.md` | 사용자 배타성, 요청 처리, TOPCIT·설문 시점 스냅샷, 신청 시점 점수 보존, 부분 UNIQUE 정책 | PASS: 정책 근거 확인 |
| `docs/검증보고서.md` | seed 기준 예상값과 과거 검증 결과 | PASS: 비교용 기준. 실제 DB 버전 항목은 `TODO`이며 현재 DB의 성적표가 아님 |
| `docs/시드데이터.md` | 초기 데이터 수와 집계 예상값 | WARN: 잔액이라고 적은 1,110,250,000원은 실제 한도잔여이며 Q08의 최초예산 기준 잔액과 용어가 다름 |
| 미션1 PDF·DOCX | 학생·관리자, TOPCIT, 승인 마일리지, 예산·지출, 만족도 요구사항 및 정규화 검토 요구 | PASS: PDF 8쪽, DOCX 155문단·8표의 텍스트/표 구조 확인. 공식 FD 전체가 문서화된 자료는 아님 |
| 미션2 PDF·DOCX | 중복 정책 선택 허용, 정상·오류·경계값 검사, 승인·반려·롤백 및 Q01~Q12 요구 | PASS: PDF 6쪽, DOCX 56문단·6표 확인 |
| `docs/kongju_scholaship_ERD.pdf` | 2쪽 ERD의 컬럼·자료형·관계 텍스트 | PASS: public 설계와 분석 확장 초안 확인. 현재 구현과 구분 필요 |
| `docs/erd_v2.dbml` | README와 설계보완 문서에서 참조 | NOT VERIFIED: 현재 파일이 없음. 실제로 확인한 ERD는 위 PDF |
| `migrations/` | 현재 추적 파일 조사 | N/A: `.gitkeep` 외 실행 마이그레이션 파일 없음. 적용 상태가 관리된다는 증거 없음 |
| 현재 백엔드/API 코드 | 현재 트리의 JS/Python 및 웹 진입점 조사 | N/A: 현재 GitHub Pages는 정적 HTML/JS·JSON이며 DB 갱신 API 없음. 외부에 별도 배포된 서버의 존재·설정은 NOT VERIFIED |
| 역사적 분석 애플리케이션 | `1215df5` 트리의 `analysis/app.py`, `analysis/db.py`, schema/10·11 | PASS: Git 객체로 존재 확인. 현재 트리의 활성 서버로 간주하지 않음 |

PDF·DOCX는 실제 파일 내용을 읽었으며 파일명만으로 판단하지 않았다. 원본 연락처, 접속 문자열 및 개인별 레코드는 보고서에 복사하지 않았다.

## 2. 미션2 비교 기준 및 변경 시점

공식 제출 태그가 없어 **이번 비교 기준**은 미션2 시기의 마지막 통합 커밋 `ee8f2ec`(2026-10-28, PR #27)로 정했다. 이 선택을 유일한 공식 제출본이라고 가정하지 않는다.

실제로 다음 Git 비교를 실행했다.

```powershell
git diff --stat ee8f2ec..HEAD -- schema seed queries tests migrations
git diff ee8f2ec..HEAD -- schema seed queries tests migrations
git log --all --date=iso --format="%h %ad %s" -- pbl3
```

| 시점·커밋 | 확인한 변경 | 기존 미션2에 대한 의미 |
|---|---|---|
| 2026-10-28 `ee8f2ec` | 미션2 통합 기준. public DDL·seed·조회·테스트 존재 | public 32표 비교 기준 |
| 2026-11-23 `ff3349d` | 현재 PBL3 독립 가상세계 구조의 주요 도입 | `pbl3`, `pbl3_truth`가 public을 대체하지 않고 별도로 추가됨 |
| 2026-11-23 `78b50e1` | 설문 시작 시각·품질·후속 참여 분석 연결 | `14_pbl3_survey_insight.sql`의 설정/관찰 범위/분석 함수 추가 |
| 2026-11-23 `d11b078` | T09 fixture의 `track_type`를 `NAT`에서 `DAI`로 수정 | 스키마 변경 아님. 미션2 DDL에 이미 존재한 `ENG/DAI` 제약과 테스트를 맞춤 |
| 2026-11-23 `1215df5` | 별도 분석 브랜치의 결과·소스 스냅샷 | 만족도 JSON의 provenance가 이 커밋을 가리킴. **현재 HEAD의 조상은 아님** |
| 2026-11-24 `7d7488c` | 2번 참여 모델/시간대 추천 | 대상 회차 1표와 모델 결과 4표, 후보 시간대 materialized view 추가 |
| 2026-11-24 `3e4ab40`, PR #31 `f0cf6f1` | 학생 활동 뷰·내보내기·네 번째 웹 탭 | 신규 학생 테이블 없이 기존 참여·회차·학기·마일리지 기준을 조회 |
| 2026-11-25 `089bc9d` | main 병합 | 현재 감사 기준 트리 |

**실제 비교 결과:** `schema/`, `seed/`, `queries/`, `migrations/`는 `ee8f2ec`와 현재 HEAD 사이에 내용 변경이 없다. `tests/`의 변경은 위 T09 fixture 1줄뿐이다. 그러므로 이 비교 범위에서는 기존 public 테이블의 컬럼·FK·CHECK가 미션3 때문에 변경되었다고 볼 근거가 없다. 다만 실제 배포 DB가 이 DDL과 같은지는 카탈로그 대조로 별도 판정해야 한다.

`pbl3/reset_pbl3.sql`은 public에 직접 의존하지 않도록 설계되었지만 스키마 DROP을 포함한다. **기존 DB에 이번 감사를 위해 실행하지 않았다.** 안전한 재구축/쓰기 검사의 실행 여부는 주 보고서에 별도로 기록한다.

## 3. 현재 소스에 정의된 테이블 범위

현재 CREATE TABLE 정의 기준은 **65표 = public 32 + pbl3 28 + pbl3_truth 5**이다. 이는 정적 DDL 수이며, 그 자체를 실제 기존 DB 조사 완료 수로 해석하면 안 된다. 이번 감사에서 구축한 격리 DB의 실제 목록과 기존 DB 접근 한계는 01 문서에서 확인한다.

| 구분 | 테이블 | 관계·사용 목적 |
|---|---|---|
| 미션2 public 공통 7 | `app_user`, `admin`, `role`, `permission`, `role_permission`, `user_role`, `change_log` | 계정·RBAC·감사 이력 |
| 미션2 public 기준 9 | `college`, `campus`, `department`, `professor`, `budget_item`, `expenditure_subject_type`, `academic_term`, `program_type`, `survey_question_category` | 업무 코드·소속·기간·예산/설문 분류 |
| 미션2 public 학생 2 | `student`, `student_info_change_request` | 기본정보·별도 변경 요청 |
| 미션2 public TOPCIT 3 | `topcit_exam_round`, `topcit_score`, `topcit_mileage_criteria` | 회차 점수 및 적립 구간 |
| 미션2 public 프로그램·마일리지 4 | `program`, `mileage_criteria`, `mileage_application`, `attachment` | 승인 적립·증빙 |
| 미션2 public 예산 3 | `budget_project`, `initial_budget`, `expenditure` | 사업×항목 한도와 승인 지출 |
| 미션2 public 설문 4 | `survey`, `survey_question`, `survey_response`, `survey_response_detail` | 설문·문항·응답·답변 |
| 미션3 pbl3 10번 파일 20 | `campus`, `department`, `academic_term`, `academic_event`, `program_type`, `survey_question_category`, `budget_item`, `student`, `student_info_change_request`, `course_timetable`, `program`, `mileage_criteria`, `program_session`, `program_participant`, `survey`, `survey_question`, `survey_response`, `survey_response_detail`, `expenditure`, `generation_meta` | 독립 합성 관측 데이터. public과 같은 이름이어도 같은 레코드나 같은 제약조건이라는 의미는 아님 |
| 미션3 pbl3 14번 파일 3 | `survey_insight_setting`, `participation_coverage`, `survey_participation_setting` | 품질·후속 참여 관찰 범위 설정 |
| 미션3 pbl3 15번 파일 5 | `p2_whatif_target`, `p2_model_run`, `p2_effect`, `p2_session_factor`, `p2_slot_forecast` | 추천 대상·모델 실행·계수·요인·시간대 결과 |
| 미션3 pbl3_truth 5 | `coef`, `type_grade_affinity`, `student_latent`, `program_latent`, `attendee_satisfaction` | 합성 생성기 정답. 관측 데이터/학습 입력과 분리 |

`pbl3.mv_candidate`, `pbl3.mv_p2_whatif`는 물리 저장 공간을 가지지만 **materialized view**이므로 위 사용자 테이블 수에 넣지 않았다. 초기 생성 후 원본 변경을 자동 반영하지 않으므로 갱신 정책은 별도 감사 대상이다.

### 설계·다른 브랜치에만 존재하는 구조

- ERD PDF에는 `analytics.model_run`, `analytics.program_forecast`, `analytics.student_recommendation`도 그려져 있다. 현재 DDL에는 없고 README가 예측 모델 결과 테이블을 미구현으로 명시하므로, ERD상의 모든 상자를 현재 DB 누락 FAIL로 처리하면 안 된다.
- `1215df5:schema/10_survey_insight.sql`에는 `analytics.survey_insight_setting`, `survey_demo_program`, `survey_response_observation`이, `schema/11_survey_participation_link.sql`에는 `survey_participation_setting`, `participation_coverage`가 있다. 현재 체크아웃에는 두 SQL 파일이 없으며 현재 소스 65표와 구분한다. 기존 DB 접근이 가능해 이 표들이 발견된다면 역사적 정의를 추가 근거로 이용해야 한다. **존재를 추정해 검사 완료로 세지 않는다.**

## 4. public과 pbl3의 정책 차이

| 영역 | 미션2 public | 미션3 pbl3 | 영향 |
|---|---|---|---|
| 사용자 | app_user·관리자 및 역할/권한·감사 로그 | 학생 합성 데이터, 독립 기준정보 | pbl3의 student가 public의 사용자·인증 보장을 자동 상속하지 않음 |
| 프로그램 | 프로그램 단위 | 프로그램 시리즈·여러 회차, 신청/출석 및 시간표 | 회차×학생 관계가 추가되어 프로그램 단위 JOIN 시 사전 집계 필요 |
| 마일리지 | 승인 이력과 `cumulative_mileage` 캐시 | 승인 신청·TOPCIT를 생성하지 않음 | 학생 화면의 `mileage_est`는 실제 승인 잔액이 아님 |
| 만족도 | 동일 학생·조사 여러 응답을 허용, 최신 완료 응답 집계 | `(survey_id, student_no)` UNIQUE | 중복 정책이 다르며 public의 정상 중복을 pbl3 기준으로 FAIL 처리하면 안 됨 |
| 설문/지출 | 프로그램 참조 | 회차 참조가 추가됨 | 프로그램과 회차 참조의 동시 일치 보장은 별도 FK/교차 검사 필요 |
| 학년 | TOPCIT·설문에서 시점 스냅샷 사용 | 현재 학년과 `fn_grade_at` 계산 병용 | 현재 학년을 과거 학기의 학년으로 오인하지 않아야 함 |
| 저장 분석 | analytics 조회 뷰 | 2개 materialized view, p2 모델 결과표 | 원본·캐시·모델 실행·정적 JSON의 기준시점 일치 검증 필요 |

## 5. 실제 웹 데이터 흐름

| 화면 | 현재 실제 소비 | DB 측 근거 | 확인 결과 |
|---|---|---|---|
| 만족도 진단 | `satisfaction.js:49–64` → `data/satisfaction.json` | pbl3 품질/후속 참여 함수 결과를 과거 분석 파일에서 정적 내보내기 | JSON provenance와 내부 집계 확인 PASS. 현 DB와 자동 동기화되는 API는 없음 |
| 회차 일정 점검 | `schedule.js:5–11` → `data/schedule.json` | `p2/export_schedule_json.sql`이 p2 모델 실행·시간대·요인 결과를 출력 | 10회차·250후보 시간대 내부 구조 확인 PASS. 실제 최신 DB와 동일한지는 별도 비교 필요 |
| 예산 효율 | `budget.js:7–19`의 `render(root)`와 JS 내부 `programDefs` | 현재 화면은 DB·JSON을 사용하지 않는 두 교육의 점수·비용 시연 | DB 집계 검증 화면으로 사용할 수 없음. 표/그래프가 일관된 가상 계산이라는 사실과 DB 연결 여부는 구분 |
| 학생 활동 조회 | `student.js:4–10` → `data/students.json` | `16_pbl3_student_activity.sql` → `export_students_json.sql` | 1,596명 합계·그룹 평균·순위 JSON 내부 정합성 확인 PASS. 승인 마일리지가 아닌 출석 기반 추정치 |

현재 예산 탭은 코딩 교육 76명·다른 교육 60명의 점수를 JS에서 생성한다. `docs/data/budget.json`은 별개의 **18프로그램 예시**이며 `mode="illustrative"`, `source="presentation-only sample; NOT from PostgreSQL"`라고 명시되어 있다. 가상 자료를 DB 결과라고 허위 표시한 것은 아니다. 다만 현재 탭은 그 파일도 읽지 않으므로 exporter를 실행해 budget.json을 갱신해도 표시값이 바뀌지 않는다. `BUDGET_WEB_README.md`의 이전 슬라이더·DB 연결 절차는 현재 구현과 맞지 않는다.

학생 활동의 추정 마일리지는 `(학생, 프로그램)`의 최초 출석 학기에 참여 마일리지를 1회 귀속한다(`16` 파일 20–32행). public 승인·반려·회수 정책과 동일한 집계라고 해석해서는 안 된다. `export_students_json.sql`의 학년 집단 평균은 **현재 학년 집단**을 과거 학기에도 적용한다. 과거 당시 동일 학년 평균을 뜻하는지 정책은 추가 확인이 필요하다.

## 6. 실제 실행한 정적 산출물 검사

재현 파일: `tests/db_integrity/check_frontend_artifacts.py`. 이 파일은 DB 연결을 하지 않고 JSON·Git 객체를 읽으며 개인별 레코드를 출력하지 않는다.

```powershell
python tests/db_integrity/check_frontend_artifacts.py
```

| 검사 | 확인 범위 | 위반 수 | 판정 |
|---|---:|---:|---|
| 학생 식별자 중복 | 1,596명 | 0 | PASS |
| 학생 총 참여 = 학기별 참여 합 | 1,596명 | 0 | PASS |
| 학생 추정 마일리지 = 학기별 마일리지 합 | 1,596명 | 0 | PASS |
| 학생 총 참여 = 프로그램별 참여 횟수 합 | 1,596명 | 0 | PASS |
| 학생별 학기 ID가 상위 학기 목록에 존재 | 1,596명 | 0 | PASS |
| 학년 집단×학기 평균 재계산 | 28집단·학기 조합 | 0 | PASS |
| `percent_rank` 정의에 따른 상위 비율 재계산 | 1,596명 | 0 | PASS |
| 회차별 후보 시간대 25칸 | 10회차 | 0 | PASS |
| 회차별 현재 시간대가 정확히 1개 | 10회차 | 0 | PASS |
| 회차 내 `(날짜, 시각)` 중복 없음 | 10회차·250칸 | 0 | PASS |
| 프로그램별 유효 응답 합 = 메타데이터 | 35프로그램, 합 3,660건 | 0 | PASS |
| 만족도 출처 파일의 Git blob SHA256 | 11개 출처 | 0 | PASS |

**이 PASS는 현재 실제 DB 데이터가 맞다는 뜻이 아니다.** 같은 잘못된 원천에서 생성된 값도 JSON 안에서 서로 일치할 수 있다. 반대로 DB가 나중에 변경되어도 정적 JSON은 그대로일 수 있다.

만족도 메타데이터가 참조한 11개 파일은 `1215df5` Git 객체에서 모두 찾아졌으며 기재된 SHA256과 일치했다. 그중 `analysis/`의 9개 파일은 현재 작업 트리에 없으나 과거 커밋에서 복원 가능하다. 작업 트리 SQL의 CRLF와 Git blob의 LF 차이를 콘텐츠 변조로 오판하지 않았다. 현재 `pbl3/12`는 과거 참조와 같고, `pbl3/14`는 CTE `ev AS NOT MATERIALIZED`가 `ev AS`로 바뀌어 실행계획이 달라질 수 있다. 이 차이만으로 집계 정의 변경을 단정하지 않는다.

## 7. 발견 사항과 제안

| ID | 판정·심각도 | 근거와 실제 영향 | 제안 |
|---|---|---|---|
| H-01 | WARN / Medium | 현재 예산 화면은 독립 JS 시연값이며 DB exporter/예전 README와 연결되지 않음. DB 예산·지출 검증이 UI의 두 교육 수치를 검증하지 않으며 그 반대도 성립하지 않음 | 시연 탭과 DB 예산 효율 서비스를 구분하고 소비 데이터 계약·문서를 일치시킬 것. 이 감사에서는 코드 변경하지 않음 |
| H-02 | WARN / Medium | 정적 JSON은 내보내기 시점의 복사본. students/schedule에는 만족도처럼 출처 commit·버전·해시가 없음 | 승인된 버전·기준일·실행 ID·내보내기 시각·해시와 동일 스냅샷 검사 절차 추가 권고 |
| H-03 | WARN / Medium | 만족도 provenance는 검증되지만 현재 트리에서 분석 소스/보고서 9개가 없음. 단일 HEAD 체크아웃만으로 재생성 절차가 완결되지 않음 | 감사 가능한 별도 분석 패키지 또는 필요한 커밋/복원 경로를 문서화 |
| H-04 | WARN / Medium | 공개 정적 페이지의 학생 학번과 학과별 활동 데이터는 브라우저가 전체 JSON을 내려받음. 화면의 '관리자 전용' 문구는 접근 제어가 아님 | 현재 합성 데이터의 시연 범위를 유지. 실자료 적용 전 서버 인증·학생 본인/관리자 권한 검사를 구현하고 필요한 행만 반환 |
| H-05 | WARN / Low | ERD의 미구현 분석표, 없는 dbml 경로, 오래된 v1 CHANGELOG(32명/50회차)와 현재 데이터(1,596명/184회차)가 문서에 병존. 시드 문서의 '잔액' 1,110,250,000원은 한도잔여이고, Q08·설계보완 문서의 최초예산 기준 잔액은 1,203,250,000원 | 문서의 버전·현재 경로와 잔액/한도잔여 정의 명시. 역사적 v1 기록 자체를 잘못된 현재 테이블로 세지 않음 |
| H-06 | WARN / Medium | 현재 학년 집단으로 과거 학기 평균을 제공함. '같은 학년 평균'의 시점 의미 불명확 | 현재 동일 학년 집단 평균으로 문구를 명확히 하거나 당시 학년을 산정한 그룹으로 재정의 |

다음 두 문제는 04 문서의 업무 문제와 **중복 집계하지 않는다**.

- `pbl3/10_pbl3_schema.sql:22`의 세션 전역 `SET search_path=pbl3,public`은 복구되지 않는다. public 조회와 함수가 무수식별자를 쓰기 때문에 같은 세션에서 후속 Q01~Q12가 다른 스키마를 해석할 수 있다. 업무 검토 담당의 격리 DB 재현과 `90_sandbox_regressions.sql` B04 결과를 참조한다. 기존 DB에서는 이 스키마 생성 파일을 실행하지 않았다.
- `pbl3/p2/participation_model.py:255–275`는 실행 결과를 한 트랜잭션으로 저장하지만 새 실행 ID를 `max(run_id)`로 구한다. 두 실행이 겹치면 다른 실행 ID를 참조할 가능성이 있다. `INSERT ... RETURNING run_id` 사용을 권고한다. 해당 동시성 스케줄을 이 문서 담당이 실제 DB에서 재현한 것은 아니다.

`docs/설계보완.md` §8은 완료 응답의 미완료 복귀 및 조사·학생 변경을 금지한다. 현재 헤더 트리거는 이를 모두 강제하지 않으며 B02/B09/B10에서 해당 변경이 실제 허용됐다. 이 정책 차이는 04의 BL02와 종합 I02로 통합하며 별도 H 문제로 중복 집계하지 않는다. 예산의 두 잔액은 읽기 검사 A08/A09에서 각각 예상값과 일치했고, 원장 손상이 아니라 문서 용어 문제로 분리했다.

## 8. 추가로 필요한 실제 DB 대조

다음은 읽기 전용 조회 예시이며 **이 문서 담당이 실행했다고 주장하지 않는다**. 기존 DB 접근이 확인된 뒤 주 감사 실행기가 같은 일관된 스냅샷에서 수행해야 한다.

```sql
BEGIN TRANSACTION READ ONLY;
SELECT count(*) AS students FROM pbl3.student;
SELECT count(*) AS sessions FROM pbl3.program_session;
SELECT count(*) AS completed_sessions
  FROM pbl3.program_session WHERE session_status = 'COMPLETED';
SELECT count(*) AS models FROM pbl3.p2_model_run;
SELECT count(*) AS slot_forecasts FROM pbl3.p2_slot_forecast;
SELECT count(*) AS student_term_rows FROM pbl3.v_student_term_activity;
SELECT count(*) AS completed_cost_programs
  FROM pbl3.v_program_cost WHERE sessions_completed > 0;
ROLLBACK;
```

실제 운영 DB의 위 집계·모델 실행 ID·메타데이터와 배포된 JSON을 대조하는 검사, 운영 웹의 인증/권한 설정, 배포 자동화 및 동시 실행 행태는 접근/실행 증거가 없으면 NOT VERIFIED로 남긴다. 이력 비교나 JSON 내부 PASS로 이러한 미검증을 상쇄하지 않는다.
