# 시스템 종합 검증 및 안정성 강화

초기 강화의 비교 기준은 main `42253a2989e3ac3db766bef1dd4af83065186c82`다.
이후 웹 작업 브랜치 `feat/pbl4-web`의 `722d33e87b01cd3c84dc951a86e2a5f27771a10c`를 병합했다.
기존 `test/intergrtity-security` 작업 폴더의 미커밋 파일을 보존하고,
형제 폴더 `sql-swknudb-project-hardening`에 `test/system-hardening` worktree를 만들었다.
별도로 초기화한 PostgreSQL 16 클러스터(127.0.0.1:55439)의 새 `hardening_*` DB에서 검증했다.
main push·자동 merge·배포는 수행하지 않았다.

실행 결과는 [수정 전 JSON](../verification/baseline/results.json),
[수정 후 JSON](../verification/after/results.json), [실측 보고서](../verification/report/index.html)에 보존한다.
차트는 발표용 PNG·SVG와 [PDF](../verification/report/presentation.pdf), 검증·성능 CSV로 자동 생성한다.
저장소 시드는 **합성 데이터**이고, 성공/실패·집계·시간·모델 지표는 **실제 실행**에서 얻었다.

최종 결과는 기존 SQL 186개, 종합 검증 534개, JavaScript 계약 18개, 브라우저 6개 모두 통과다.
범위가 겹치는 검증을 합산하여 하나의 테스트 개수로 제시하지 않는다.
공통 검증 483개는 수정 전 390 통과/93 실패에서 수정 후 실패 0으로 바뀌었다.
재참여 SQL은 원본의 5초 제한 초과에서 수정 후 5회 중앙값 약 0.562초로 줄었다.
참여 모델은 AUC 0.873, 회차별 MAE 13.29명이며, 입력 정렬을 고정한 반복 학습에서 지표·계수·전체 예측이 일치했다.

독립 UTC DB에서도 public 테이블 없이 pbl3 생성에 성공했고 223,257개 후보 특성의 전체 해시가 같았다.
fsync/synchronous_commit/full_page_writes를 켠 테스트 DB의 정상 재시작 후 커밋과 업무 테이블 66개의 행 해시도 유지됐다.
별도 복제 DB에 잘못된 기존 데이터를 주입했을 때 마이그레이션이 23514로 거부되고 앞선 함수 DDL까지 복원됐다.
증거는 `verification/standalone.json`, `durability.json`, `migration/rejection.json`에 보존한다.

## 최신 웹 기능 병합

공유 PBL3 파일 10개의 웹 브랜치 변경은 주석뿐이므로 기존 hardening 버전을 유지했다.
웹·PBL4·Render 설정을 추가하고 중복·장문 주석을 정리했다.
웹 시드와 설문 제출은 미완료 응답 → 상세 입력 → 완료 순서로 변경했다.
PBL4 초기화는 단일 트랜잭션에서 추적된 웹 응답만 삭제하며, 소유자가 잠시 중지한 완료 보호 트리거는 원래 상태로 복구한다.
정원 테스트는 과거 회차의 정원을 줄이는 대신 예정 회차를 채워 초과 신청을 검사한다.

병합 후 기존 SQL 186개, 종합 검증 534개, 정적 JavaScript 검사 18개, PBL4 SQL 검사 18개,
웹 통합 검사 65개, 정적 화면 브라우저 검사 6개가 통과했다.
웹 통합 검사는 psycopg2·psql 경로의 실제 로그인·화면·CSRF·권한과 초기화 실패 시 데이터·트리거 복구를 확인한다.
결과는 [병합 검증 요약](../verification/merge-web.json)에 기록했다.
기존 `verification/baseline`·`after`·`report`는 초기 강화 당시의 기록이다.

## 재현

```powershell
pip install -r analysis/requirements.txt -r web/requirements.txt
$env:HARDENING_ADMIN_DSN = 'host=127.0.0.1 port=55439 user=postgres dbname=postgres'
python tests/hardening/verify.py --out verification/after
python analysis/plot_analytics.py --current verification/after --baseline verification/baseline --out verification/report
```

전용 테스트 클러스터의 로컬 인증을 사용한다. 테스트는 새 DB와 임시 LOGIN 역할을 만들고,
역할별 접근 제어는 실제 별도 연결로 검증한다. 테스트 역할과 신원 연결은 실행 후 제거한다.
기존 DB를 초기화하거나 업무 연결의 자격 증명을 보고서에 기록하지 않는다.
CI의 PostgreSQL 서비스에서도 같은 절차를 실행하고 증거 파일을 artifact로 남긴다.

Windows의 새 clone에서 독립 테스트 클러스터를 준비하는 예시는 다음과 같다.
기존 PostgreSQL 서비스와 다른 새 데이터 경로·포트를 사용한다. trust 인증은 이 루프백 테스트 클러스터용이다.

```powershell
New-Item -ItemType Directory -Force .local | Out-Null
initdb -D .local/hardening-pgdata -U postgres --auth=trust --encoding=UTF8 --locale=C
pg_ctl -D .local/hardening-pgdata -l .local/hardening-postgres.log -o '-p 55439 -h 127.0.0.1' -w start
# 위 HARDENING_ADMIN_DSN으로 검증 후 종료
pg_ctl -D .local/hardening-pgdata -w stop -m fast
```

`tests/hardening/verify.py`는 초기화, 기존 SQL 테스트, Q01~Q12, D1~D4,
스키마 간 독립성, 두 모델, JSON export, JavaScript 검증, 카탈로그·오류 입력·업무 규칙·실제 동시성을 실행한다.
원래 테스트가 FAIL을 출력하고도 종료 코드 0을 반환할 수 있던 문제도 수정했다.
의도적으로 실패하는 테스트를 넣어 실제 비정상 종료까지 확인한다.

## 확인한 문제와 수정

| 영역 | 원본에서 재현한 문제 | 적용한 보호·검증 |
|---|---|---|
| 개체·도메인 | 메타/정답 계수 테이블 PK 누락, 필수 문자열 공백, 척도 NULL 우회, 음수 pbl3 마일리지 | singleton PK, 문자열 CHECK, 척도 명시적 NOT NULL 조건, 기존 비음수 정책 |
| 참조 | survey/expenditure의 program과 session이 서로 다른 프로그램을 가리킬 수 있음 | (session_id, program_id) 복합 FK, TOPCIT 점수·신청 학생 복합 FK |
| 설문 | 완료를 미완료로 되돌리기, 소속 변경, 문항의 조사 변경, pbl3 완료 상세 삭제 | 완료 헤더/상세 불변, 문항 집합 보호, 헤더 잠금, pbl3 척도 완료 검사 |
| 신청 | 정원 초과·예정 회차·학적/입학 기간·신청/출석 시각을 SQL로 우회 | 회차 행 버전 갱신과 정원 검사, 기존 생성기/검증기의 업무 정책 적용 |
| 예산 | REPEATABLE READ에서 두 60원 승인이 100원 한도를 초과 | 예산 행 잠금과 버전 갱신. 오래된 트랜잭션은 40001로 재시도 요구 |
| 접근 | T10은 WHERE 조건만 검증, 입력 처리자 ID와 인증 신원이 연결되지 않음 | SESSION_USER 연결, RLS, 함수 실행 허용 목록, 직접 DML 회수 |
| 개인정보 | 분석 뷰에 원본 학번 노출 | 뷰 인터페이스는 유지하고 analytics_reader에는 식별자 제외 컬럼만 GRANT |
| 분석 입력 | 다음 회차 시작 후 제출된 이전 설문 307건을 특성에 사용할 수 있음 | 시작 시각 이전 제출만 포함, 학생별 CONTENT 선집계, 한국 시간 경계 |
| 분석 실행 | 재참여 집계의 전체 후보 반복 탐색으로 시간 제한 초과 | NOT MATERIALIZED로 학생 인덱스 활용, 실제 시간·쿼리 결과 재측정 |
| 웹 | 학생 검색값이 HTML로 삽입됨 | HTML escape, 실제 폼 이벤트와 브라우저에서 악성 입력 회귀 검증 |
| 재현성 | 분석 코드 누락, 예산 화면의 내장 예시와 DB export 설명 혼동 | 기록된 커밋에서 필요한 모듈 복구, 실제 데이터 출처를 문서에 구분 |

FK 고아·인덱스와 모든 테이블의 PK/NOT NULL·IDENTITY 다음 값은 카탈로그에서 자동 열거한다.
상태 전이, 신청 시점 마일리지, 반려·취소·회수, 한도 초과 차단, 최신 완료 응답 정책을 유지한다.
public은 설문 재응답을 허용하며, pbl3는 (survey, student) UNIQUE를 유지한다.
public 설문의 TEXT는 필수, pbl3의 TEXT는 기존 생성기·품질 함수에 따라 선택이다.

## 트랜잭션·동시성

독립 PostgreSQL 연결의 barrier와 backend PID로 실제 세션 분리를 확인한다.
동일 마일리지·동일 지출·동일 학생 요청 동시 승인, 같은 학생의 다른 마일리지 승인,
동일 예산 합산 한도 경쟁(READ COMMITTED/REPEATABLE READ), 회차 정원 경쟁,
동일 학생 설문 중복 등록, 설문 완료와 상세 삭제 경쟁을 재현한다.
로그 저장에 오류를 주입해 업무 행·누적 마일리지·로그 전체가 복원되는지 확인하고,
정상 승인 뒤 명시적 ROLLBACK도 검사한다.

잠금은 신청·학생·해당 예산 항목·해당 회차/조사 행에 국한한다. SERIALIZABLE/REPEATABLE READ의
40001은 전체 트랜잭션을 새 스냅샷으로 재시도해야 한다. HTTP 요청 처리 서버가 없어
서버의 재시도 로직은 추가하지 않았다. 데드락·잠금/실행 시간 제한은 동시성 테스트 실패로 처리한다.

## 실제 로그인 접근 제어

DBA가 실제 LOGIN 역할을 기존 `app_user`와 연결한다. 그룹 자체는 NOLOGIN이다.
DB 로그인명과 업무 사용자 ID는 달라도 되며, 업무 역할/권한은 기존 seed 정책을 따른다.

```sql
-- DBA 세션. 비밀번호는 psql의 \password student_demo로 별도 설정한다.
CREATE ROLE student_demo LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS;
GRANT swknu_app TO student_demo;
INSERT INTO public.db_principal(db_role,user_id) VALUES('student_demo','20230001');
```

학생·일반관리자·마스터관리자·비활성 학생·분석 계정은 독립 LOGIN으로 검사한다.
WHERE 없는 조회, ID/GUC 위조, 타인 요청 수정, 자기 승인, 역할 상승, 실행자 역할 전환,
로그 위조/삭제/TRUNCATE, 임시 테이블 이름 가로채기를 검사한다. 정상 본인 요청·기존 Q01·
일반관리자의 학생정보 승인·마스터의 마일리지 승인도 성공해야 한다.

`swknu_executor`는 SUPERUSER/BYPASSRLS/CREATEROLE 없이 필요한 DML만 갖는다.
업무 함수는 SECURITY DEFINER + 고정 search_path를 쓰고 내부 로그 함수는 직접 실행할 수 없다.
DBA와 테이블 소유자의 유지보수 권한은 보안 경계 밖이다. 새 함수는 권한을 함께 검토해 공개한다.

## 기존 DB 적용

초기 설치는 기존 reset 절차를 사용한다. 기존 데이터가 있는 설치에는 다음을 적용한다.

```powershell
$env:HARDENING_DSN = 'host=127.0.0.1 port=55439 user=postgres dbname=적용대상DB'
python migrations/apply_system_hardening.py
```

단일 트랜잭션이며 lock/statement timeout 또는 제약 위반 시 전체 롤백한다.
업무 데이터와 기존 p2 모델 이력을 보존하고 파생 뷰를 재생성한다. 설정 테이블은 초기화하지 않는다.
기존 모델 이력은 수정 전 입력의 기록이므로 적용 후 참여 모델을 다시 학습한 다음 JSON을 export한다.
이전 main의 별도 DB에 두 번 적용하고 원래 65개 테이블의 기존 컬럼 값 해시가 유지되는지 검증한다.
새 singleton 컬럼은 기존 데이터 해시 비교에서 제외한다.
증거는 [마이그레이션 결과](../verification/migration/results.json)와 적용 후 전체 검증에 남긴다.

## 정규화와 범위

성명은 app_user에만, 대학·캠퍼스는 학과를 통해 저장한다. 역할·문항 상세는 연결 테이블로 관리한다.
응시/응답 시점 학과·학년과 신청 시점 지급액은 현재 값과 의미가 다른 이력 스냅샷이다.
`student.cumulative_mileage`는 의도적 중복 캐시이며 승인/회수와 같은 트랜잭션에서 바꾸고 원장 합계와 비교한다.
예산 잔액·집행률은 저장하지 않고 승인 지출만 먼저 합산한다. 여러 상세 JOIN의 행 증폭과 평균의 평균을 검사한다.
이력 참조는 NO ACTION으로 보존하며 기준정보의 논리 비활성화 정책을 유지한다.

미션 2 public에는 사업별 프로그램 소속 및 실제 참여 테이블이 없다. 그 관계나 public 정원을
마일리지 신청만으로 강제하지 않았다. 미션 3 pbl3의 회차·참여 검증과 독립된 한계다.
지출 취소 함수·교수 로그인·운영 개인정보 암호화·실제 사용자 인증 서버는 기존 미구현 범위다.
정적 GitHub Pages의 “관리자 전용” 표시 자체에는 인증 효력이 없다. 공개 JSON은 합성 데이터 전용이다.

성능은 로컬 warm-cache이며 데이터 확대, 네트워크 지연, 장기 부하, 장애조치·정전 복구 성능을 보증하지 않는다.
참여 모델은 시간 분리, 만족도 재참여 모델은 학생 분리와 90일 관찰 완료를 적용한다.
합성 데이터 지표를 실제 학생 정확도나 교육 개선의 인과효과로 해석하지 않는다.

추가 검증 스크립트는 `tests/hardening/`에 있다. 마이그레이션 검증은
`check_migration.py --baseline-source <수정 전 소스 폴더> --out verification/migration`,
브라우저는 Playwright 설치 후 `browser_smoke.py --out verification/browser`로 재현한다.
Windows의 설치된 Edge를 쓰려면 `--channel msedge`를 지정한다.
`check_durability.py`는 실제 data_directory가 명시한 경로와 같은 hardening DB만 재시작한다.

PostgreSQL 근거: [RLS와 소유자](https://www.postgresql.org/docs/16/ddl-rowsecurity.html),
[SESSION_USER](https://www.postgresql.org/docs/16/functions-info.html),
[격리 수준](https://www.postgresql.org/docs/16/transaction-iso.html),
[일관성과 잠금](https://www.postgresql.org/docs/16/applevel-consistency.html).
