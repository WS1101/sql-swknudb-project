# DB 무결성 검사 재현 안내

이 디렉터리는 기존 스키마·데이터를 고치는 도구가 아니라 검사 SQL과 실행 증거 수집 도구다. 결과 해석은 [종합 보고서](../../docs/db_integrity_review/05_final_summary.md), [전체 목록](../../docs/db_integrity_review/01_schema_inventory.md), [정규화 검토](../../docs/db_integrity_review/02_normalization_review.md)를 따른다.

이번에 실제 실행한 DB 검사는 저장소 코드로 **새 PostgreSQL 클러스터에 재구축한 가상 데이터** 대상이다. 현재 소스의 일반 테이블 65개(public 32, pbl3 28, pbl3_truth 5)와 materialized view 2개를 조사했다. 기존 로컬 DB는 인증할 수 없어 현재 운영 스키마·데이터와 일치하는지 확인하지 못했다. 다른 분기에서만 정의된 테이블도 자동으로 이 범위에 포함되지 않는다. 이번 임시 클러스터는 감사 종료 후 정상 중지했으므로 재현하려면 아래 절차로 새 환경을 준비한다.

## 파일과 실행 권한 구분

| 파일 | 동작 | 실행 범위 |
|---|---|---|
| `01_catalog_readonly.sql` | 시스템 카탈로그의 컬럼·제약·인덱스·트리거·RLS 정의 조회 | 읽기 전용. 현재 대상의 실제 존재 여부를 확인하는 첫 단계 |
| `run_readonly.py` | 사용자 테이블 전체를 열거하고 행 수, PK/UNIQUE/NOT NULL/CHECK/FK 위반 수를 수집. `catalog.json`, `generic_results.json`과 재실행 SQL 생성 | DB에는 읽기 전용, 지정한 로컬 출력 경로에는 파일 기록 |
| `02_generated_constraints.sql` | 이번 격리 DB의 실제 카탈로그에서 생성한 613개 제약 데이터 검사 SQL | 읽기 전용. 다른 스키마에서는 먼저 `run_readonly.py`로 재생성할 것 |
| `03_business_data_readonly.sql` | 승인 마일리지, 점수 소유자, 설문 완료·문항, 회차·프로그램, 예측 범위 및 집계 등 교차 테이블 검사 | 읽기 전용. public/pbl3와 분석 뷰가 모두 필요 |
| `04_exclusion_readonly.sql` | 학기·TOPCIT 마일리지 기준 구간의 중첩 쌍 검사 | 읽기 전용. 3개 EXCLUDE의 기존 데이터 대조 |
| `05_seed_expected_readonly.sql` | Q05/Q08~Q11 초기 seed의 예상 합계·건수·평균 15개 대조 | 읽기 전용. **초기 seed 회귀 기준**이며 다른 업무 데이터에 대한 일반 불변식이 아님 |
| `06_truth_coverage_readonly.sql` | 가상 정답과 출석·학생·프로그램·유형학년 조합의 관계 6개 대조 | 읽기 전용. 연속 잠재값에 설문 척도 범위를 강제하지 않음 |
| `07_survey_scale_readonly.sql` | 두 스키마의 SCALE 문항 상한 NULL·5점 이탈 검사 | 읽기 전용. CHECK의 UNKNOWN 허용과 별도인 업무 조건 |
| `normalization_dependencies.sql` | 부분 FD의 반복·상충, 단일행 메타, 캐시·대표일자 중복 관측 | 읽기 전용. FD 증명은 생산 코드/업무 규칙과 함께 해석 |
| `check_frontend_artifacts.py` | 커밋된 JSON 합계·랭크·시간대와 Git 출처 해시 검사 | DB 접속·파일 변경 없음. Python 및 Git 필요 |
| `90_sandbox_regressions.sql` | 설문 상태 변경과 pbl3 교차 참조 등 잘못된 갱신이 허용되는지 재현 | **새로 만든 폐기용 DB 전용 쓰기 검사**. 아래 제한 필수 |
| `91_sandbox_exclusion_boundaries.sql` | public/PBL3 학기의 겹친 종료일 거절·다음날 시작 허용 4개 확인 | **새로 만든 폐기용 DB 전용 쓰기 검사**. 90과 동일한 DB명 guard·시퀀스 주의 |
| `build_review_reports.py` | 저장된 집계 증거에서 01/03/05 보고서와 최종 지적 목록을 재생성 | DB 접속 없음. 이번 감사에 한정한 서술이며 새로운 검사 완료를 자동 판정하는 도구가 아님 |

SQL의 `BEGIN ... READ ONLY` 및 수집기의 `default_transaction_read_only=on`은 DB 갱신을 막는다. 다만 전체 행 수·제약 검사는 테이블을 읽으므로 대상 규모와 조회 부하는 확인해야 한다. 실제 DB를 검사하려면 정당한 읽기 권한과 대상 식별이 먼저 필요하며, 이 안내는 운영 DB 접속이나 마이그레이션 실행을 대신 승인하지 않는다.

`01_schema.sql`, `02_seed.sql`, `pbl3/reset_pbl3.sql`, `reset.sql`, `04_tests.sql`, 기존 `tests/T01`~`T13`은 읽기 전용 묶음이 아니다. 특히 `pbl3/reset_pbl3.sql`은 pbl3/pbl3_truth를 **DROP CASCADE 후 재생성**하고, 기존 테스트는 INSERT/UPDATE 및 업무 함수를 호출한다. 기존 DB 또는 운영 DB에서 실행하지 않는다. ROLLBACK을 사용해도 시퀀스 증가와 모든 세션/클러스터 부수효과가 원상 복구되는 것은 아니다.

## 사전 조건

- PostgreSQL 16 계열의 `initdb`, `pg_ctl`, `createdb`, `psql`을 PATH에서 실행할 수 있어야 한다. `pgcrypto`, `btree_gist` 확장 설치 파일도 필요하다.
- Python 3.11 이상과 `psycopg[binary]`, `numpy`, `pandas`, `scikit-learn`이 필요하다. 선택한 Python 환경에 설치하며 기존 프로젝트의 의존성 파일은 수정할 필요가 없다.
- `run_readonly.py`는 기본 Python의 psycopg import에 실패하면 저장소의 `.local/python`을 추가로 찾는다. 이 경로가 반드시 존재하는 것은 아니다. 모델 코드는 이 fallback을 구현하지 않으므로 같은 환경에 패키지를 준비하거나, 이미 준비된 `.local/python`을 `PYTHONPATH`에 명시한다.
- 비밀이 포함된 DSN/PGPASSFILE은 저장소 밖의 접근 권한이 제한된 경로에 보관한다. DSN 파일의 내용, 환경 변수 전체, 접속 비밀번호를 콘솔·스크린샷·보고서·Git에 출력하지 않는다. `run_readonly.py --dsn-file <경로>`는 파일 내용 대신 경로만 인자로 받는다.

## 새 격리 클러스터에서 전체 재현: PowerShell

저장소 루트에서 실행한다. 이 예시는 본인이 새로 만든 임시 디렉터리와 loopback 포트 55461만 사용하며 기존 PostgreSQL 서비스에는 접속하지 않는다. 포트가 이미 사용 중이면 중단한다. 기존 서버를 중지하거나 포트를 재사용하는 명령은 포함하지 않았다. SQL 실패가 발생하면 그 단계에서 중단하고 원인을 확인한다.

다음 순서는 **새 클러스터 초기화 → 새 DB 생성 → public 스키마 → 가상 시드 → pbl3 재생성 → 모델 적재 → 읽기 전용 검사**이다. 스키마/시드/모델 적재는 이 폐기용 환경에만 쓰기를 수행한다. 모델의 학습 분리일은 이번 검사와 같은 `2026-09-01`이다.

```powershell
$ErrorActionPreference = 'Stop'
if (Get-NetTCPConnection -LocalPort 55461 -State Listen -ErrorAction SilentlyContinue) {
    throw '포트 55461이 사용 중입니다. 기존 서버에 연결하지 말고 새 격리 포트를 준비하세요.'
}
$auditRoot = Join-Path $env:TEMP ('swknu-audit-' + [guid]::NewGuid().ToString('N'))
$auditData = Join-Path $auditRoot 'pgdata'
$auditEvidence = Join-Path $auditRoot 'evidence'
$auditModel = Join-Path $auditRoot 'model'
$auditDsnFile = Join-Path $auditRoot 'connection.dsn'
$auditDb = 'swknu_audit_business'
$auditGenerated = Join-Path $auditRoot 'generated_constraints.sql'
New-Item -ItemType Directory -Path $auditRoot, $auditEvidence | Out-Null

# 아래 trust는 새 가상 데이터 클러스터의 loopback 접근에만 적용한다.
# 운영 접속 파일이나 기존 데이터 디렉터리를 이 변수에 넣지 않는다.
initdb -D $auditData -U audit_owner --encoding=UTF8 --locale=C --auth=trust
if ($LASTEXITCODE -ne 0) { throw 'initdb 실패' }
pg_ctl -D $auditData -l (Join-Path $auditRoot 'postgres.log') -o '-h 127.0.0.1 -p 55461' -w start
if ($LASTEXITCODE -ne 0) { throw '격리 서버 시작 실패' }

$auditSavedPgHost = $env:PGHOST
$auditSavedPgPort = $env:PGPORT
$auditSavedPgUser = $env:PGUSER
$auditSavedPgOptions = $env:PGOPTIONS
$auditSavedPythonPath = $env:PYTHONPATH
try {
    $env:PGHOST = '127.0.0.1'
    $env:PGPORT = '55461'
    $env:PGUSER = 'audit_owner'
    $env:PGOPTIONS = '-c search_path=public,pg_temp'
    if (Test-Path -LiteralPath '.local/python') {
        $auditLocalPython = (Resolve-Path -LiteralPath '.local/python').Path
        $env:PYTHONPATH = $auditLocalPython + [IO.Path]::PathSeparator + $auditSavedPythonPath
    }

    createdb -E UTF8 $auditDb
    if ($LASTEXITCODE -ne 0) { throw '폐기용 DB 생성 실패' }
    psql -X -v ON_ERROR_STOP=1 -d $auditDb -f 01_schema.sql
    if ($LASTEXITCODE -ne 0) { throw 'public 스키마 생성 실패' }
    psql -X -v ON_ERROR_STOP=1 -v seed_environment=test -d $auditDb -f 02_seed.sql
    if ($LASTEXITCODE -ne 0) { throw 'public 가상 시드 생성 실패' }
    psql -X -v ON_ERROR_STOP=1 -d $auditDb -f pbl3/reset_pbl3.sql
    if ($LASTEXITCODE -ne 0) { throw 'pbl3 재구축 실패' }
    python pbl3/p2/participation_model.py --db $auditDb --train-until 2026-09-01 --workdir $auditModel
    if ($LASTEXITCODE -ne 0) { throw '모델 학습/결과 적재 실패' }

    # 저장소 밖 임시 파일에 기록한다. 내용은 출력하지 않는다.
    Set-Content -LiteralPath $auditDsnFile -Encoding ascii -Value "host=127.0.0.1 port=55461 dbname=$auditDb user=audit_owner"
    psql -X -v ON_ERROR_STOP=1 -d $auditDb -f tests/db_integrity/01_catalog_readonly.sql -o (Join-Path $auditEvidence 'catalog_psql.txt')
    if ($LASTEXITCODE -ne 0) { throw '카탈로그 조회 실패' }
    python tests/db_integrity/run_readonly.py --dsn-file $auditDsnFile --output $auditEvidence --sql-output $auditGenerated --label isolated-reference-rebuild
    if ($LASTEXITCODE -ne 0) { throw '카탈로그 기반 수집 실패' }
    psql -X -v ON_ERROR_STOP=1 -d $auditDb -f $auditGenerated -o (Join-Path $auditEvidence 'generated_psql.txt')
    if ($LASTEXITCODE -ne 0) { throw '생성된 제약 검사 SQL 실행 실패' }
    psql -X -v ON_ERROR_STOP=1 -d $auditDb -f tests/db_integrity/03_business_data_readonly.sql -o (Join-Path $auditEvidence 'business_psql.txt')
    if ($LASTEXITCODE -ne 0) { throw '업무 데이터 조회 실패' }
    psql -X -v ON_ERROR_STOP=1 -d $auditDb -f tests/db_integrity/normalization_dependencies.sql -o (Join-Path $auditEvidence 'normalization_psql.txt')
    if ($LASTEXITCODE -ne 0) { throw '정규화 의존성 조회 실패' }
    foreach ($auditSql in @('04_exclusion_readonly.sql', '05_seed_expected_readonly.sql', '06_truth_coverage_readonly.sql', '07_survey_scale_readonly.sql')) {
        psql -X -v ON_ERROR_STOP=1 -d $auditDb -f (Join-Path 'tests/db_integrity' $auditSql) -o (Join-Path $auditEvidence ($auditSql + '.txt'))
        if ($LASTEXITCODE -ne 0) { throw ('추가 읽기 검사 실패: ' + $auditSql) }
    }
    python tests/db_integrity/check_frontend_artifacts.py
    if ($LASTEXITCODE -ne 0) { throw '정적 웹 산출물에서 FAIL 발견' }

    # 오류 갱신 재현이 필요한 경우에만 아래 선택 단계 실행:
    # psql -X -v ON_ERROR_STOP=1 -d $auditDb -f tests/db_integrity/90_sandbox_regressions.sql
    # if ($LASTEXITCODE -ne 0) { throw '격리 재현 검사 실행 실패 또는 재현 조건 변경' }
    # psql -X -v ON_ERROR_STOP=1 -d $auditDb -f tests/db_integrity/91_sandbox_exclusion_boundaries.sql
    # if ($LASTEXITCODE -ne 0) { throw '격리 학기 구간 경계 검사 실패' }
}
finally {
    pg_ctl -D $auditData -m fast -w stop
    $env:PGHOST = $auditSavedPgHost
    $env:PGPORT = $auditSavedPgPort
    $env:PGUSER = $auditSavedPgUser
    $env:PGOPTIONS = $auditSavedPgOptions
    $env:PYTHONPATH = $auditSavedPythonPath
}
```

출력과 모델 CSV는 `$auditRoot` 아래에 남고 서버는 finally에서 중지한다. 모델 추출 CSV에는 학생 식별자가 포함될 수 있으므로 결과 공유 시 aggregate JSON/검사 건수만 사용한다. 위 예시는 저장소의 보고서·기존 `02_generated_constraints.sql`·웹 JSON을 덮어쓰지 않는다. 새로운 실행 결과를 보고서 증거로 채택할 때는 기존 결과와 대조한 뒤 별도로 반영한다. 임시 디렉터리 삭제나 기존 DB의 복구·변경은 자동 수행하지 않는다.

## 기존 DB에서 허가된 읽기 전용 검사만 실행할 때

새 DB 생성·스키마·시드·reset·모델·기존 테스트 단계를 모두 생략한다. 접속 대상과 접근 권한을 확인한 뒤 저장소 밖 DSN 파일을 `--dsn-file`에 전달하고 출력 역시 새 디렉터리를 사용한다. 예를 들어 다음 호출은 파일의 내용을 콘솔에 출력하지 않는다.

```powershell
$auditDsnFile = 'C:\private-audit\readonly-connection.dsn'
$auditOutput = Join-Path $env:TEMP ('swknu-readonly-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $auditOutput | Out-Null
python tests/db_integrity/run_readonly.py --dsn-file $auditDsnFile --output $auditOutput --sql-output (Join-Path $auditOutput 'constraints.sql') --label authorized-readonly-target
```

경로는 예시이며 실제 인증정보를 이 README에 적지 않는다. 수집된 목록에서 65개가 아닌 추가/누락 테이블이 나타나면 먼저 범위를 새로 확정한다. `03_business_data_readonly.sql`과 정규화 SQL은 이 저장소의 실제 테이블·컬럼·뷰를 전제로 하므로, 구조가 다르면 실패 항목을 NOT VERIFIED로 남기고 검사 SQL을 검토해야 한다. 없는 테이블을 통과 처리하거나, 맞추기 위해 기존 스키마를 변경하지 않는다.

## 쓰기 재현 검사와 기존 테스트

`90_sandbox_regressions.sql`은 DB명이 정확히 **`swknu_audit_business`**인지 확인하는 guard가 있다. 이 guard는 이름 검사일 뿐 안전한 환경을 증명하지 않으므로 **새로 initdb한 본인 소유 클러스터의 폐기용 DB**에서만 실행한다. 기존 DB를 이 이름으로 바꾸거나 guard를 제거해 실행하면 안 된다. public 시드와 pbl3 가상 데이터가 필요하다.

- B01~B03: 완료 설문 상세 이동, 응답 헤더의 조사 변경, 문항 유형 변경 후 기존 답변의 불일치 재현.
- B04: `search_path=pbl3,public`에서 미션2의 무스키마 테이블명이 다른 표로 해석되는지 읽기 전용 확인.
- B05~B08: pbl3 조사·지출의 프로그램/회차 모순, 다른 조사의 답변 문항, 음수 마일리지 허용 재현.
- B09~B10: 문서상 금지된 완료 응답의 미완료 복귀·다른 학생 재귀속 재현. B02와 같은 완료 헤더 불변성 문제로 묶는다.

쓰기 구간은 ROLLBACK으로 끝난다. 그러나 identity/sequence 값의 증가는 ROLLBACK되지 않으므로 기존 DB에서의 실행은 허용하지 않는다. 이 SQL은 현재 결함이 재현되면 NOTICE에 `expected=0 actual=1` 등을 남기면서 정상 종료한다. **종료 코드 0은 DB 설계가 정상이라는 뜻이 아니라 예상한 재현이 성공했다는 뜻**이다. 소스가 수정돼 더 이상 재현되지 않으면 assert 예외가 발생할 수 있으므로 변경된 동작을 확인한다.

`91_sandbox_exclusion_boundaries.sql`은 같은 격리 제한 아래 학기 EXCLUDE의 올바른 동작을 확인한다. X01/X03은 종료일을 공유한 겹침이 거절되는지, X02/X04는 다음날 시작하는 구간이 허용되는지 검사하며 실제 결과는 4 PASS였다. TOPCIT 지급 구간의 중첩·경계는 기존 T03에서 별도로 검사했다.

기존 `04_tests.sql` 및 `tests/T01`~`T13`도 같은 폐기용 환경에서만 검토·실행한다. 이 파일들은 자체 쓰기, 승인 함수, 권한 설정 및 고정 시드 예상값을 사용하며 새 검사기의 읽기 전용 검사와 성격이 다르다. 별도 psql 연결의 `search_path=public,pg_temp`로 실행하여 pbl3 설정 세션과 분리한다. 실제 재실행 결과/실패 원인은 [업무 보고서](../../docs/db_integrity_review/04_business_logic_review.md)와 [기존 테스트 실행 증거](../../docs/db_integrity_review/evidence/legacy_tests.json)를 참조한다. 실패한 테스트를 운영 데이터 변경으로 맞추지 않는다.

## 결과 해석과 재현 범위

- 수집기 종료 코드가 0이어도 `generic_results.json`의 `status`, `violations`, `NOT VERIFIED` 항목을 확인해야 한다. 이 프로그램은 검사 FAIL을 모은 뒤에도 예외 없이 종료할 수 있다.
- SQL이 실행됐다는 사실과 위반 건수 0은 다른 조건이다. 각 출력의 검사 대상·분모·위반 건수, 현재 제약의 `validated`, 인덱스 `valid/ready`, 트리거 `enabled`도 함께 본다.
- 현재 재구축 결과는 일반 제약 검사 613개(PK 63, UNIQUE 22, NOT NULL 353, CHECK 101, FK 74), 위반 0건이었다. PK가 없는 메타 표 2개는 이 숫자에 PK 검사로 포함되지 않으며 구조 경고를 유지한다. 데이터가 현재 일치해도 누락된 업무 제약이 앞으로의 오류를 막아주는 것은 아니다.
- FD 관측에서 반복 값의 상충이 0이어도 정규화 PASS의 증명이 아니다. 현재 모델 결과 두 표에는 코드로 확인한 부분 FD가 있고, 이 구조 위반은 일관된 현재 데이터와 양립한다.
- 정적 웹 검사는 커밋된 JSON과 이력 자료의 내부 일관성만 검사한다. 실시간 DB, 서버 API, 실제 사용자 권한·경쟁 요청 테스트를 수행하지 않는다. NOT VERIFIED가 있어도 스크립트 종료 코드가 0일 수 있다.
- 본 작업에서 새 SQL은 기존 스키마/데이터 수정을 제안하는 자동 보정 기능을 포함하지 않는다. 보고서의 개선안은 별도 변경 검토·회귀 테스트가 필요한 권고 사항이다.
