# 실측 분석과 검증 자료

`plot_analytics.py`는 DB를 변경하지 않고 CSV 또는 검증 결과 JSON에서 PNG·SVG·PDF·오프라인 HTML·CSV를 만든다.
원본 데이터는 저장소의 합성 시드다. 실행 시간과 테스트·집계·모델 지표는 실제 측정 결과다.

```powershell
pip install -r analysis/requirements.txt -r web/requirements.txt
python tests/hardening/verify.py --out verification/after
python analysis/plot_analytics.py --current verification/after --baseline verification/baseline --out verification/report
```

`verification/report/presentation.pdf`는 발표용 5페이지 차트이며, 각 PNG/SVG도 함께 생성한다.
성능은 워밍업 1회 뒤 20회 측정한다. 로컬 warm-cache 수치이며 운영 부하의 SLO로 사용하지 않는다.
`performance.json`에 모든 표본과 EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)을 보존한다.
검증 항목 수는 새 보안 검증의 추가에 따라 달라지므로, 공통 항목의 실패 변화도 따로 산출한다.

기존 README의 CSV 두 파일을 사용하려면 `python analysis/plot_analytics.py`를 실행한다.
입력은 `analysis/data/student_features.csv`, `satisfaction_summary.csv`, 출력은 `analysis/charts`다.
상위 만족도 평균은 점수 합계/점수 개수로 계산한다.

만족도 재참여 분석 모듈 `db.py`, `model.py`, `__init__.py`는 정적 결과가 출처로 기록한 커밋
`1215df515c53e958cce003feae9e1d244565aeb2`에서 복구했다. Streamlit 화면·별도 서비스는 추가하지 않았다.
현재 지원하는 모델 데이터는 pbl3이며, 종료 일자는 한국 시간으로 해석한다.

```powershell
$env:SURVEY_DATABASE_URL = 'host=127.0.0.1 port=55439 user=postgres dbname=테스트DB'
python -m analysis.model --source pbl3 --asof 2026-11-23 --output verification/satisfaction_model.json
```

모델은 90일 관찰이 완료된 응답만 평가한다. 학생을 분리하고 학습 라벨 기간이 평가 시작 이전에 끝나도록 한다.
시간으로만 분리하는 `pbl3/p2/participation_model.py`와 서로 다른 평가다. 모델의 계수·예상 변화는 인과효과가 아니다.
