"""Render the 2026-11-25 inventory/integrity/summary from saved aggregate evidence.

This does not connect to any database or modify original project sources.
Narrative findings are specific to this audit, not an automatic certification.
"""
import collections
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'docs/db_integrity_review'
E = OUT / 'evidence'
load = lambda name: json.loads((E / name).read_text(encoding='utf-8'))
catalog = load('catalog.json')
tables = sorted((t for t in catalog['tables'] if t['relkind'] != 'm'), key=lambda t: (t['schema'], t['name']))
generic = load('generic_results.json')
business = load('business_data_results.json')
exclusion = load('exclusion_results.json')
expected = load('seed_expected_results.json')
truth = load('truth_coverage_results.json')
scale = load('survey_scale_results.json')
nf = load('normalization_results.json')
nft = {t['table']: t for t in nf['tables']}
key = lambda t: t['schema'] + '.' + t['name']
byname = {key(t): t for t in tables}
byoid = {str(t['oid']): t for t in catalog['tables']}
esc = lambda value: str(value if value is not None else '—').replace('|', '\\|').replace('\n', ' ')
code = lambda value: '`' + esc(value) + '`'
link = lambda path: f'[{path}](../../{path.split(":")[0]})'

PURPOSE = {
    'app_user': '로그인 계정·사용자 슈퍼타입', 'admin': '관리자 하위유형',
    'role': '역할 기준정보', 'permission': '업무 권한 기준정보',
    'role_permission': '역할별 권한 연결', 'user_role': '사용자별 역할 연결',
    'change_log': '업무 변경의 before/after 감사 원장', 'college': '단과대학 기준정보',
    'campus': '캠퍼스 기준정보', 'department': '학과 기준정보', 'professor': '지출 관련 교수 기준정보',
    'academic_term': '학년도·학기·기간 기준정보', 'program_type': '프로그램 유형 기준정보',
    'student': '학생 소속·연락·동의 및 학적 정보', 'student_info_change_request': '학생 정보 변경 요청과 처리 이력',
    'topcit_exam_round': 'TOPCIT 시험 회차', 'topcit_score': '학생별 회차 성적 및 응시 당시 소속 스냅샷',
    'topcit_mileage_criteria': 'TOPCIT 점수 구간별 지급 기준', 'program': '프로그램·행사 기준정보',
    'mileage_criteria': '프로그램별 참여·수상 마일리지 기준', 'mileage_application': '신청 금액 스냅샷·승인·회수 원장',
    'attachment': '신청 증빙파일 메타데이터', 'budget_project': '예산 사업 및 운영 기간',
    'budget_item': '예산 항목 기준정보', 'expenditure_subject_type': '지출 대상 유형 기준정보',
    'initial_budget': '사업·항목별 최초 예산과 집행 한도', 'expenditure': '지출 내역 및 비용 귀속',
    'survey': '설문 조사 헤더', 'survey_question_category': '문항 분류 기준정보',
    'survey_question': '조사별 문항·유형·척도', 'survey_response': '학생 응답 헤더·완료 상태',
    'survey_response_detail': '응답별 문항의 점수 또는 서술', 'academic_event': '시험·행사 등 참여 제약 일정',
    'course_timetable': '학생별 학기 수업 시간표', 'program_session': '프로그램의 개별 회차·시간·상태',
    'program_participant': '회차별 신청·취소·출석 이력', 'generation_meta': '가상 데이터 생성 기준일·버전 메타정보',
    'survey_insight_setting': '만족도 응답 품질 분석 설정', 'participation_coverage': '참여 분석의 관측 범위 설정',
    'survey_participation_setting': '만족도·참여 연계 분석 설정', 'p2_whatif_target': '시간대 비교 대상 회차',
    'p2_model_run': '참여 예측 모델 실행·학습 범위·성능', 'p2_effect': '실행별 계수·표시명·오즈비',
    'p2_session_factor': '실행·회차·요인별 신청 감소 추정', 'p2_slot_forecast': '실행·회차·시간대별 예측',
    'coef': '가상 생성기의 계수 묶음', 'type_grade_affinity': '유형·학년별 가상 선호도',
    'student_latent': '학생의 가상 잠재 속성', 'program_latent': '프로그램의 가상 잠재 속성',
    'attendee_satisfaction': '출석자별 가상 만족도 잠재 정답',
}

def usage(t):
    s, n = t['schema'], t['name']
    if s == 'pbl3_truth':
        return '가상 생성·평가 전용; 직접 웹 API 없음'
    if s == 'pbl3':
        if n.startswith('p2_') or n in ('course_timetable', 'academic_event', 'participation_coverage'):
            return '시간대·출석 분석 → schedule JSON/회차 일정 점검'
        if n.startswith('survey'):
            return '만족도 분석 뷰·내보내기 → 만족도 진단'
        if n in ('program_participant', 'mileage_criteria', 'student', 'student_info_change_request'):
            return '참여·추천 특징/학생 활동 JSON; 만족도·일정 분석에서도 사용'
        if n in ('expenditure', 'budget_item'):
            return 'SQL 비용 분석; 현재 budget.js의 두 프로그램 시연값과 직접 연결되지 않음'
        return '미션3 가상 분석·내보내기 기반; 실시간 갱신 API 없음'
    if n.startswith('survey'):
        return 'Q10·Q11, analytics 만족도 뷰, 설문 검증 트리거'
    if n.startswith('topcit'):
        return 'Q03·Q04·Q12, TOPCIT 기반 마일리지 함수'
    if n in ('budget_project', 'budget_item', 'initial_budget', 'expenditure', 'professor', 'expenditure_subject_type'):
        return 'Q08·Q09, 지출 생성·승인·반려 함수'
    if n in ('mileage_application', 'mileage_criteria', 'attachment', 'program', 'program_type'):
        return 'Q05~Q07, 마일리지 생성·승인·반려·취소·회수 함수'
    if n in ('role', 'permission', 'user_role', 'role_permission', 'app_user', 'admin'):
        return 'Q01 조회 조건, fn_assert_admin/permission, 승인 함수'
    if n == 'change_log':
        return '모든 업무 함수의 변경 원장·T11 롤백 검증'
    return 'Q01·Q02, 학생정보 승인·마일리지·소속별 집계의 기준정보'

# One master row per topic. The same observation in N/BL/H is linked, not counted twice.
# ID, aliases, status, severity, target, finding, impact, recommendation, reproduction/evidence
ISSUES = [
('I01','BL01/B01','FAIL','High','public.survey_response/detail','완료 상세를 다른 응답으로 이동할 때 OLD 헤더 검증 누락','완료 응답에 답변 0건을 생성','OLD/NEW 두 헤더 검증 또는 완료 응답의 상세 소유 이동 차단','90_sandbox_regressions.sql B01; schema/07_survey.sql:103'),
('I02','BL02/B02+B09+B10','FAIL','High','public.survey_response','완료 헤더의 조사·학생 변경 및 미완료 복귀 금지 정책 미강제','조사 불일치·타 학생 재귀속·완료 취소가 각각 허용됨','OLD 완료 상태에서 조사·학생·완료 상태의 불변성 강제','90_sandbox_regressions.sql B02/B09/B10; docs/설계보완.md §8; schema/07_survey.sql:146'),
('I03','BL03/B03','FAIL','High','public.survey_question/detail','사용 중인 문항 유형 변경 시 기존 상세 재검증 누락','TEXT 문항에 기존 숫자 응답이 남음','문항 버전 관리 또는 응답 존재 시 유형·척도 변경 제한','90_sandbox_regressions.sql B03; schema/07_survey.sql:20'),
('I04','BL04/B04','FAIL','High','public 조회·함수/PBL3 설치 세션','search_path=pbl3,public이 미션2 이름 해석을 변경','Q01의 student.phone_number 참조 오류 재현','업무 SQL의 public 명시 및 함수 search_path 고정; 빌드 세션 설정 복원','90_sandbox_regressions.sql B04; pbl3/10_pbl3_schema.sql:22'),
('I05','BL05-a/N-08/B05+B07','FAIL','High','pbl3.survey/question/response_detail','복합 소속·문항 유형·완료·척도 필수 검증의 공백','프로그램/조사 관계 반례 각각 1건; SCALE의 NULL 상한 허용은 정적 WARN','회차에서 프로그램 유도 또는 복합 FK, 같은 조사·유형·완료·척도 NOT NULL 검증','90_sandbox_regressions.sql B05/B07; pbl3/10_pbl3_schema.sql:206; 07_survey_scale_readonly.sql'),
('I06','BL05-b/N-08/B06','FAIL','High','pbl3.expenditure','지출의 program_id와 session_id 프로그램 불일치 허용','잘못된 프로그램 비용 귀속 1건 생성','프로그램 유도 또는 (session_id,program_id) 복합 FK','90_sandbox_regressions.sql B06; pbl3/10_pbl3_schema.sql:274'),
('I07','BL05-c/B08','FAIL','Medium','pbl3.mileage_criteria/정보변경 요청','음수 지급 기준 허용; 처리상태·시각 정책도 미흡','participation_mileage=-1 한 건 생성; 처리상태 부분은 정적 위험','0 허용 정책을 정하고 범위 CHECK·처리 메타정보 및 상태 전이 강제','90_sandbox_regressions.sql B08; pbl3/10_pbl3_schema.sql:107,159'),
('I08','BL05-d','WARN','Medium','pbl3.program_participant','출석·신청 시각과 회차 상태의 교차 조건 미강제','역전 시각·미래 출석의 입력 가능성; 현재 D19/D20은 0건','시간·취소·출석 정책 확정 후 제약·전용 입력 경로 추가','pbl3/10_pbl3_schema.sql:189; D19/D20'),
('I09','BL06','WARN','High','사용자 권한/업무 함수','요청자 인자가 실제 로그인 신원과 연결되지 않음; 직접 DML 우회 경계 없음','실자료 도입 시 타인 조회·승인 우회 가능성; 실제 API 미검증','인증 서버·최소 권한 역할·본인 범위와 승인 전용 경로 설계','schema/08_procedures.sql:45,67; tests/T10_access_control.sql'),
('I10','BL07/H-04','WARN','High','정적 학생 활동 화면','관리자 문구만으로 전체 학생 JSON 접근이 제한되지 않음','현재 합성 시연 데이터; 실자료 사용 시 과도한 공개 위험','실자료는 인증 API로 필요한 행만 반환, 화면 입력 이스케이프','docs/tabs/student.js; docs/data/students.json; 04/06 문서'),
('I11','BL08','WARN','Medium','public.topcit_score/change_log','직접 점수 수정의 자동 변경 로그 보장 없음','미래 수정의 before/after 누락 가능성','전용 정정 함수·권한 제한 또는 변경 트리거','schema/04_topcit.sql; queries/Q12_change_log.sql'),
('I12','BL09','WARN','Medium','public.expenditure/initial_budget','지출 취소 함수·예산 변경 전용 이력 경로 미구현','취소·한도 조정 시 원장과 감사 이력 보장 부족','취소·예산 변경의 상태 전이/이력 기능 구현','schema/06_budget.sql; schema/08_procedures.sql:773'),
('I13','BL10','WARN','Medium','public.survey_response','설문 OPEN·모집기간의 입력 정책 미강제','기간 밖 응답의 허용 기준 불명확; 완료 복귀는 I02로 별도 확정','기간 관련 정책을 문서화한 뒤 입력 경로에 적용','schema/07_survey.sql; 04 §3.6'),
('I14','BL11','WARN','Low','Q11/analytics 만족도 집계','respondent_count는 고유 학생 수가 아닌 제출 응답 수','복수 조사 합계의 표시 용어 오해 가능성','제출 건수와 고유 학생 수를 구분 제공','queries/Q11_survey_by_dept_grade.sql; schema/09_analytics.sql'),
('I15','BL12','WARN','Medium','pbl3.mv_candidate/SMS 특징','과거 승인 거부 하나라도 있으면 이후 재동의를 반영하지 않음','거부 후 재동의 시 특징값 오분류 가능성','기준 시각 직전 최신 승인 변경을 시각+ID로 선택','pbl3/12_pbl3_views.sql:72,248'),
('I16','BL13/H-02','WARN','Medium','분석 MV·모델·정적 JSON','원본·캐시·내보내기의 동일 실행 세대 보장 없음','원본 갱신 후 서로 다른 시점 숫자 혼용 가능성','refresh→학습→export의 버전·기준일·실행 ID·해시 연결','pbl3/12,15,16; docs/data/*.json; 04/06 문서'),
('I17','BL14','WARN','High','pbl3.p2_model_run 및 결과표','자기 INSERT ID 대신 전체 MAX(run_id) 조회','동시 학습 시 다른 실행에 결과 귀속 가능성; 동시 실행 미검증','INSERT ... RETURNING run_id 사용','pbl3/p2/participation_model.py:255'),
('I18','BL15','WARN','Medium','pbl3 문항/후보 분석 뷰','CONTENT 문항 1개 가정이 키로 보장되지 않음','복수 CONTENT 허용 시 후보 행 증식 또는 MV UNIQUE 갱신 실패 가능성','복수 문항 사전 집계 또는 명시적 단일 문항 키','pbl3/12_pbl3_views.sql:40; 04 §5'),
('I19','BL16','WARN','Low','pbl3 참여 지표','학기 시작 하드코딩·취소 신청을 포함한 등록 용어','다른 기준일 적용 및 유효 신청 해석에 주의 필요','as_of·학기 기준을 사용하고 신청 경험/유효 신청을 구분','pbl3/12_pbl3_views.sql:240; 04 §5'),
('I20','BL17/N-06','WARN','High','pbl3.generation_meta/pbl3_truth.coef','식별키·최대 1행 제약이 없는 메타정보','다중 행이면 scalar subquery 오류·CROSS JOIN 증식 가능성','singleton PK+CHECK 또는 생성 실행 ID와 명시적 버전 선택','pbl3/10_pbl3_schema.sql:294; NF-D05; 02 N-06'),
('I21','N-01','WARN','Low','public.admin/student','참조용 상수 subtype 판별자 중복','의도적 FK 판별 속성; 현 구조 유지 가능, 무조건 분해 대상 아님','복합 FK의 하위유형 보장을 보존하고 중복 목적 문서화','schema/01_common.sql; schema/03_student.sql; 02 N-01'),
('I22','N-02','WARN','Low','public.professor','교수 소속이 자유 입력 문자열','동일 소속 표기 차이·기준정보 중복 가능성','외부 교수 허용 정책 확인 후 내부/외부 소속 모델 분리 검토','schema/02_master.sql; 02 N-02'),
('I23','N-03','WARN','Medium','public.student','승인 원장 합계를 cumulative_mileage에 중복 캐시','함수 정상 경로는 일치; 직접 변경 시 불일치 가능성','캐시 유지 목적과 쓰기 경로 제한·정기 대조 유지','D01/NF-D07; schema/08_procedures.sql; 02 N-03'),
('I24','N-04','WARN','Medium','public.mileage_application','TOPCIT 원장 학생과 신청 학생의 중복 저장','전용 생성 함수는 검사하나 개별 FK만으로 소유자 동일성 미강제','복합 FK 또는 직접 쓰기 차단으로 소유자 불변식 보존','D02; schema/05_mileage.sql; 02 N-04'),
('I25','N-05','WARN','Low','public/pbl3.survey_question','문항 유형과 고정 척도 상한의 종속 가능성','척도 고정 정책이면 비키 속성 종속; 가변 정책 미확인','척도 버전/정책 확인 후 도메인 또는 문항별 설정으로 명시','NF-D08; 02 N-05'),
('I26','N-07','WARN','Medium','pbl3.program','대표 일자·반복 시리즈 메타정보 중복','회차 변경 시 대표 일자 갱신 이상 가능성; 현 데이터는 일치','대표 일자의 의미 확정 후 뷰 유도 또는 시리즈 기준정보 분리','NF-D09; pbl3/11_pbl3_generate.sql; 02 N-07'),
('I27','N-09','WARN','Medium','pbl3.p2_effect','반복 표시명·계수에서 계산되는 오즈비','버전 스냅샷/정밀도 정책 불명확; 상충은 관측 안 됨','표시명 버전 관리·파생값 뷰 또는 반올림 스냅샷 근거 명시','NF-D04; participation_model.py; 02 N-09'),
('I28','N-10','FAIL','Medium','pbl3.p2_session_factor','(run,session)→predicted_now가 복합 키 일부에 종속','184회차 기준 예측이 요인별 1,288행에 반복','실행-회차 기준표와 요인별 상세로 분해','normalization_dependencies.sql NF-D01; 02 N-10'),
('I29','N-11','FAIL','Medium','pbl3.p2_slot_forecast','slot_date·eligible가 시간대를 포함한 복합 키 일부에 종속','날짜 50그룹·모집단 10그룹이 250행에 반복','실행-회차/요일 기준표와 시간대 예측 상세로 분해','normalization_dependencies.sql NF-D02/D03; 02 N-11'),
('I30','H-01','WARN','Medium','예산 웹 시연·DB 내보내기','budget.js 독립 시연 데이터와 DB 분석 계약·문서의 차이','DB 비용 검증으로 현재 UI 두 교육 수치를 입증할 수 없음','시연과 DB 연결 서비스를 구분하고 실제 소비 경로 문서 정비','docs/tabs/budget.js; pbl3/BUDGET_WEB_README.md; 06 H-01'),
('I31','H-03','WARN','Medium','만족도 분석 재현 경로','provenance 대상 9개 파일이 현재 체크아웃에 없음','역사 커밋 해시는 일치하나 단일 HEAD로 재생성 불완결','분석 패키지 또는 필요한 커밋·복원 경로 명시','frontend_results.json; 06 H-03'),
('I32','H-05','WARN','Low','ERD·설계·현재 문서','설계/구현 문서와 잔액·한도잔여 용어가 혼재','시드 문서는 한도잔여를 잔액으로 표기; 현재 표 목록도 혼동 가능','설계/구현/역사 문서의 버전·유효 경로 및 잔액 정의 표시','docs/kongju_scholaship_ERD.pdf; docs/시드데이터.md; docs/설계보완.md §7; 06 H-05'),
('I33','H-06','WARN','Medium','학생 활동 과거 학기 평균','현재 학년 집단으로 과거 학기를 비교','과거 동일 학년 평균으로 오해할 수 있음','현재 집단 기준 문구 또는 당시 학년 재산정','students JSON/export; 06 H-06'),
('I34','03 모델 도메인','WARN','Medium','pbl3.p2_model_run/effect/session_factor/slot_forecast','성능·확률·인원 범위와 요인 차이식의 DB 제약 부족','D25~D28은 현재 0위반이나 미래 직접 잘못된 값의 저장을 완전히 차단하지 않음','허용 범위·NULL·음수 효과 정책을 확정하고 CHECK 및 입력 회귀 추가','pbl3/15_pbl3_participation.sql; tests/db_integrity/03_business_data_readonly.sql D25~D28'),
('I35','03 감사 원장/04 Q02','WARN','Low','public.change_log 및 이력 조회','다형 대상 참조와 사유 문구에 의존한 이력 연결','원장 보존을 위한 비FK 설계는 가능하나 잘못된 대상·사유 변경 시 연결 누락 위험','감사 대상 코드·논리 연결 키를 명시하고 로그 삽입 경로 제한; 역사 로그 보존','schema/01_common.sql:83; queries/Q02_student_change_history.sql; 04 §7'),
]

FAIL_TABLES = {
    'public.survey_response': 'I01/I02: 완료 응답 불변식 반례',
    'public.survey_response_detail': 'I01/I02/I03: 소유·유형 변경의 반례',
    'public.survey_question': 'I03: 기존 응답과 유형 불일치 반례',
    'pbl3.survey': 'I05: 회차-프로그램 불일치 반례',
    'pbl3.survey_response_detail': 'I05: 다른 조사 문항의 응답 반례',
    'pbl3.expenditure': 'I06: 회차-프로그램 비용 귀속 반례',
    'pbl3.mileage_criteria': 'I07: 음수 지급 기준 반례',
}
WARN_TABLES = {
    'pbl3.generation_meta': 'I20: 식별키·singleton 강제 없음',
    'pbl3_truth.coef': 'I20: 식별키·singleton 강제 없음',
    'pbl3.p2_model_run': 'I17/I34: 실행 귀속 경쟁, 성능 범위 CHECK 부족',
    'pbl3.p2_effect': 'I27/I34: 파생값 정책·계수/오즈비 범위 보장 미흡',
    'pbl3.p2_session_factor': 'I28/I34: 중복 기준 예측, 음수/차이식 CHECK 미강제',
    'pbl3.p2_slot_forecast': 'I29/I34: 중복 날짜·모집단, 예측 범위 CHECK 미강제',
    'pbl3.program_participant': 'I08: 회차와의 시간 논리 미강제',
    'pbl3.student_info_change_request': 'I07: 처리상태·처리시각·처리자 정책 미흡',
    'public.topcit_score': 'I11: 수정 로그 자동 보장 없음',
    'public.student': 'I23: 마일리지 캐시의 직접 쓰기 보호 미흡',
    'public.mileage_application': 'I24: TOPCIT 소유자는 함수에서 검사',
    'public.expenditure': 'I12: 취소·직접 갱신의 한도/이력 정책',
    'public.initial_budget': 'I12: 예산 변경 전용 이력 경로 미흡',
    'public.change_log': 'I35: 다형적 대상 ID는 FK가 없고 실제 원본 존재를 자동 강제하지 않음',
    'pbl3.survey_question': 'I05/I18: 역방향 유형 검증·척도 CHECK의 NULL 허용·CONTENT 문항 키 가정',
    'pbl3.survey_response': 'I05: 완료·동일 조사·출석자 입력 규칙을 DB에서 완전 강제하지 않음',
}
table_status = lambda name: 'FAIL' if name in FAIL_TABLES else 'WARN' if name in WARN_TABLES else 'PASS'

def inventory():
    p = ['# 스키마·전체 테이블 조사', '',
         '**검사일 2026-11-25. 기존 업무 DB는 인증할 수 없어 실제 설치 목록·데이터는 NOT VERIFIED다. 아래 65개는 현재 저장소 정의와, 그 소스를 새 임시 PostgreSQL 클러스터에 재구축하여 조회한 실제 카탈로그의 일치 범위다. 기존 업무 DB에 65개만 존재한다고 주장하지 않는다.**', '',
         '## 1. 범위와 조사 근거', '',
         f'- 기준 소스: 현재 HEAD `089bc9d`; 미션2 비교 기준 `ee8f2ec`. 이력 근거는 [06](06_history_and_service_evidence.md).',
         f'- 재구축 DB: PostgreSQL 16.15, 독립 임시 클러스터, 검증 전용 두 DB. 카탈로그 시각 `{catalog["context"]["inspected_at"]}`.',
         '- 기존 서비스 5432에는 인증 시도만 수행했다. 저장소의 과거 테스트 접속 대상은 미기동 상태였다. 원래 DB에서 스키마/데이터 조회·DDL·DML·테스트·마이그레이션을 실행하지 않았다. 감사 종료 후 새 검증 클러스터는 중지했고 기존 서비스의 접속 응답은 유지됨을 확인했다.',
         '- `01_schema.sql` → `02_seed.sql` → `pbl3/reset_pbl3.sql`은 새로 만든 격리 DB에서만 실행했다. 모델도 격리 DB에서만 실행하여 결과표 4개를 채웠다.',
         '- 자료: README, `schema/01~09`, `seed/`, `queries/Q01~Q12`, `tests/T01~T13`, `migrations/`, `pbl3/`, ERD PDF, `docs/data`와 탭 JS, Git 이력. ERD는 설계 참고이며 실제 DDL 목록과 구분했다.', '',
         '| 스키마 | 일반 테이블 | 일반 뷰 | 역할 |', '|---|---:|---:|---|',
         '| public | 32 | 0 | 미션2 업무 원장·승인·권한 |',
         '| analytics | 0 | 3 | public의 읽기 전용 분석 뷰 |',
         '| pbl3 | 28 | 10 | 미션3 독립 가상 운영·분석 |',
         '| pbl3_truth | 5 | 1 | 가상 생성 정답·잠재변수 |', '',
         '총 **65 일반 테이블, 14 일반 뷰, 2 물리화 뷰, 사용자 정의 함수 31개**. 65표 전체 구조 및 행 수를 수집했고 누락된 소스 정의 표는 없다. 모델 생성 후 0행 표는 없다. 전체 일반표의 가상 행 수 합계는 **45,825**이며 서로 다른 업무 레코드를 합한 참고 수치다.', '',
         '## 2. 확정한 전체 테이블 목록', '',
         '| 테이블 | 용도 | 격리 DB 행 수 | 미션2 대비 | 관련 기능 |', '|---|---|---:|---|---|']
    for t in tables:
        p.append(f'| {code(key(t))} | {PURPOSE[t["name"]]} | {t["rows"]:,} | {"기존·DDL 변경 없음" if t["schema"]=="public" else "미션3 신규"} | {usage(t)} |')
    p += ['', '## 3. 테이블별 전체 컬럼·키·관계·인덱스', '',
          '컬럼의 NN은 NOT NULL이다. 후보키는 선언된 최소 키와 업무 의미를 구분한 정규화 검토의 결과이며, 모든 UNIQUE가 최소 후보키라는 의미는 아니다. 부분 UNIQUE는 해당 상태에만 적용된다. FK 74개는 참조 양쪽의 자료형 OID가 모두 일치하며 ON DELETE/UPDATE는 전부 NO ACTION이다. 부모 이력 보존에는 유리하지만 삭제 절차는 별도 정책이 필요하다.', '',
          '제약 260개 = PK 63 + UNIQUE 19 + FK 74 + CHECK 101 + EXCLUDE 3. NN 353개는 별도 컬럼 속성이다. 인덱스는 일반표 123개, 물리화 뷰 3개. 사용자 트리거 5개, FK 내부 트리거 296개가 모두 O(일반 세션 활성), session_replication_role=origin. 미검증 제약·무효 인덱스·비활성 트리거는 재구축 카탈로그에서 0개다. 운영 설정의 검증 결과가 아니다.', '']
    for t in tables:
        name = key(t); nt = nft[name]
        p += [f'### {name}', '', f'- 역할: {PURPOSE[t["name"]]}. 행 수 **{t["rows"]:,}** (격리 가상 데이터); 원래 DB 행 수 **NOT VERIFIED**.',
              f'- DDL 근거: {link(nt["source"])}. {"미션2부터 유지; 해당 DDL diff 없음." if t["schema"]=="public" else "미션3 신규; 도입 커밋·날짜는 06의 이력표 참조."}',
              f'- 후보키/식별 전략: {nt["candidate_keys"]}.', f'- 사용: {usage(t)}. 현재 저장소에 해당 테이블을 갱신하는 HTTP API는 없음.', '',
              '| 컬럼 | 자료형 | NN | DEFAULT / IDENTITY / 생성식 |', '|---|---|:---:|---|']
        for a in t['columns']:
            default = a['default'] or ''
            if a['identity']: default += ' IDENTITY ' + ('ALWAYS' if a['identity']=='a' else 'BY DEFAULT')
            if a['generated']: default += ' GENERATED ' + a['generated']
            p.append(f'| {code(a["name"])} | {code(a["type"])} | {"Y" if a["notnull"] else "N"} | {code(default) if default else "—"} |')
        p += ['', '주요 제약·관계:', '']
        if not t['constraints']: p += ['- 선언된 PK/UNIQUE/FK/CHECK/EXCLUDE 없음.']
        for c in t['constraints']:
            ref = byoid.get(str(c['ref_oid']))
            tail = f'; 참조 {code(key(ref))}, 자료형 일치={c.get("type_match")}' if ref else ''
            p.append(f'- {code(c["name"])}: {code(c["definition"])}; validated={c["validated"]}{tail}.')
        p += ['', '인덱스:', '']
        p += [f'- {code(i["definition"])}; valid={i["valid"]}, ready={i["ready"]}.' for i in t['indexes']] or ['- 없음.']
        p += ['', '트리거·관련 루틴:', '']
        p += [f'- {code(x["definition"])}; enabled={x["enabled"]}.' for x in t['triggers']] or ['- 사용자 트리거 없음. 관련 업무 함수는 아래 루틴 목록 및 04의 업무 흐름 참조.']
        p += [f'- 내부 FK 트리거 {len(t.get("internal_triggers",[]))}개. 전체 정의는 `evidence/catalog.json`에 수록.', '']
    p += ['## 4. 일반 뷰·물리화 뷰·함수·역할', '', '| 일반 뷰 |', '|---|']
    p += [f'| {code(v["schemaname"]+"."+v["viewname"])} |' for v in catalog['views']]
    p += ['', '| 물리화 뷰 | 행 수 | 용도 |', '|---|---:|---|']
    p += [f'| {code(key(t))} | {t["rows"]:,} | 후보 학생 특징 / 시간대 비교 후보의 저장 스냅샷 |' for t in catalog['tables'] if t['relkind']=='m']
    p += ['', '| 함수 시그니처 | SECURITY DEFINER | 고정 설정 |', '|---|:---:|---|']
    p += [f'| {code(f["schema"]+"."+f["name"]+"("+f["args"]+")")} | {f["security_definer"]} | {esc(f["config"])} |' for f in catalog['functions']]
    p += ['', '최종 카탈로그에는 별도 저장 프로시저(CALL 대상)가 없다. `pbl3/11_pbl3_generate.sql`은 생성 과정에서 `pbl3_truth.sp_generate_participation()`을 임시 생성(402행)·호출(594행)한 뒤 삭제(646행)한다. 업무 승인 루틴은 함수다. 관련 함수 본문은 `schema/08_procedures.sql`, 설문·TOPCIT 트리거는 각 도메인 DDL, PBL3 함수는 12/14/15 SQL에 있다. 이 목록은 확장 모듈 제공 함수를 제외한다.', '',
          '검증 클러스터의 audit_owner는 새 클러스터 소유자이며 운영 역할이 아니다. analytics_reader는 NOLOGIN·NOSUPERUSER·NOBYPASSRLS였다. 실제 운영 로그인 역할·권한·RLS·서버 API는 미검증이다. 카탈로그 역할 목록은 비밀번호나 접속 문자열을 저장하지 않는다.', '',
          '## 5. 미션2 변경 및 미확인 영역', '',
          'public 32표의 컬럼·관계·제약 DDL은 미션2 기준과 동일하다. pbl3 28표와 pbl3_truth 5표가 별도 스키마에 추가됐으며 public→pbl3의 원장 동기화 FK나 서비스는 없다. 같은 이름의 표는 다른 역할/정책을 가진다. 특히 public의 재응답 허용·최신 완료 집계와 pbl3의 학생/조사 UNIQUE는 다르다.', '',
          '현재 적용된 마이그레이션 이력 표는 소스에 없으며 기존 DB의 적용 순서는 확인할 수 없다. ERD의 analytics.model_run/program_forecast/student_recommendation은 설계 제안이고 현재 DDL의 표가 아니다. 다른 이력 가지의 analytics extra5는 현재 HEAD에 포함되지 않으며 기존 DB에 실제 설치돼 있는지는 미검증이다. 없는 dbml과 역사 분석 소스에 대한 경로는 [06](06_history_and_service_evidence.md)에 기록했다.', '',
          '원래 DB에 추가 스키마·사용자 표·수동 DDL·삭제된 표·미검증 FK·비활성 트리거·다른 행 수가 있는지 확인하지 못했다. 접속 정보가 안전하게 제공되면 `run_readonly.py`의 전 스키마 열거를 먼저 실행해 이 65표와 집합 차이를 확인해야 한다. 이 보고서는 그 절차를 완료했다고 표시하지 않는다.', '']
    (OUT/'01_schema_inventory.md').write_text('\n'.join(p), encoding='utf-8')

def integrity():
    counts = collections.Counter(table_status(key(t)) for t in tables)
    p = ['# 제약조건·실제 데이터 무결성 검토', '',
         '**기존 업무 DB: NOT VERIFIED. 이 문서의 실행값은 새 격리 클러스터에 현재 소스를 재구축한 가상 데이터에 한정한다. 현재 설치 DB의 위반 건수는 알 수 없다.**', '',
         '## 1. 실행 방법·분모·판정', '',
         '- 전체 65표의 컬럼, 키, 제약, 인덱스, 사용자/내부 트리거, 행 수를 실제 PostgreSQL 시스템 카탈로그로 조사했다. 65표 합계 45,825행; 격리 모델 결과표도 학습 실행 후 포함했다.',
         '- 읽기 검사는 REPEATABLE READ READ ONLY, search_path=pg_catalog,public, 문장·잠금 시간 제한으로 실행했다. `CHECK`는 식이 FALSE인 행만 위반으로 계산한다. SQL의 NULL 허용은 NOT NULL과 별도 검사한다.',
         '- PK/UNIQUE 검사의 위반 단위는 중복 키 그룹 수, FK/NN/CHECK 및 업무 검사는 위반 행 수다. 총 검사 수는 행 수나 서로 다른 오류 수가 아니다.',
         '- 일반 제약 검사 **613개 PASS, FAIL 0, NOT VERIFIED 0**: NN353 / CHECK101 / FK74 / PK63 / UNIQUE22. FK의 NULL 허용은 MATCH SIMPLE 정책을 따른다. 부분 UNIQUE 3개도 각각의 predicate를 적용했다.',
         '- 사용자 정의 CHECK가 없는 업무 불변식은 일반 검사 통과와 별개다. EXCLUDE 3개의 기존 구간 쌍 검사 E01~E03도 모두 0위반이다. TOPCIT 구간의 오류·경계 입력은 T03, public/PBL3 학기 구간은 91의 X01~X04에서 확인했다. E 검사 3건은 일반 613건과 별도 집계한다.',
         '- 업무 데이터 조회 D01~D30: **30개 실행, 모든 위반 0건**. 기존 T01~T13 전 파일 exit0, 표 형식 PASS154 + NOTICE PASS31, FAIL0. Q01~Q12 12파일 exit0.',
         '- Q05/Q08~Q11 주석의 고정 가상 seed 예상값 A01~A15를 실제 실행값과 비교해 **15 PASS**. 가상 정답 스키마와 학생·프로그램·출석 자료의 생성 범위 검사 G01~G06도 **6 PASS/0위반**이다.',
         '- SCALE 척도의 명시적 NULL·범위 검사 S01/S02: **2 PASS/0위반**. PBL3 CHECK의 UNKNOWN 허용 위험과 현재 정상 데이터는 구분한다.',
         '- 별도 업무 복제 DB의 B01~B10: 기대 차단이 되지 않는 반례 10개를 재현했다. 9개는 잘못된 변경을 각 1건 만들었고 B04는 이름 충돌을 확인했다. 스크립트 exit0은 반례가 예정대로 재현됐다는 뜻이며 업무 제약의 PASS가 아니다. 모든 임시 DML은 ROLLBACK했다.', '',
         '| 범위 | PASS | FAIL | WARN | NOT VERIFIED |', '|---|---:|---:|---:|---:|',
         '| 격리 DB의 선언된 일반 제약 데이터 검사(검사 수) | 613 | 0 | 0 | 0 |',
         '| 격리 업무 데이터 검사(검사 수) | 30 | 0 | 0 | 0 |',
         '| 격리 EXCLUDE 실제 구간 검사(검사 수) | 3 | 0 | 0 | 0 |',
         '| 고정 seed 예상값 비교(검사 수) | 15 | 0 | 0 | 0 |',
         '| 가상 정답 데이터 관계·범위 검사(검사 수) | 6 | 0 | 0 | 0 |',
         '| 설문 척도 NULL·범위 검사(검사 수) | 2 | 0 | 0 | 0 |',
         '| 격리 학기 EXCLUDE 정상·오류 경계(검사 수) | 4 | 0 | 0 | 0 |',
         f'| 격리 구조·추가 업무 강제까지 합친 표별 판정(테이블 수) | {counts["PASS"]} | {counts["FAIL"]} | {counts["WARN"]} | 0 |',
         '| 기존 업무 DB의 실제 설치·저장 데이터(소스 목록 기준 표 수) | 0 | 0 | 0 | 65 |', '',
         '표별 PASS는 현재 선언된 범위와 확인한 업무 조건에 한정하며 모든 미래 업무를 보장하는 인증이 아니다. 별도 고차 정규형 판정과 서비스 인증 미검증은 [02](02_normalization_review.md)·[04](04_business_logic_review.md)를 따른다.', '',
         '## 2. 모든 테이블의 결과', '',
         '| 테이블 | 확인 행 수 | 일반 검사 수 | 위반 | 선언된 범위 | 구조·업무 종합 | 기존 DB |', '|---|---:|---:|---:|---|---|---|']
    for t in tables:
        name=key(t); gs=[g for g in generic if g['table']==name]
        p.append(f'| {code(name)} | {t["rows"]:,} | {len(gs)} | 0 | PASS | {table_status(name)} | NOT VERIFIED |')
    p += ['', '## 3. 테이블별 검사 근거·누락·수정 권고', '']
    for t in tables:
        name=key(t); gs=[g for g in generic if g['table']==name]; kinds=collections.Counter(g['kind'] for g in gs)
        matches=[b for b in business+exclusion+truth+scale if b['target']==name]
        reason=FAIL_TABLES.get(name) or WARN_TABLES.get(name)
        p += [f'### {name}', '',
              f'- 대상 **{t["rows"]:,}행**, 실행한 일반 검사 **{len(gs)}개** ({", ".join(k+" "+str(v) for k,v in sorted(kinds.items())) or "선언 제약 없음"}). 기대 위반 0; 실제 위반 **0**. 검사별 SQL과 결과는 `evidence/generic_results.json` 및 `tests/db_integrity/02_generated_constraints.sql`의 테이블명·제약명으로 찾을 수 있다.',
              f'- 추가 조회: {", ".join(b["id"]+"=0" for b in matches) or "별도 D/E/G/S 검사 없음; 선언 제약과 관련 기존 T/Q의 범위만 확인"}. 각 SQL의 조건과 전체 결과는 다음 절에 수록했다.',
              f'- PK: {"존재·NULL 및 중복 0" if t["primary_key_present"] else "없음; 현재 1행이어도 식별/최대 1행은 보장되지 않음"}. FK 자료형/참조/활성, CHECK validation, 인덱스 validity는 카탈로그로 확인했다. 상세 정의는 [01](01_schema_inventory.md)의 동일 테이블 절.',
              f'- **종합 {table_status(name)}**: {reason or "조사한 키·참조·범위 및 재구축 데이터에서 문제를 발견하지 못함. 이 표의 명시되지 않은 업무 후보키/요구사항은 추가 확인 대상."}',
              f'- 원인·해결: {"관련 I 번호의 최종 등록표 및 04의 재현/개선안을 적용 검토. 이번 감사에서는 수정하지 않음." if reason else "즉시 수정 권고 없음. 현재 키·삭제 정책을 보존하고 향후 입력 경로에 동일 회귀 검사 유지."}',
              '- 기존 업무 DB의 행 수·중복·필수 누락·고아·실제 제약 활성·업무 모순: **NOT VERIFIED**. 격리 DB의 0건을 현재 설치 DB의 0건으로 대체하지 않는다.', '']
    p += ['## 4. 업무 데이터 조회 SQL과 실제 결과', '',
          '실행 파일: [03_business_data_readonly.sql](../../tests/db_integrity/03_business_data_readonly.sql). 아래 행 수는 해당 대상표의 전체 검사 모집단이다. JOIN·조건별 실제 대조 대상은 SQL을 따르므로 모든 행이 모든 조건에 해당하는 것은 아니다. 개인정보 행을 출력하지 않고 오류 개수만 수집했다.', '',
          '| ID | 대상 | 대상표 전체 행 수 | 기대 위반 | 실제 위반 | 판정 |', '|---|---|---:|---:|---:|---|']
    for b in business:
        p.append(f'| {b["id"]} | {code(b["target"])} | {byname[b["target"]]["rows"]:,} | 0 | {b["violations"]} | {"PASS" if b["violations"]==0 else "FAIL"} |')
    p += ['', 'D01 캐시-승인원장, D02 TOPCIT 소유자, D03~D05 처리시각, D06 한도-승인지출, D07 사업기간, D08~D10 public 설문 소속·유형·완료, D11 정정시각, D12 하위유형, D13~D18 PBL3 설문·비용·참가자, D19~D24 회차·시간·정원·마일리지·요청상태·분석후보, D25~D28 모델·예측범위·차이식·현재시간대, D29~D30 singleton 행 수를 검사했다. D29/D30은 초과 행만 세므로 0행 누락은 별도 카탈로그 행 수 1로 확인했다.', '',
          '### 4.1 EXCLUDE 및 가상 정답 관계', '',
          '실행 SQL: [04_exclusion_readonly.sql](../../tests/db_integrity/04_exclusion_readonly.sql), [06_truth_coverage_readonly.sql](../../tests/db_integrity/06_truth_coverage_readonly.sql). E는 서로 겹치는 구간 쌍을 센다. G01은 정답 5,376행이 실제 출석에 속하는지, G02는 참가 이력 6,759행 중 출석자의 정답 누락 여부, G03/G04는 학생 1,596명/프로그램 35개의 잠재변수 누락, G05/G06은 24개 유형·학년 조합과 6유형×4학년 전체 조합을 대조한다.', '',
          '| ID | 대상 | 기대 위반 | 실제 위반 | 판정 |', '|---|---|---:|---:|---|']
    p += [f'| {r["id"]} | {code(r["target"])} | 0 | {r["violations"]} | PASS |' for r in exclusion+truth]
    p += ['', '가상 `true_content` 등은 연속 잠재값이며 응답 생성 시 1~5로 잘라 변환한다. 따라서 정답 표 자체의 값에 설문 척도 1~5를 강제하는 검사는 **N/A**다. 이 설계를 이유 없이 점수 범위 위반으로 오판하지 않았다.', '',
          '[07_survey_scale_readonly.sql](../../tests/db_integrity/07_survey_scale_readonly.sql)의 S01/S02는 각각 public 문항 24행/SCALE18개, PBL3 문항 1,074행/SCALE895개의 척도 NULL·5점 이탈을 확인했다. 결과는 각각 0위반이다. public CHECK는 명시적 IS NOT NULL을 포함하지만 PBL3 CHECK는 SCALE+NULL을 UNKNOWN으로 허용할 수 있다. 해당 잘못된 입력의 DML 반례는 실행하지 않아 구조 WARN으로 구분하며 I05에 포함했다.', '',
          '[91_sandbox_exclusion_boundaries.sql](../../tests/db_integrity/91_sandbox_exclusion_boundaries.sql)의 X01~X04는 별도 격리 업무 DB에서만 실행했다. 두 스키마 모두 종료일을 공유하는 새 구간은 exclusion_violation으로 거절하고 다음날 시작 구간은 허용했다. 결과 4 PASS, 마지막 ROLLBACK. 근거는 evidence/exclusion_boundary_results.json이다. 이 파일도 이름 guard만으로 일반 DB의 안전성을 증명하지 않으므로 새 클러스터에서만 실행한다.', '',
          '### 4.2 예상값·실제값 비교', '',
          '실행 SQL: [05_seed_expected_readonly.sql](../../tests/db_integrity/05_seed_expected_readonly.sql). 예상값은 Q05/Q08/Q09/Q10/Q11의 초기 seed 주석에서 가져왔다. 최신 응답은 원래 Q의 DISTINCT ON 대신 더 최신 완료 행의 부재로 선택해 대조했다. 이 상수들은 새로 재구축한 seed의 회귀 기준이며 다른 업무 데이터가 이 숫자와 다르다는 이유로 오류라고 판정해서는 안 된다.', '',
          '| ID | 지표 | 예상 | 실제 | 판정 |', '|---|---|---:|---:|---|']
    p += [f'| {r["id"]} | {r["metric"]} | {r["expected"]} | {r["actual"]} | {r["status"]} |' for r in expected]
    p += ['', '`docs/시드데이터.md`의 잔액 1,110,250,000원은 한도잔여를 가리킨다. 최초예산 기준 잔액은 1,203,250,000원이다. Q08/설계보완 문서와 실제 데이터는 후자를 잔액으로 사용하며, 문서 혼용은 I32에 기록했다.', '',
          '| 기존 조회 파일 | 각 SELECT 결과 행 수 | 종료 코드 |', '|---|---|---:|']
    p += [f'| {Path(r["file"].replace(chr(92),"/")).name} | {", ".join(map(str,r["result_rows"]))} | {r["exit"]} |' for r in load('legacy_queries.json')]
    p += ['', '위 Q 파일은 기본 매개변수로 읽기 전용 실행했다. 행 수에는 소계·전체행이 포함될 수 있어 원장 행 수와 같아야 하는 값이 아니다. 실행 성공은 모든 예상값 비교를 대신하지 않으며, 이 감사의 수치 비교 범위는 A01~A15·D 검사·기존 T의 assertion으로 명시했다.', '',
          '## 5. 실제 반례와 정규화 의존성 관측', '',
          '[90_sandbox_regressions.sql](../../tests/db_integrity/90_sandbox_regressions.sql)은 테스트 DB 이름을 검사한다. B01~03/B09~10은 public 설문의 수정 경로, B04는 search_path, B05~08은 신규 PBL3의 복합 관계·범위 공백이다. `evidence/business_results.json`에 실제 실행 결과를 보존했다. 전체 SQL·기대/실제·문제 위치·해결은 [04 §4](04_business_logic_review.md)에 있다. 원래 DB 위반 수는 null/미검증이다.', '',
          '정규화 조회는 `normalization_dependencies.sql`, `evidence/normalization_data_results.json`으로 재현 가능하다. 요인 1,288행에서 기준 예측 184그룹 반복, 시간대 250행에서 날짜 50그룹·모집단 10그룹 반복을 확인했다. 모든 상충 개수는 0이지만 소스의 FD가 확정한 2NF 위반 2표를 PASS로 바꾸지 않았다.', '',
          '## 6. 자동 강제와 애플리케이션/함수 검사', '',
          '| 규칙 | DB 선언/트리거 | 함수·분석 경로에 한정 | 한계 |', '|---|---|---|---|',
          '| 로그인·학번·회차·활성 마일리지 신청 중복 | PK/UQ/부분 UNIQUE | 사용자 입력 전처리 | 인증된 요청자 연결은 없음 |',
          '| 승인·원장·캐시·로그 원자성 | PK/FK/도메인 CHECK/변경로그 변경금지 | 승인 함수의 잠금·상태검사·로그 | 직접 DML 차단 경계 별도 필요 |',
          '| public 설문 소속·유형·완료 | 입력/완료 트리거 | 최신 완료 응답 선택 뷰 | 역방향 수정 B01~03/B09~10 미차단 |',
          '| pbl3 복합 소속·음수 마일리지 | 개별 FK·일부 CHECK | 생성기 정상 입력에 의존 | B05~08 재현 |',
          '| 예산 한도 초과 | 단일 행 금액 범위 | 승인 함수에서 잠금 후 합계 | 직접 상태·한도 수정 시 우회 가능 |',
          '| 모델 확률·성능·차이식 | 주로 PK/FK/NN | Python 계산·D25~28 감사 | 미래 직접 잘못된 값의 저장을 완전히 차단하지 않음 |', '',
          '## 7. 미검증과 재실행 조건', '',
          '기존 DB 접속, 스키마 적용 drift, 실제 개인정보 데이터, 삭제 후 이력 요구 적합성, 실제 로그인 역할·API 인증, 파일 저장소, 다중 세션 경쟁/장애 복구, 기존 DB와 게시 JSON의 동시점 비교는 미검증이다. 샌드박스에서의 경계값 테스트는 T01~13, B01~10, X01~X04에 한정되며 모든 조합/동시성/장애를 전수 실행하지 않았다.', '',
          '실제 DB에서는 카탈로그·SELECT만 먼저 실행한다. DML을 포함하는 기존 T파일·90파일·reset·seed는 실행하지 않는다. 재현 순서와 환경 분리는 [tests/db_integrity/README.md](../../tests/db_integrity/README.md) 참조. PostgreSQL CHECK의 NULL 허용과 행간 조건의 한계는 [PostgreSQL 16 제약 문서](https://www.postgresql.org/docs/16/ddl-constraints.html)에 근거했다.', '']
    (OUT/'03_integrity_review.md').write_text('\n'.join(p), encoding='utf-8')

def summary():
    tc=collections.Counter(table_status(key(t)) for t in tables)
    severity=collections.Counter(i[3] for i in ISSUES)
    status=collections.Counter(i[2] for i in ISSUES)
    p=['# 데이터베이스 정규화·무결성 종합 보고서', '',
       '**종합 판정: FAIL — 재구축한 현재 코드에서 업무 제약 반례와 2NF 위반이 확인됐다. 기존 업무 DB의 현재 안정성은 NOT VERIFIED다. 기존 DB 인증이 없어 이 보고서는 운영 데이터 전수검증 완료를 의미하지 않는다.**', '',
       '검사일 2026-11-25. 기존 스키마·데이터·서비스 코드는 변경하지 않았다. 실행을 수반한 쓰기는 새 임시 PostgreSQL 클러스터의 검증 전용 DB에 한정했다. 원래 DB에는 조회도 성공하지 못했으며 마이그레이션을 적용하지 않았다.', '',
       '## A. 전체 검사 요약', '',
       '| 구분 | 결과·분모 |', '|---|---|',
       '| 현재 소스의 전체 테이블 | **65** = public32 + pbl3 28 + pbl3_truth5 |',
       '| 실제 기존 DB 전체 테이블 | **NOT VERIFIED / 총수 미확정**. 소스 외 표 설치 여부도 미검증 |',
       '| 구조·정규화 검토 완료 | **65/65** (고차 종속은 근거 부족을 별도 표시) |',
       '| 실제 SQL 검사 완료 | **격리 재구축 65/65**, 기존 DB **0/65** |',
       '| 정규화 최종 표별 판정 | **PASS3 / FAIL2 / WARN13 / NOT VERIFIED47** |',
       f'| 무결성 표별 종합(격리 구조·추가 업무 강제 포함) | **PASS{tc["PASS"]} / FAIL{tc["FAIL"]} / WARN{tc["WARN"]} / NOT VERIFIED0** |',
       '| 기존 DB 무결성 표별 판정 | PASS0 / FAIL0 / WARN0 / **NOT VERIFIED65**; 소스 외 표는 총수도 미확정 |',
       '| 현재 가상 데이터 | 65표 **45,825행**, 일반 제약 **613 PASS/0위반**, 업무조회 **30 PASS/0위반** |',
       '| 추가 읽기 검사 | EXCLUDE 구간 **3 PASS**, 고정 seed 예상값 **15 PASS**, 가상 정답 관계 **6 PASS** |',
       '| 설문 척도 확인 | public/PBL3 SCALE 척도 NULL·범위 **2 PASS**; PBL3의 향후 NULL 차단은 구조 WARN |',
       '| 기존 회귀 테스트 | T01~T13 **13파일 exit0**, 표 형식 PASS154 + NOTICE PASS31, FAIL0 |',
       '| 기존 조회 | Q01~Q12 **12파일 exit0**, public을 우선한 읽기 전용 실행 |',
       '| 추가 오류 사례 | **B01~B10 10반례 재현**: 잘못된 변경 9개 각 1건 + search_path 충돌 1. 모두 격리/롤백 |',
       '| 추가 정상·오류 경계 | public/PBL3 학기 EXCLUDE **4 PASS**; 겹치는 종료일 거절·다음날 시작 허용 |',
       '| 정적 웹 산출물 | **12 PASS / 0위반**; 현재 DB와 동시점 대조는 아님 |',
       f'| 총 지적·설계 주의사항 | **{len(ISSUES)}개** = FAIL{status["FAIL"]} + WARN{status["WARN"]}; 중복 주제 BL/N/H 통합 |',
       f'| 심각도 | Critical0 / **High{severity["High"]} / Medium{severity["Medium"]} / Low{severity["Low"]}** |',
       '| 미검증 항목 | **8개 작업군 U01~U08**; 정규화 최종 NV47표와 기존DB NV65표는 다른 축이며 합산하지 않음 |', '',
       '정규화 FAIL 2표는 현재 데이터가 서로 모순된다는 뜻이 아니라, 생산 코드로 확인한 부분 함수 종속을 한 복합 키 표에 저장한 설계 위반이다. 반례 10개도 기존 DB 손상 개수가 아니다. PASS는 해당 증거의 범위에 한정한다. WARN에는 즉시 제거할 오류 외에 의도적 캐시·스냅샷의 관리 주의도 포함한다. NOT VERIFIED는 오류로 단정하지도 통과 처리하지도 않았다.', '',
       '## B. 문제가 발견되지 않은 부분', '',
       '- **개체·참조·도메인 데이터**: 65표 전체에서 353 NN, 101 CHECK, 74 FK, 63 PK, 22 UNIQUE/부분 UNIQUE 조회를 실행해 위반 0건. 3개 EXCLUDE의 기존 구간도 중첩 0쌍이었다. FK 자료형 74쌍 일치, 제약 validated=true, 인덱스 valid/ready=true, 사용자 5개/내부 296개 트리거의 일반 활성 확인. PK 없는 두 singleton 표는 별도 WARN이다.',
       '- **public 승인 함수 경로**: 학생정보 요청/반려/승인, 마일리지 승인/반려/취소/회수, 예산 한도·지출 승인/반려의 상태·잠금·로그 원자성을 코드 및 T05~08/T11로 확인했다. 로그 실패 시 전체 실패 사례도 기존 테스트에서 실행했다. 다중 세션 부하는 미실행이다.',
       '- **원장-집계 대조**: 학생32명의 캐시-승인원장, TOPCIT 소유자, 사업·항목14개의 승인 지출 한도, public/PBL3 설문 소속·유형·완료 및 모델 범위 등 D01~D30 모두0위반. 승인 금액 스냅샷은 신청 이후 기준표 변경과 같아야 하는 값으로 오판하지 않았다.',
       '- **조회 의미·예상값 비교**: Q05의 0점 학생 유지·COALESCE, Q07의 파일 lateral 집계, Q08/Q09의 승인 지출 집계, Q10/Q11의 최신 완료 응답·가중 집계를 확인했다. 고정 seed의 승인 마일리지 2,825점, 승인 지출 106,750,000원, 최초예산 기준 잔액 1,203,250,000원, 최신 완료 응답 128건·점수 응답 384건·평균 2.99점 등 15개 예상값이 일치했다. public의 재응답은 허용 정책이므로 일괄 중복 오류로 처리하지 않았다.',
       '- **현재 미션3 분석 실행**: 격리 DB에서 모델을 실제 학습해 run1/effect17/factor1288/forecast250을 생성했고 AUC0.873/회차 MAE13.2를 기록했다. 해당 실행은 저장 파이프라인이 동작함을 보여주며 다른 데이터에서의 모델 성능을 보증하지 않는다.',
       '- **정적 웹 데이터 내부 정합성**: 학생 1,596명 합계·학기 참조·그룹 평균·순위, 일정 10회차×25시간대, 만족도 35프로그램·3,660응답 및 역사 커밋의 11개 출처 해시를 확인했다. 가상 정답 5,376행과 출석의 연결 등 6개 생성 관계 검사도 0위반이다. 예산 화면은 독립 시연값이며 DB 결과로 혼동하지 않았다.', '',
       '## C. 문제가 발생한 부분', '',
       '아래는 중복을 통합한 등록표다. BL/N/H 번호의 같은 주제는 한 번만 센다. I20은 두 무키 singleton을 합쳐 정규화 N-06의 High를 적용했기 때문에 04 단독 집계와 심각도 분포가 다르다. I21 등 의도적 중복은 제거 명령이 아니라 유지 근거·관리 필요의 WARN이다.', '',
       '| 번호(원문 ID) | 테이블/기능·문제 유형 | 판정 | 심각도 | 실제 영향 | 권장 조치 |', '|---|---|---|---|---|---|']
    for i in ISSUES:
        ident,alias,st,sev,target,title,impact,fix,proof=i
        p.append(f'| {ident} ({alias}) | {target}: {title} | {st} | {sev} | {impact} | {fix} |')
    p += ['', '### 재현 방법·관련 위치', '',
          '쓰기 재현은 새 격리 클러스터의 swknu_audit_business에만 허용한다. `psql -X ... -d swknu_audit_business -f tests/db_integrity/90_sandbox_regressions.sql`에서 B01~B10 기대 반례가 모두 재현됐고 각 블록은 ROLLBACK했다. 실제 SQL과 각 기대/실제값은 04와 evidence/business_results.json을 참조한다. 나머지는 정적 소스 검토 또는 읽기 조회 근거이며 실행된 반례로 과장하지 않는다.', '']
    p += [f'- **{i[0]}**: {i[8]}.' for i in ISSUES]
    p += ['', '## D. 정규화 개선 필요 사항', '',
          '| 대상 | 현재 → 권장 구조 | 판단·영향 |', '|---|---|---|',
          '| p2_session_factor | `(run,session,factor,predicted_now,...)` → `run_session_baseline(run,session,predicted_now)` + `session_factor(run,session,factor,...)` | 2NF FAIL. 184그룹이 7요인에 반복. 모델 INSERT·분석 export는 새 조인에 맞춰 변경 필요. 기존 JSON 계약은 뷰로 보존 가능 |',
          '| p2_slot_forecast | `(run,session,weekday,time,slot_date,eligible,...)` → `run_session_population(run,session,eligible)` + `run_session_day(run,session,weekday,slot_date)` + 시간대별 forecast 상세 | 2NF FAIL. 날짜·모집단의 부분 종속. 예측 스냅샷은 run_id에 귀속해 보존. 일정·회차 비교 export에 영향 |',
          '| generation_meta/coef | 무키 행 → `singleton_id CHECK(id=1) PK` 또는 `generation_run`별 키·명시적 최신 선택 | WARN. 빈 표/복수 행 및 학생 기준일 해석을 함께 해결. 가상 생성·MV·모델에 영향 |',
          '| pbl3.expenditure / survey | 회차와 프로그램을 별도 저장 → 프로그램 유도 또는 일관성 복합 FK | 현재 소속 반례는 FAIL. survey는 session_id 후보키가 있어 중복 program 자체를 무조건 3NF 위반으로 보지 않음 |',
          '| 학생 캐시·지급액·응답 당시 소속·모델 계수 | 캐시는 승인 원장 대조/쓰기 제한, 승인·소속·실행값은 역사 스냅샷으로 유지 | 의도적 반정규화와 역사 보존을 구분. 일괄 삭제·현재 기준표 값으로 덮어쓰기 금지 |', '',
          '정규화 65표별 후보키·FD·1NF~5NF 결과와 분해 전후 전체 구조는 [02](02_normalization_review.md)에 있다. 4NF/5NF에는 독립 MVD/JD의 완전한 업무 규칙이 필요하므로 근거 없는 PASS를 주지 않았다.', '',
          '## E. 미검증 사항', '',
          '| ID | 미검증 범위 | 사유 | 필요한 조건 |', '|---|---|---|---|',
          '| U01 | 기존 DB 전체 스키마·표·컬럼·적용 drift·트리거/인덱스 활성 | 실제 업무 DB 인증 불가; 실제 표 총수 미확정 | 비밀 노출 없는 읽기 전용 접속 설정; 카탈로그 전수 열거 |',
          '| U02 | 기존 DB 65표 및 추가표의 실제 행·중복·고아·범위·캐시/집계 | 현재 데이터 조회 불가 | 같은 스냅샷의 읽기 SELECT 실행 |',
          '| U03 | 대부분 표의 미명세 4NF/5NF·일부 후보키/척도/시점 정책 | 독립 MVD/JD·업무 규칙 부족 | 담당자 요구사항 확인·후보키/종속성 명세 |',
          '| U04 | 실제 로그인·학생 본인/관리자 API 인가·운영 권한 | 현재 체크아웃에 인증 백엔드 없음 | 배포 서버·검증 계정·API 테스트 환경 |',
          '| U05 | 다중 세션 경쟁·데드락·재시도·모델 실행 ID 경쟁 | 단일 세션 회귀만 수행 | 격리 다중 세션 테스트·동시성 일정 |',
          '| U06 | 증빙 실파일 존재·다운로드 권한·외부 지출 연계 | 저장소에는 메타정보뿐 | 테스트 파일 저장소/외부 시스템 계약 |',
          '| U07 | 게시 JSON과 기존 DB의 동시점 일치·현재 소스 단독 재생성 | 독립 시연·역사 소스 누락·실제 DB 미접속 | 출처 버전/실행 ID/원본 스냅샷·분석 패키지 |',
          '| U08 | 모든 오류/삭제/장애 조합 및 실제 서비스 UI·브라우저 접근 검증 | 현재 감사는 SQL/코드/정적 산출물 범위; 원래 서비스 시험 미실행 | 격리 서비스 환경·추가 경계값·삭제 정책·장애 복구 시나리오 |', '',
          '## F. 미션2 대비 변경 및 영향', '',
          '- **유지**: 미션2 기준 ee8f2ec 대비 public 32표의 schema/seed/queries/migrations 변경 없음. T09는 별도 학과 fixture NAT→DAI 수정. 기존 테스트가 재구축 환경에서 모두 실행됐다.',
          '- **추가**: pbl3 28표와 pbl3_truth 5표, 분석 뷰·MV·Python 모델 결과와 정적 JSON 서비스가 추가됐다. public의 업무 원장과 분리된 합성 세계이며 동기화 서비스가 아니다.',
          '- **정규화 영향**: 모델 결과 2표의 부분 종속이 새로 존재하고, 대표일·회차/프로그램·표시명/파생값·무키 메타정보의 관리 위험이 추가됐다. 기존 public 설계의 캐시/스냅샷도 다시 검사했다.',
          '- **무결성 영향**: 새 스키마는 public의 강한 설문·승인 트리거를 그대로 갖지 않는다. 정상 생성 자료에서는 위반 0이지만 잘못된 입력을 허용한다. public에 새 FK가 붙은 것은 아니므로 pbl3 추가가 public 행을 직접 변경하는 구조는 아니다.',
          '- **기존 SQL 영향**: 독립 schema라도 같은 세션의 search_path가 바뀌면 기존 무수식별자 쿼리가 충돌한다(B04 재현). Q01~12의 정상 실행은 public 경로가 고정된 조건이다. 다른 이력 가지의 추가 analytics 표와 ERD 제안은 현재 구현 수 65에 포함하지 않았다.',
          '- **서비스 영향**: 학생·일정·만족도는 내보낸 스냅샷이며 현재 예산 탭은 JS 자체 시연이다. UI 검증과 업무 원장 검증의 범위가 다르며 신규 표에 기존 제약이 자동 적용되지는 않는다.', '',
          '## G. 개선 우선순위', '',
          '1. **기존 DB 확인부터 완료**: 안전한 읽기 전용 접속으로 U01/U02를 실행하고 추가 표·적용 버전·현재 위반을 확정한다. 현 보고서만으로 운영 데이터의 정상 여부를 판정할 수 없다.',
          '2. **확정 업무 반례 차단**: I01~I07의 설문 역방향 검증·복합 소속·음수 기준과 search_path를 수정 검토한다. survey/question/response/detail, pbl3.expenditure, 마일리지와 Q01~12·만족도·비용 export가 영향받는다.',
          '3. **실자료 공개·동시 실행 경계 보완**: I09/I10의 인증·역할·필요 행 반환, I17의 RETURNING을 적용 검토한다. 학생 활동 API와 승인 함수 호출자, 모델 결과 전체에 영향이 있다. 실제 침해나 동시 실행 손상을 확인한 결과는 아니다.',
          '4. **키·정규화·갱신 이력 보완**: I20/I28/I29와 TOPCIT 정정·예산 변경/취소(I11/I12)를 검토한다. 기존 기록을 보존하는 마이그레이션 계획·호환 뷰·전후 집계 대조를 먼저 설계한다.',
          '5. **분석 계약·재현성 정비**: SMS 최신 승인/학기 기준·캐시 세대·집계 용어·분석 소스 경로·예산 시연 문서를 정비한다. 모델/JSON의 버전과 기준일을 연결하고 12개 정적 검사를 유지한다.', '',
          '이 감사에서는 위 권고안을 적용하지 않았다. 원본 파일·스키마·데이터를 보존했고 새 보고서·검증 SQL/실행 도구·비식별 집계 증거만 추가했다. 임시 검증 클러스터는 정상 중지했으며 기존 PostgreSQL의 접속 응답은 유지됐다. 기존 추적 파일의 git diff는 비어 있고 이번 결과물은 두 새 디렉터리의 미추적 파일로 남겼다.', '',
          '## 결과물과 재현', '',
          '- [01 전체 스키마·테이블 목록](01_schema_inventory.md)',
          '- [02 정규화 전체 검토](02_normalization_review.md)',
          '- [03 테이블별 무결성 결과](03_integrity_review.md)',
          '- [04 업무·트랜잭션·기존SQL](04_business_logic_review.md)',
          '- [06 Git이력·정적서비스 증거](06_history_and_service_evidence.md)',
          '- [검증 실행 안내 및 SQL](../../tests/db_integrity/README.md) / [수집된 집계 증거](evidence/)', '',
          '- [실행·범위·종료 및 파일 해시 기록](evidence/execution_manifest.json)', '',
          '방법 참고: [PostgreSQL16 제약](https://www.postgresql.org/docs/16/ddl-constraints.html), [schema/search_path](https://www.postgresql.org/docs/16/ddl-schemas.html), [INSERT RETURNING](https://www.postgresql.org/docs/16/sql-insert.html), [명시적 잠금](https://www.postgresql.org/docs/16/explicit-locking.html).', '']
    (OUT/'05_final_summary.md').write_text('\n'.join(p), encoding='utf-8')
    (E/'master_findings.json').write_text(json.dumps({'scope':'source-and-disposable-reconstruction; original database not accessed','counts':{'findings':len(ISSUES),'by_status':dict(status),'by_severity':dict(severity),'table_integrity':dict(tc)},'issues':[dict(zip(['id','aliases','status','severity','target','finding','impact','recommendation','evidence'],i)) for i in ISSUES]},ensure_ascii=False,indent=2),encoding='utf-8')

if __name__=='__main__':
    assert len(tables)==65 and len(nft)==65 and len(generic)==613
    assert all(g['status']=='PASS' for g in generic)
    assert len(business)==30 and all(b['violations']==0 for b in business)
    assert len(exclusion)==3 and len(truth)==6 and all(x['violations']==0 for x in exclusion+truth)
    assert len(scale)==2 and all(x['violations']==0 for x in scale)
    assert len(expected)==15 and all(x['status']=='PASS' for x in expected)
    assert len(set(i[0] for i in ISSUES))==35
    inventory(); integrity(); summary()
    print('Rendered 01/03/05 and master_findings from saved aggregate evidence; no database connection.')
