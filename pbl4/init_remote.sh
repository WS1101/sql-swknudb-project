#!/usr/bin/env bash
# 원격 DB(Render 등)에 pbl3 데이터 + 2번 모델 결과 + pbl4 웹 스키마를 한 번에 넣는다.
#   사용법 (저장소 루트에서):
#     bash pbl4/init_remote.sh "postgresql://사용자:비밀번호@호스트/DB이름"
#   URL은 Render 대시보드 > swknu-db > Connections > External Database URL 을 그대로 붙인다.
#   PC에 psql과 2번 모델용 파이썬 패키지(pandas, numpy, scikit-learn, matplotlib)가 있어야 한다.
#   전체 약 1~3분. 다시 실행해도 처음 상태로 덮어쓴다.
set -euo pipefail

URL="${1:-}"
if [[ -z "$URL" ]]; then
    echo "사용법: bash pbl4/init_remote.sh \"<External Database URL>\"" >&2
    exit 1
fi
# Render 외부 접속은 SSL이 필요하다. URL에 sslmode가 없으면 붙인다.
if [[ "$URL" != *sslmode=* ]]; then
    [[ "$URL" == *\?* ]] && URL="$URL&sslmode=require" || URL="$URL?sslmode=require"
fi
cd "$(dirname "$0")/.."

echo "[1/4] 접속 확인"
psql "$URL" -X -q -A -t -c "SELECT '  ' || current_user || ' @ ' || current_database() || ' (PostgreSQL ' || current_setting('server_version') || ')'"

echo "[2/4] pbl3 데이터 생성 (약 1분)"
psql "$URL" -X -q -v ON_ERROR_STOP=1 -f pbl3/reset_pbl3.sql > /tmp/init_pbl3.log 2>&1 \
    || { echo "  실패: /tmp/init_pbl3.log 확인" >&2; tail -5 /tmp/init_pbl3.log >&2; exit 1; }

echo "[3/4] 2번 참여 모델 실행 (회차 일정 추천)"
bash pbl3/p2/run_participation.sh "$URL" > /tmp/init_p2.log 2>&1 \
    || { echo "  실패: /tmp/init_p2.log 확인 (추천 칸만 비고 나머지는 동작함)" >&2; tail -5 /tmp/init_p2.log >&2; }
git checkout -q -- pbl3/p2/charts 2>/dev/null || true   # 차트 이미지 변경은 커밋하지 않음

echo "[4/4] pbl4 웹 스키마 + 접근 제어 검사"
psql "$URL" -X -q -v ON_ERROR_STOP=1 -f pbl4/reset_pbl4.sql > /tmp/init_pbl4.log 2>&1 \
    || { echo "  실패: /tmp/init_pbl4.log 확인" >&2; grep -m3 ERROR /tmp/init_pbl4.log >&2; exit 1; }
psql "$URL" -X -q -f pbl4/23_pbl4_test.sql 2>&1 | grep -E "통과|ERROR|실패" | sed 's/^psql:[^ ]* NOTICE:  /  /'

echo "완료. Render 웹 주소로 접속해 보세요 (쉬고 있었으면 첫 접속에 1분 정도 걸림)."
