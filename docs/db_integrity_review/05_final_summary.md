# 데이터베이스 정규화·무결성 종합 보고서

**종합 판정: FAIL — 재구축한 현재 코드에서 업무 제약 반례와 2NF 위반이 확인됐다. 기존 업무 DB의 현재 안정성은 NOT VERIFIED다. 기존 DB 인증이 없어 이 보고서는 운영 데이터 전수검증 완료를 의미하지 않는다.**

검사일 2026-11-25. 기존 스키마·데이터·서비스 코드는 변경하지 않았다. 실행을 수반한 쓰기는 새 임시 PostgreSQL 클러스터의 검증 전용 DB에 한정했다. 원래 DB에는 조회도 성공하지 못했으며 마이그레이션을 적용하지 않았다.

## A. 전체 검사 요약

| 구분 | 결과·분모 |
|---|---|
| 현재 소스의 전체 테이블 | **65** = public32 + pbl3 28 + pbl3_truth5 |
| 실제 기존 DB 전체 테이블 | **NOT VERIFIED / 총수 미확정**. 소스 외 표 설치 여부도 미검증 |
| 구조·정규화 검토 완료 | **65/65** (고차 종속은 근거 부족을 별도 표시) |
| 실제 SQL 검사 완료 | **격리 재구축 65/65**, 기존 DB **0/65** |
| 정규화 최종 표별 판정 | **PASS3 / FAIL2 / WARN13 / NOT VERIFIED47** |
| 무결성 표별 종합(격리 구조·추가 업무 강제 포함) | **PASS42 / FAIL7 / WARN16 / NOT VERIFIED0** |
| 기존 DB 무결성 표별 판정 | PASS0 / FAIL0 / WARN0 / **NOT VERIFIED65**; 소스 외 표는 총수도 미확정 |
| 현재 가상 데이터 | 65표 **45,825행**, 일반 제약 **613 PASS/0위반**, 업무조회 **30 PASS/0위반** |
| 추가 읽기 검사 | EXCLUDE 구간 **3 PASS**, 고정 seed 예상값 **15 PASS**, 가상 정답 관계 **6 PASS** |
| 설문 척도 확인 | public/PBL3 SCALE 척도 NULL·범위 **2 PASS**; PBL3의 향후 NULL 차단은 구조 WARN |
| 기존 회귀 테스트 | T01~T13 **13파일 exit0**, 표 형식 PASS154 + NOTICE PASS31, FAIL0 |
| 기존 조회 | Q01~Q12 **12파일 exit0**, public을 우선한 읽기 전용 실행 |
| 추가 오류 사례 | **B01~B10 10반례 재현**: 잘못된 변경 9개 각 1건 + search_path 충돌 1. 모두 격리/롤백 |
| 추가 정상·오류 경계 | public/PBL3 학기 EXCLUDE **4 PASS**; 겹치는 종료일 거절·다음날 시작 허용 |
| 정적 웹 산출물 | **12 PASS / 0위반**; 현재 DB와 동시점 대조는 아님 |
| 총 지적·설계 주의사항 | **35개** = FAIL9 + WARN26; 중복 주제 BL/N/H 통합 |
| 심각도 | Critical0 / **High10 / Medium18 / Low7** |
| 미검증 항목 | **8개 작업군 U01~U08**; 정규화 최종 NV47표와 기존DB NV65표는 다른 축이며 합산하지 않음 |

정규화 FAIL 2표는 현재 데이터가 서로 모순된다는 뜻이 아니라, 생산 코드로 확인한 부분 함수 종속을 한 복합 키 표에 저장한 설계 위반이다. 반례 10개도 기존 DB 손상 개수가 아니다. PASS는 해당 증거의 범위에 한정한다. WARN에는 즉시 제거할 오류 외에 의도적 캐시·스냅샷의 관리 주의도 포함한다. NOT VERIFIED는 오류로 단정하지도 통과 처리하지도 않았다.

## B. 문제가 발견되지 않은 부분

- **개체·참조·도메인 데이터**: 65표 전체에서 353 NN, 101 CHECK, 74 FK, 63 PK, 22 UNIQUE/부분 UNIQUE 조회를 실행해 위반 0건. 3개 EXCLUDE의 기존 구간도 중첩 0쌍이었다. FK 자료형 74쌍 일치, 제약 validated=true, 인덱스 valid/ready=true, 사용자 5개/내부 296개 트리거의 일반 활성 확인. PK 없는 두 singleton 표는 별도 WARN이다.
- **public 승인 함수 경로**: 학생정보 요청/반려/승인, 마일리지 승인/반려/취소/회수, 예산 한도·지출 승인/반려의 상태·잠금·로그 원자성을 코드 및 T05~08/T11로 확인했다. 로그 실패 시 전체 실패 사례도 기존 테스트에서 실행했다. 다중 세션 부하는 미실행이다.
- **원장-집계 대조**: 학생32명의 캐시-승인원장, TOPCIT 소유자, 사업·항목14개의 승인 지출 한도, public/PBL3 설문 소속·유형·완료 및 모델 범위 등 D01~D30 모두0위반. 승인 금액 스냅샷은 신청 이후 기준표 변경과 같아야 하는 값으로 오판하지 않았다.
- **조회 의미·예상값 비교**: Q05의 0점 학생 유지·COALESCE, Q07의 파일 lateral 집계, Q08/Q09의 승인 지출 집계, Q10/Q11의 최신 완료 응답·가중 집계를 확인했다. 고정 seed의 승인 마일리지 2,825점, 승인 지출 106,750,000원, 최초예산 기준 잔액 1,203,250,000원, 최신 완료 응답 128건·점수 응답 384건·평균 2.99점 등 15개 예상값이 일치했다. public의 재응답은 허용 정책이므로 일괄 중복 오류로 처리하지 않았다.
- **현재 미션3 분석 실행**: 격리 DB에서 모델을 실제 학습해 run1/effect17/factor1288/forecast250을 생성했고 AUC0.873/회차 MAE13.2를 기록했다. 해당 실행은 저장 파이프라인이 동작함을 보여주며 다른 데이터에서의 모델 성능을 보증하지 않는다.
- **정적 웹 데이터 내부 정합성**: 학생 1,596명 합계·학기 참조·그룹 평균·순위, 일정 10회차×25시간대, 만족도 35프로그램·3,660응답 및 역사 커밋의 11개 출처 해시를 확인했다. 가상 정답 5,376행과 출석의 연결 등 6개 생성 관계 검사도 0위반이다. 예산 화면은 독립 시연값이며 DB 결과로 혼동하지 않았다.

## C. 문제가 발생한 부분

아래는 중복을 통합한 등록표다. BL/N/H 번호의 같은 주제는 한 번만 센다. I20은 두 무키 singleton을 합쳐 정규화 N-06의 High를 적용했기 때문에 04 단독 집계와 심각도 분포가 다르다. I21 등 의도적 중복은 제거 명령이 아니라 유지 근거·관리 필요의 WARN이다.

| 번호(원문 ID) | 테이블/기능·문제 유형 | 판정 | 심각도 | 실제 영향 | 권장 조치 |
|---|---|---|---|---|---|
| I01 (BL01/B01) | public.survey_response/detail: 완료 상세를 다른 응답으로 이동할 때 OLD 헤더 검증 누락 | FAIL | High | 완료 응답에 답변 0건을 생성 | OLD/NEW 두 헤더 검증 또는 완료 응답의 상세 소유 이동 차단 |
| I02 (BL02/B02+B09+B10) | public.survey_response: 완료 헤더의 조사·학생 변경 및 미완료 복귀 금지 정책 미강제 | FAIL | High | 조사 불일치·타 학생 재귀속·완료 취소가 각각 허용됨 | OLD 완료 상태에서 조사·학생·완료 상태의 불변성 강제 |
| I03 (BL03/B03) | public.survey_question/detail: 사용 중인 문항 유형 변경 시 기존 상세 재검증 누락 | FAIL | High | TEXT 문항에 기존 숫자 응답이 남음 | 문항 버전 관리 또는 응답 존재 시 유형·척도 변경 제한 |
| I04 (BL04/B04) | public 조회·함수/PBL3 설치 세션: search_path=pbl3,public이 미션2 이름 해석을 변경 | FAIL | High | Q01의 student.phone_number 참조 오류 재현 | 업무 SQL의 public 명시 및 함수 search_path 고정; 빌드 세션 설정 복원 |
| I05 (BL05-a/N-08/B05+B07) | pbl3.survey/question/response_detail: 복합 소속·문항 유형·완료·척도 필수 검증의 공백 | FAIL | High | 프로그램/조사 관계 반례 각각 1건; SCALE의 NULL 상한 허용은 정적 WARN | 회차에서 프로그램 유도 또는 복합 FK, 같은 조사·유형·완료·척도 NOT NULL 검증 |
| I06 (BL05-b/N-08/B06) | pbl3.expenditure: 지출의 program_id와 session_id 프로그램 불일치 허용 | FAIL | High | 잘못된 프로그램 비용 귀속 1건 생성 | 프로그램 유도 또는 (session_id,program_id) 복합 FK |
| I07 (BL05-c/B08) | pbl3.mileage_criteria/정보변경 요청: 음수 지급 기준 허용; 처리상태·시각 정책도 미흡 | FAIL | Medium | participation_mileage=-1 한 건 생성; 처리상태 부분은 정적 위험 | 0 허용 정책을 정하고 범위 CHECK·처리 메타정보 및 상태 전이 강제 |
| I08 (BL05-d) | pbl3.program_participant: 출석·신청 시각과 회차 상태의 교차 조건 미강제 | WARN | Medium | 역전 시각·미래 출석의 입력 가능성; 현재 D19/D20은 0건 | 시간·취소·출석 정책 확정 후 제약·전용 입력 경로 추가 |
| I09 (BL06) | 사용자 권한/업무 함수: 요청자 인자가 실제 로그인 신원과 연결되지 않음; 직접 DML 우회 경계 없음 | WARN | High | 실자료 도입 시 타인 조회·승인 우회 가능성; 실제 API 미검증 | 인증 서버·최소 권한 역할·본인 범위와 승인 전용 경로 설계 |
| I10 (BL07/H-04) | 정적 학생 활동 화면: 관리자 문구만으로 전체 학생 JSON 접근이 제한되지 않음 | WARN | High | 현재 합성 시연 데이터; 실자료 사용 시 과도한 공개 위험 | 실자료는 인증 API로 필요한 행만 반환, 화면 입력 이스케이프 |
| I11 (BL08) | public.topcit_score/change_log: 직접 점수 수정의 자동 변경 로그 보장 없음 | WARN | Medium | 미래 수정의 before/after 누락 가능성 | 전용 정정 함수·권한 제한 또는 변경 트리거 |
| I12 (BL09) | public.expenditure/initial_budget: 지출 취소 함수·예산 변경 전용 이력 경로 미구현 | WARN | Medium | 취소·한도 조정 시 원장과 감사 이력 보장 부족 | 취소·예산 변경의 상태 전이/이력 기능 구현 |
| I13 (BL10) | public.survey_response: 설문 OPEN·모집기간의 입력 정책 미강제 | WARN | Medium | 기간 밖 응답의 허용 기준 불명확; 완료 복귀는 I02로 별도 확정 | 기간 관련 정책을 문서화한 뒤 입력 경로에 적용 |
| I14 (BL11) | Q11/analytics 만족도 집계: respondent_count는 고유 학생 수가 아닌 제출 응답 수 | WARN | Low | 복수 조사 합계의 표시 용어 오해 가능성 | 제출 건수와 고유 학생 수를 구분 제공 |
| I15 (BL12) | pbl3.mv_candidate/SMS 특징: 과거 승인 거부 하나라도 있으면 이후 재동의를 반영하지 않음 | WARN | Medium | 거부 후 재동의 시 특징값 오분류 가능성 | 기준 시각 직전 최신 승인 변경을 시각+ID로 선택 |
| I16 (BL13/H-02) | 분석 MV·모델·정적 JSON: 원본·캐시·내보내기의 동일 실행 세대 보장 없음 | WARN | Medium | 원본 갱신 후 서로 다른 시점 숫자 혼용 가능성 | refresh→학습→export의 버전·기준일·실행 ID·해시 연결 |
| I17 (BL14) | pbl3.p2_model_run 및 결과표: 자기 INSERT ID 대신 전체 MAX(run_id) 조회 | WARN | High | 동시 학습 시 다른 실행에 결과 귀속 가능성; 동시 실행 미검증 | INSERT ... RETURNING run_id 사용 |
| I18 (BL15) | pbl3 문항/후보 분석 뷰: CONTENT 문항 1개 가정이 키로 보장되지 않음 | WARN | Medium | 복수 CONTENT 허용 시 후보 행 증식 또는 MV UNIQUE 갱신 실패 가능성 | 복수 문항 사전 집계 또는 명시적 단일 문항 키 |
| I19 (BL16) | pbl3 참여 지표: 학기 시작 하드코딩·취소 신청을 포함한 등록 용어 | WARN | Low | 다른 기준일 적용 및 유효 신청 해석에 주의 필요 | as_of·학기 기준을 사용하고 신청 경험/유효 신청을 구분 |
| I20 (BL17/N-06) | pbl3.generation_meta/pbl3_truth.coef: 식별키·최대 1행 제약이 없는 메타정보 | WARN | High | 다중 행이면 scalar subquery 오류·CROSS JOIN 증식 가능성 | singleton PK+CHECK 또는 생성 실행 ID와 명시적 버전 선택 |
| I21 (N-01) | public.admin/student: 참조용 상수 subtype 판별자 중복 | WARN | Low | 의도적 FK 판별 속성; 현 구조 유지 가능, 무조건 분해 대상 아님 | 복합 FK의 하위유형 보장을 보존하고 중복 목적 문서화 |
| I22 (N-02) | public.professor: 교수 소속이 자유 입력 문자열 | WARN | Low | 동일 소속 표기 차이·기준정보 중복 가능성 | 외부 교수 허용 정책 확인 후 내부/외부 소속 모델 분리 검토 |
| I23 (N-03) | public.student: 승인 원장 합계를 cumulative_mileage에 중복 캐시 | WARN | Medium | 함수 정상 경로는 일치; 직접 변경 시 불일치 가능성 | 캐시 유지 목적과 쓰기 경로 제한·정기 대조 유지 |
| I24 (N-04) | public.mileage_application: TOPCIT 원장 학생과 신청 학생의 중복 저장 | WARN | Medium | 전용 생성 함수는 검사하나 개별 FK만으로 소유자 동일성 미강제 | 복합 FK 또는 직접 쓰기 차단으로 소유자 불변식 보존 |
| I25 (N-05) | public/pbl3.survey_question: 문항 유형과 고정 척도 상한의 종속 가능성 | WARN | Low | 척도 고정 정책이면 비키 속성 종속; 가변 정책 미확인 | 척도 버전/정책 확인 후 도메인 또는 문항별 설정으로 명시 |
| I26 (N-07) | pbl3.program: 대표 일자·반복 시리즈 메타정보 중복 | WARN | Medium | 회차 변경 시 대표 일자 갱신 이상 가능성; 현 데이터는 일치 | 대표 일자의 의미 확정 후 뷰 유도 또는 시리즈 기준정보 분리 |
| I27 (N-09) | pbl3.p2_effect: 반복 표시명·계수에서 계산되는 오즈비 | WARN | Medium | 버전 스냅샷/정밀도 정책 불명확; 상충은 관측 안 됨 | 표시명 버전 관리·파생값 뷰 또는 반올림 스냅샷 근거 명시 |
| I28 (N-10) | pbl3.p2_session_factor: (run,session)→predicted_now가 복합 키 일부에 종속 | FAIL | Medium | 184회차 기준 예측이 요인별 1,288행에 반복 | 실행-회차 기준표와 요인별 상세로 분해 |
| I29 (N-11) | pbl3.p2_slot_forecast: slot_date·eligible가 시간대를 포함한 복합 키 일부에 종속 | FAIL | Medium | 날짜 50그룹·모집단 10그룹이 250행에 반복 | 실행-회차/요일 기준표와 시간대 예측 상세로 분해 |
| I30 (H-01) | 예산 웹 시연·DB 내보내기: budget.js 독립 시연 데이터와 DB 분석 계약·문서의 차이 | WARN | Medium | DB 비용 검증으로 현재 UI 두 교육 수치를 입증할 수 없음 | 시연과 DB 연결 서비스를 구분하고 실제 소비 경로 문서 정비 |
| I31 (H-03) | 만족도 분석 재현 경로: provenance 대상 9개 파일이 현재 체크아웃에 없음 | WARN | Medium | 역사 커밋 해시는 일치하나 단일 HEAD로 재생성 불완결 | 분석 패키지 또는 필요한 커밋·복원 경로 명시 |
| I32 (H-05) | ERD·설계·현재 문서: 설계/구현 문서와 잔액·한도잔여 용어가 혼재 | WARN | Low | 시드 문서는 한도잔여를 잔액으로 표기; 현재 표 목록도 혼동 가능 | 설계/구현/역사 문서의 버전·유효 경로 및 잔액 정의 표시 |
| I33 (H-06) | 학생 활동 과거 학기 평균: 현재 학년 집단으로 과거 학기를 비교 | WARN | Medium | 과거 동일 학년 평균으로 오해할 수 있음 | 현재 집단 기준 문구 또는 당시 학년 재산정 |
| I34 (03 모델 도메인) | pbl3.p2_model_run/effect/session_factor/slot_forecast: 성능·확률·인원 범위와 요인 차이식의 DB 제약 부족 | WARN | Medium | D25~D28은 현재 0위반이나 미래 직접 잘못된 값의 저장을 완전히 차단하지 않음 | 허용 범위·NULL·음수 효과 정책을 확정하고 CHECK 및 입력 회귀 추가 |
| I35 (03 감사 원장/04 Q02) | public.change_log 및 이력 조회: 다형 대상 참조와 사유 문구에 의존한 이력 연결 | WARN | Low | 원장 보존을 위한 비FK 설계는 가능하나 잘못된 대상·사유 변경 시 연결 누락 위험 | 감사 대상 코드·논리 연결 키를 명시하고 로그 삽입 경로 제한; 역사 로그 보존 |

### 재현 방법·관련 위치

쓰기 재현은 새 격리 클러스터의 swknu_audit_business에만 허용한다. `psql -X ... -d swknu_audit_business -f tests/db_integrity/90_sandbox_regressions.sql`에서 B01~B10 기대 반례가 모두 재현됐고 각 블록은 ROLLBACK했다. 실제 SQL과 각 기대/실제값은 04와 evidence/business_results.json을 참조한다. 나머지는 정적 소스 검토 또는 읽기 조회 근거이며 실행된 반례로 과장하지 않는다.

- **I01**: 90_sandbox_regressions.sql B01; schema/07_survey.sql:103.
- **I02**: 90_sandbox_regressions.sql B02/B09/B10; docs/설계보완.md §8; schema/07_survey.sql:146.
- **I03**: 90_sandbox_regressions.sql B03; schema/07_survey.sql:20.
- **I04**: 90_sandbox_regressions.sql B04; pbl3/10_pbl3_schema.sql:22.
- **I05**: 90_sandbox_regressions.sql B05/B07; pbl3/10_pbl3_schema.sql:206; 07_survey_scale_readonly.sql.
- **I06**: 90_sandbox_regressions.sql B06; pbl3/10_pbl3_schema.sql:274.
- **I07**: 90_sandbox_regressions.sql B08; pbl3/10_pbl3_schema.sql:107,159.
- **I08**: pbl3/10_pbl3_schema.sql:189; D19/D20.
- **I09**: schema/08_procedures.sql:45,67; tests/T10_access_control.sql.
- **I10**: docs/tabs/student.js; docs/data/students.json; 04/06 문서.
- **I11**: schema/04_topcit.sql; queries/Q12_change_log.sql.
- **I12**: schema/06_budget.sql; schema/08_procedures.sql:773.
- **I13**: schema/07_survey.sql; 04 §3.6.
- **I14**: queries/Q11_survey_by_dept_grade.sql; schema/09_analytics.sql.
- **I15**: pbl3/12_pbl3_views.sql:72,248.
- **I16**: pbl3/12,15,16; docs/data/*.json; 04/06 문서.
- **I17**: pbl3/p2/participation_model.py:255.
- **I18**: pbl3/12_pbl3_views.sql:40; 04 §5.
- **I19**: pbl3/12_pbl3_views.sql:240; 04 §5.
- **I20**: pbl3/10_pbl3_schema.sql:294; NF-D05; 02 N-06.
- **I21**: schema/01_common.sql; schema/03_student.sql; 02 N-01.
- **I22**: schema/02_master.sql; 02 N-02.
- **I23**: D01/NF-D07; schema/08_procedures.sql; 02 N-03.
- **I24**: D02; schema/05_mileage.sql; 02 N-04.
- **I25**: NF-D08; 02 N-05.
- **I26**: NF-D09; pbl3/11_pbl3_generate.sql; 02 N-07.
- **I27**: NF-D04; participation_model.py; 02 N-09.
- **I28**: normalization_dependencies.sql NF-D01; 02 N-10.
- **I29**: normalization_dependencies.sql NF-D02/D03; 02 N-11.
- **I30**: docs/tabs/budget.js; pbl3/BUDGET_WEB_README.md; 06 H-01.
- **I31**: frontend_results.json; 06 H-03.
- **I32**: docs/kongju_scholaship_ERD.pdf; docs/시드데이터.md; docs/설계보완.md §7; 06 H-05.
- **I33**: students JSON/export; 06 H-06.
- **I34**: pbl3/15_pbl3_participation.sql; tests/db_integrity/03_business_data_readonly.sql D25~D28.
- **I35**: schema/01_common.sql:83; queries/Q02_student_change_history.sql; 04 §7.

## D. 정규화 개선 필요 사항

| 대상 | 현재 → 권장 구조 | 판단·영향 |
|---|---|---|
| p2_session_factor | `(run,session,factor,predicted_now,...)` → `run_session_baseline(run,session,predicted_now)` + `session_factor(run,session,factor,...)` | 2NF FAIL. 184그룹이 7요인에 반복. 모델 INSERT·분석 export는 새 조인에 맞춰 변경 필요. 기존 JSON 계약은 뷰로 보존 가능 |
| p2_slot_forecast | `(run,session,weekday,time,slot_date,eligible,...)` → `run_session_population(run,session,eligible)` + `run_session_day(run,session,weekday,slot_date)` + 시간대별 forecast 상세 | 2NF FAIL. 날짜·모집단의 부분 종속. 예측 스냅샷은 run_id에 귀속해 보존. 일정·회차 비교 export에 영향 |
| generation_meta/coef | 무키 행 → `singleton_id CHECK(id=1) PK` 또는 `generation_run`별 키·명시적 최신 선택 | WARN. 빈 표/복수 행 및 학생 기준일 해석을 함께 해결. 가상 생성·MV·모델에 영향 |
| pbl3.expenditure / survey | 회차와 프로그램을 별도 저장 → 프로그램 유도 또는 일관성 복합 FK | 현재 소속 반례는 FAIL. survey는 session_id 후보키가 있어 중복 program 자체를 무조건 3NF 위반으로 보지 않음 |
| 학생 캐시·지급액·응답 당시 소속·모델 계수 | 캐시는 승인 원장 대조/쓰기 제한, 승인·소속·실행값은 역사 스냅샷으로 유지 | 의도적 반정규화와 역사 보존을 구분. 일괄 삭제·현재 기준표 값으로 덮어쓰기 금지 |

정규화 65표별 후보키·FD·1NF~5NF 결과와 분해 전후 전체 구조는 [02](02_normalization_review.md)에 있다. 4NF/5NF에는 독립 MVD/JD의 완전한 업무 규칙이 필요하므로 근거 없는 PASS를 주지 않았다.

## E. 미검증 사항

| ID | 미검증 범위 | 사유 | 필요한 조건 |
|---|---|---|---|
| U01 | 기존 DB 전체 스키마·표·컬럼·적용 drift·트리거/인덱스 활성 | 실제 업무 DB 인증 불가; 실제 표 총수 미확정 | 비밀 노출 없는 읽기 전용 접속 설정; 카탈로그 전수 열거 |
| U02 | 기존 DB 65표 및 추가표의 실제 행·중복·고아·범위·캐시/집계 | 현재 데이터 조회 불가 | 같은 스냅샷의 읽기 SELECT 실행 |
| U03 | 대부분 표의 미명세 4NF/5NF·일부 후보키/척도/시점 정책 | 독립 MVD/JD·업무 규칙 부족 | 담당자 요구사항 확인·후보키/종속성 명세 |
| U04 | 실제 로그인·학생 본인/관리자 API 인가·운영 권한 | 현재 체크아웃에 인증 백엔드 없음 | 배포 서버·검증 계정·API 테스트 환경 |
| U05 | 다중 세션 경쟁·데드락·재시도·모델 실행 ID 경쟁 | 단일 세션 회귀만 수행 | 격리 다중 세션 테스트·동시성 일정 |
| U06 | 증빙 실파일 존재·다운로드 권한·외부 지출 연계 | 저장소에는 메타정보뿐 | 테스트 파일 저장소/외부 시스템 계약 |
| U07 | 게시 JSON과 기존 DB의 동시점 일치·현재 소스 단독 재생성 | 독립 시연·역사 소스 누락·실제 DB 미접속 | 출처 버전/실행 ID/원본 스냅샷·분석 패키지 |
| U08 | 모든 오류/삭제/장애 조합 및 실제 서비스 UI·브라우저 접근 검증 | 현재 감사는 SQL/코드/정적 산출물 범위; 원래 서비스 시험 미실행 | 격리 서비스 환경·추가 경계값·삭제 정책·장애 복구 시나리오 |

## F. 미션2 대비 변경 및 영향

- **유지**: 미션2 기준 ee8f2ec 대비 public 32표의 schema/seed/queries/migrations 변경 없음. T09는 별도 학과 fixture NAT→DAI 수정. 기존 테스트가 재구축 환경에서 모두 실행됐다.
- **추가**: pbl3 28표와 pbl3_truth 5표, 분석 뷰·MV·Python 모델 결과와 정적 JSON 서비스가 추가됐다. public의 업무 원장과 분리된 합성 세계이며 동기화 서비스가 아니다.
- **정규화 영향**: 모델 결과 2표의 부분 종속이 새로 존재하고, 대표일·회차/프로그램·표시명/파생값·무키 메타정보의 관리 위험이 추가됐다. 기존 public 설계의 캐시/스냅샷도 다시 검사했다.
- **무결성 영향**: 새 스키마는 public의 강한 설문·승인 트리거를 그대로 갖지 않는다. 정상 생성 자료에서는 위반 0이지만 잘못된 입력을 허용한다. public에 새 FK가 붙은 것은 아니므로 pbl3 추가가 public 행을 직접 변경하는 구조는 아니다.
- **기존 SQL 영향**: 독립 schema라도 같은 세션의 search_path가 바뀌면 기존 무수식별자 쿼리가 충돌한다(B04 재현). Q01~12의 정상 실행은 public 경로가 고정된 조건이다. 다른 이력 가지의 추가 analytics 표와 ERD 제안은 현재 구현 수 65에 포함하지 않았다.
- **서비스 영향**: 학생·일정·만족도는 내보낸 스냅샷이며 현재 예산 탭은 JS 자체 시연이다. UI 검증과 업무 원장 검증의 범위가 다르며 신규 표에 기존 제약이 자동 적용되지는 않는다.

## G. 개선 우선순위

1. **기존 DB 확인부터 완료**: 안전한 읽기 전용 접속으로 U01/U02를 실행하고 추가 표·적용 버전·현재 위반을 확정한다. 현 보고서만으로 운영 데이터의 정상 여부를 판정할 수 없다.
2. **확정 업무 반례 차단**: I01~I07의 설문 역방향 검증·복합 소속·음수 기준과 search_path를 수정 검토한다. survey/question/response/detail, pbl3.expenditure, 마일리지와 Q01~12·만족도·비용 export가 영향받는다.
3. **실자료 공개·동시 실행 경계 보완**: I09/I10의 인증·역할·필요 행 반환, I17의 RETURNING을 적용 검토한다. 학생 활동 API와 승인 함수 호출자, 모델 결과 전체에 영향이 있다. 실제 침해나 동시 실행 손상을 확인한 결과는 아니다.
4. **키·정규화·갱신 이력 보완**: I20/I28/I29와 TOPCIT 정정·예산 변경/취소(I11/I12)를 검토한다. 기존 기록을 보존하는 마이그레이션 계획·호환 뷰·전후 집계 대조를 먼저 설계한다.
5. **분석 계약·재현성 정비**: SMS 최신 승인/학기 기준·캐시 세대·집계 용어·분석 소스 경로·예산 시연 문서를 정비한다. 모델/JSON의 버전과 기준일을 연결하고 12개 정적 검사를 유지한다.

이 감사에서는 위 권고안을 적용하지 않았다. 원본 파일·스키마·데이터를 보존했고 새 보고서·검증 SQL/실행 도구·비식별 집계 증거만 추가했다. 임시 검증 클러스터는 정상 중지했으며 기존 PostgreSQL의 접속 응답은 유지됐다. 기존 추적 파일의 git diff는 비어 있고 이번 결과물은 두 새 디렉터리의 미추적 파일로 남겼다.

## 결과물과 재현

- [01 전체 스키마·테이블 목록](01_schema_inventory.md)
- [02 정규화 전체 검토](02_normalization_review.md)
- [03 테이블별 무결성 결과](03_integrity_review.md)
- [04 업무·트랜잭션·기존SQL](04_business_logic_review.md)
- [06 Git이력·정적서비스 증거](06_history_and_service_evidence.md)
- [검증 실행 안내 및 SQL](../../tests/db_integrity/README.md) / [수집된 집계 증거](evidence/)

- [실행·범위·종료 및 파일 해시 기록](evidence/execution_manifest.json)

방법 참고: [PostgreSQL16 제약](https://www.postgresql.org/docs/16/ddl-constraints.html), [schema/search_path](https://www.postgresql.org/docs/16/ddl-schemas.html), [INSERT RETURNING](https://www.postgresql.org/docs/16/sql-insert.html), [명시적 잠금](https://www.postgresql.org/docs/16/explicit-locking.html).
