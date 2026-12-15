#!/usr/bin/env bash
# 모델 학습 → pbl3.p2_* 저장 → 차트 생성
# 준비: pbl3/reset_pbl3.sql 실행, pandas·numpy·scikit-learn·matplotlib 설치
# 실행(저장소 루트): bash pbl3/p2/run_participation.sh [DB이름]
set -euo pipefail
DB="${1:-${PBL3_DB:-swknu_db}}"
DIR="$(cd "$(dirname "$0")" && pwd)"
psql -X -q -v ON_ERROR_STOP=1 -d "$DB" -c "SELECT 1 FROM pbl3.mv_p2_whatif LIMIT 1" >/dev/null \
  || { echo "pbl3/reset_pbl3.sql 을 먼저 실행하세요"; exit 1; }
python3 "$DIR/participation_model.py" --db "$DB"
python3 "$DIR/make_charts.py" --db "$DB"
