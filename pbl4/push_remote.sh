#!/usr/bin/env bash
# PC에서 다 만든 pbl3 결과를 원격 DB(Render)로 옮기고, 그 위에 pbl4를 설치한다.
#   Render 무료 DB는 pbl3의 무거운 계산(mv_candidate)을 버티지 못해 연결이 끊기므로
#   init_remote.sh 대신 이 스크립트를 쓴다.
#
#   준비 (PC의 로컬 DB에 한 번):
#     psql -d swknu_db -f pbl3/reset_pbl3.sql
#     bash pbl3/p2/run_participation.sh
#   실행 (저장소 루트에서):
#     bash pbl4/push_remote.sh "<External Database URL>" [로컬DB이름, 기본 swknu_db]
#
#   원격의 pbl3·pbl3_truth·pbl4 스키마를 지우고 새로 만든다. 채점용 정답지(pbl3_truth)는 올리지 않는다.
set -euo pipefail

URL="${1:-}"
LOCAL_DB="${2:-swknu_db}"
EXPORT_DB="${LOCAL_DB}_export"
DUMP_DIR="$(mktemp -d)"
trap 'rm -rf "$DUMP_DIR"' EXIT

if [[ "$URL" != postgres://* && "$URL" != postgresql://* ]]; then
    echo "사용법: bash pbl4/push_remote.sh \"<External Database URL>\" [로컬DB]" >&2
    echo "Render > swknu-db > Connect > External 의 'External Database URL'(postgresql://...)을 넣으세요." >&2
    exit 1
fi
add_opt() { [[ "$URL" == *"$1="* ]] || { [[ "$URL" == *\?* ]] && URL="$URL&$1=$2" || URL="$URL?$1=$2"; }; }
add_opt sslmode require
add_opt keepalives 1
add_opt keepalives_idle 10
add_opt keepalives_interval 10
add_opt connect_timeout 20
cd "$(dirname "$0")/.."
export PGOPTIONS="-c client_min_messages=warning"   # DROP CASCADE 등 NOTICE 숨김

echo "[1/6] 로컬 DB($LOCAL_DB) 확인"
psql -d "$LOCAL_DB" -X -q -A -t -v ON_ERROR_STOP=1 <<'SQL' || { echo "  로컬 pbl3가 준비되지 않았습니다. 위 '준비' 두 줄을 먼저 실행하세요." >&2; exit 1; }
DO $$ BEGIN
    IF to_regclass('pbl3.v_student_term_activity') IS NULL THEN
        RAISE EXCEPTION 'pbl3.v_student_term_activity 없음 (16_pbl3_student_activity.sql 필요)';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pbl3.p2_model_run) THEN
        RAISE EXCEPTION '2번 모델 결과 없음 (bash pbl3/p2/run_participation.sh 필요)';
    END IF;
END $$;
SELECT '  학생 ' || (SELECT count(*) FROM pbl3.student) || '명, 회차×학생 ' || (SELECT count(*) FROM pbl3.mv_candidate) || '행';
SQL

echo "[2/6] 전송용 복사본 만들기 ($EXPORT_DB, 로컬)"
dropdb --if-exists "$EXPORT_DB" 2>/dev/null
createdb "$EXPORT_DB"
pg_dump -d "$LOCAL_DB" -n pbl3 -Fc --no-owner --no-privileges -f "$DUMP_DIR/local.dump"
pg_restore -d "$EXPORT_DB" --no-owner --no-privileges --exit-on-error "$DUMP_DIR/local.dump"
psql -d "$EXPORT_DB" -X -q -f pbl4/mv_to_table.sql
pg_dump -d "$EXPORT_DB" -n pbl3 -Fc --no-owner --no-privileges -f "$DUMP_DIR/remote.dump"
dropdb "$EXPORT_DB"
echo "  $(du -h "$DUMP_DIR/remote.dump" | cut -f1) 준비됨"

echo "[3/6] 원격 접속 확인"
psql "$URL" -X -q -A -t -c "SELECT '  ' || current_user || ' @ ' || current_database() || ' (PostgreSQL ' || current_setting('server_version') || ')'"

echo "[4/6] 원격의 기존 스키마 지우기"
psql "$URL" -X -q -v ON_ERROR_STOP=1 -c "DROP SCHEMA IF EXISTS pbl4 CASCADE" -c "DROP SCHEMA IF EXISTS pbl3_truth CASCADE" -c "DROP SCHEMA IF EXISTS pbl3 CASCADE"

echo "[5/6] 원격으로 복원 (1~3분)"
START=$(date +%s)
pg_restore -d "$URL" --no-owner --no-privileges --exit-on-error "$DUMP_DIR/remote.dump"
echo "  완료 ($(( $(date +%s) - START ))초)"

echo "[6/6] pbl4 웹 스키마 + 접근 제어 검사"
psql "$URL" -X -q -v ON_ERROR_STOP=1 -f pbl4/reset_pbl4.sql > /tmp/push_pbl4.log 2>&1 \
    || { echo "  실패: /tmp/push_pbl4.log 확인" >&2; grep -m3 ERROR /tmp/push_pbl4.log >&2; exit 1; }
psql "$URL" -X -q -f pbl4/23_pbl4_test.sql 2>&1 | grep -E "모두 통과|ERROR|실패" | sed 's/^psql:[^ ]* NOTICE:  /  /'

echo "완료. 웹 주소로 접속해 보세요."
