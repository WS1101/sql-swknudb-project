# 실행 증거

모든 업무 데이터는 저장소의 합성 시드다. 성공/실패·실행 시간·분포·모델 지표는 실제 실행에서 측정했다.
연결 비밀번호는 보존하지 않는다. 원격 CI 실행은 push하지 않았으므로 아직 수행하지 않았으며, 이 폴더는 로컬 PostgreSQL 16.15 검증 결과다.

| 결과 | 내용 |
|---|---|
| `baseline/original_runs.json`, `*.sql.txt` | 제품 코드를 수정하기 전에 최초 저장한 원본 실행 기록 |
| `baseline/runs.json`, `results.json` | 정확한 main 소스를 별도 DB에 재현한 최종 비교 기준: 공통 483개, 390 통과/93 실패 |
| `after/results.json` | 강화 후 534 통과/0 실패. 개별 SQLSTATE·실제 동시 세션 PID·파일 해시 |
| `after/runs.json` | 초기화·SQL·조회·시연·스키마 독립성·모델·export의 종료 코드와 소요 시간 |
| `after/performance.json` | 조회별 워밍업 이후 20회 전체 표본과 EXPLAIN ANALYZE BUFFERS |
| `after/model_repeatability.json` | 반복 학습의 입력 CSV·지표·계수·예측 일치 |
| `after/export_repeatability.json` | 최종 학생/일정 JSON의 반복 export 바이트 일치 |
| `after/static_snapshot_validation.json` | 만족도 정적 결과 35개 프로그램·유효 응답 3,660건·재참여 모델 지표를 원본 SQL/복구 코드로 대조 |
| `after/catalog.json`, `schema.dbml` | 실제 PostgreSQL 제약조건·관계·PK·FK 인덱스 |
| `after/source_inventory.json` | 전체 코드·README·설계 PDF/DOCX의 해시·읽기 여부·의존성 |
| `security/results.json` | 최종 역할별 37개 재검증. 원본 Q01의 허용 여부와 실제 학생 결과 모두 검사 |
| `migration/results.json` | 기존 65개 테이블의 데이터와 모델 이력을 보존한 두 번의 적용 |
| `migration/audit/results.json` | 기존 DB 업그레이드 직후 종합 검증 528개 통과 기록 |
| `migration/current_regressions/results.json` | 최종 경계 사례·역할별 재검증 187개 통과 |
| `migration/rejection.json` | 잘못된 기존 데이터에 대한 거부와 이전 함수 DDL 복원 |
| `standalone.json` | public 없는 UTC DB에서 223,257개 후보 특성 전체 해시 일치 |
| `durability.json` | 정상 DB 재시작 후 커밋과 66개 업무 테이블 해시 유지 |
| `browser/` | 네 탭 스크린샷 및 검색/오류 메시지 HTML 삽입 방지 |
| `report/` | 자동 생성 HTML·PNG·SVG·5페이지 PDF·검증/성능 CSV, 참여 모델 보조 차트 |

개별 검증이 중첩되므로 위 개수를 합산하지 않는다. 측정 시점의 커밋은 기준 main이며 `dirty=true`와 파일별 SHA256으로 실제 작업 소스를 기록한다.
이후 JSON export의 정렬·HTML escape 보완은 export 반복 검증·브라우저·보안 재검증에 따로 기록했다.
성능은 warm-cache 로컬 표본이며 운영 부하나 정전·장애조치 복구 시험을 대신하지 않는다.
