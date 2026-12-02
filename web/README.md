# PBL4 웹 시연 사이트

사업단 홈페이지와 같은 구성(상단 바 · 메뉴 6개 · 메인 배너 · 공지사항)에 로그인을 붙였다.
로그인한 역할에 따라 볼 수 있는 화면이 다르고, **그 제한은 웹이 아니라 DB가 한다.**

| 역할 | 아이디 (비밀번호 `demo1234`) | 화면 |
|---|---|---|
| 학생 | 학번 9자리 (예: `202408015`) | 마이페이지: 기본 정보, 학기별 참여·마일리지, TOPCIT 그래프, 프로그램 신청·취소, 참여 프로그램 |
| 교수 | `prof.swe` 등 학과별 8개 | 소속 학과 학생 현황, 학생 상세 (다른 학과는 거부) |
| 관리자 | `admin` | 운영 현황, 만족도 진단, 회차 일정 점검, 예산 효율, 학생 활동 조회 |

메뉴(연도별 프로그램 등)는 실제 홈페이지와 같은 자리에 두었지만 시연 범위 밖이라 안내 페이지만 연다.

## 구조

```
브라우저 ─ Flask(web/app.py) ─ 요청마다: BEGIN; SET LOCAL ROLE web_student|web_professor|web_admin|web_guest;
                                          SELECT pbl4.fn_xxx(토큰, ...);  COMMIT;
                                                 │ SECURITY DEFINER
                                                 ▼
                                    pbl3 (PBL3 데이터·뷰·모델 결과)  +  pbl4 (계정·세션·공지·TOPCIT·로그)
```

- **DB 역할**: `web_*` 역할은 pbl3 테이블 권한이 없고, 자기 역할의 pbl4 함수만 실행할 수 있다.
  학생 계정으로 `/admin` 에 들어가면 DB가 `permission denied for function fn_admin_overview` 로 거부하고, 그 메시지를 그대로 보여준다.
- **세션 토큰**: 로그인하면 DB가 토큰(UUID)을 발급하고(`pbl4.web_session`), 모든 함수가 토큰으로 계정과 역할을 다시 확인한다.
  학생 화면의 학번은 토큰으로 정해지므로 주소를 바꿔도 다른 학생 정보를 볼 수 없다.
- **비밀번호**: salt + sha256 해시만 저장. 10분 안에 5번 틀리면 잠긴다 (`pbl4.login_log`).
- **신청**: 회차 행을 잠그고(`FOR UPDATE`) 정원·대상·중복을 DB 함수가 확인한다. 신청은 `pbl4.session_registration` 에 쌓고 pbl3 원본(예정 회차 참여 기록 0건)은 건드리지 않는다.
- **기록**: 신청·취소·학생 열람·거부·분석 갱신이 `pbl4.activity_log` 에 남고 관리자 운영 현황에 보인다.

## 실행 (서우진 환경 기준: Ubuntu, PostgreSQL 16, 계정 seo)

```bash
cd sql-swknudb-project
psql -d swknu_db -f pbl3/reset_pbl3.sql        # pbl3 데이터 (약 40초)
bash pbl3/p2/run_participation.sh               # 회차 일정 추천 결과 (선택, 없으면 추천 칸이 비어 보임)
psql -d swknu_db -f pbl4/reset_pbl4.sql        # 계정·공지·TOPCIT·함수 (약 2초)
psql -d swknu_db -f pbl4/23_pbl4_test.sql      # 접근 제어 검사 T0~T10 (데이터는 ROLLBACK)

pip install flask psycopg2-binary               # psycopg2가 없으면 psql 명령으로 자동 대체
python3 web/app.py                              # http://localhost:5000
```

- 접속 정보는 표준 환경변수를 따른다: `PGDATABASE`(기본 swknu_db), `PGHOST`, `PGUSER`, `PGPASSWORD`.
- 접속 계정은 `web_*` 역할로 `SET ROLE` 할 수 있어야 한다 (superuser인 seo는 그대로 됨).
  전용 계정을 쓰려면 `ALTER ROLE web_app PASSWORD '...'` 로 비밀번호를 정한 뒤 `PGUSER=web_app PGHOST=localhost` (NOINHERIT라 SET ROLE 전에는 권한 없음).
- 서버를 다시 켜도 로그인을 유지하려면 `SECRET_KEY` 환경변수를 고정한다.

### 문제 해결
| 증상 | 원인 · 해결 |
|---|---|
| `reset_pbl4.sql` 에서 `pbl3 준비가 덜 됐습니다` | 표시된 pbl3 파일을 먼저 실행 (보통 `pbl3/16_pbl3_student_activity.sql`). 로컬 main이 11/24 이전이면 `git pull` |
| 테스트 T0 실패 / `permission denied for schema pbl4` | `reset_pbl4.sql` 이 중간에 멈춤 (권한 부여는 마지막 단계). 그 출력의 첫 ERROR부터 해결 |
| 시연 후 신청 상태를 처음으로 | `psql -d swknu_db -f pbl4/reset_pbl4.sql` 만 다시 실행 (pbl3는 그대로) |

## 배포: Render (권장)

항상 열려 있는 주소가 필요하면 Render에 올린다. 안내: [`DEPLOY_RENDER.md`](DEPLOY_RENDER.md)

## 임시 공개: Cloudflare Tunnel (PC가 켜져 있을 때만)

```bash
# 한 번만 설치
wget https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb
sudo dpkg -i cloudflared-linux-amd64.deb

# 앱을 켠 상태에서 다른 터미널에서
cloudflared tunnel --url http://localhost:5000
# → https://xxxx-xxxx.trycloudflare.com 주소가 출력됨. 이 주소로 어디서나 접속 가능
```

- PC와 앱이 켜져 있는 동안만 접속된다. 주소는 실행할 때마다 바뀐다
  (고정 주소가 필요하면 Cloudflare 계정에서 named tunnel을 만든다).
- GitHub Pages(`docs/`)에는 "시연 사이트 바로가기" 링크만 두고, 발표 직전에 새 주소로 바꾼다.
- 시연 계정 비밀번호가 로그인 화면에 공개돼 있다. 데이터가 모두 가상이라 괜찮지만, 주소는 발표·평가 기간에만 공유한다.

## 시연 순서 (예시)

1. 메인: 사업단 홈페이지와 같은 구성. 공지사항·예정 회차·숫자는 DB에서 바로 읽음
2. 학생 `202408015` 로그인 → 학기별 참여·마일리지, TOPCIT → MLOps 2회차 **신청** ("내 전공 수업과 겹침" 표시)
3. 같은 학생으로 주소창에 `/admin` → **DB가 거부**한 메시지 확인
4. 교수 `prof.swe` → 학과 학생 목록 → 다른 학과 학번(`202401013`) 조회 시 거부
5. 관리자 `admin` → 운영 현황에 방금 신청·거부 기록 → 회차 일정 점검(신청 인원이 실시간으로 1 늘어 있음) → 만족도·예산

## 파일

| 파일 | 내용 |
|---|---|
| `pbl4/20_pbl4_schema.sql` | DB 역할, 계정·세션·로그·공지·TOPCIT 테이블 |
| `pbl4/21_pbl4_seed.sql` | 계정 1,255개, 공지, TOPCIT 점수(md5 고정), 예정 회차 사전 신청(`pbl4.session_registration`) |
| `pbl4/22_pbl4_functions.sql` | 화면 함수와 역할별 GRANT |
| `pbl4/23_pbl4_test.sql` | 접근 제어 검사 T0~T10 |
| `web/app.py`, `web/db.py` | Flask 라우트, DB 호출(psycopg2 또는 psql) |
| `web/templates/`, `web/static/` | 화면, 스타일, SVG 차트(외부 라이브러리 없음) |

학교 로고와 학교명은 넣지 않았다. 실제 사이트와 똑같은 로그인 화면은 피싱 페이지와 구분되지 않기 때문에
구성·메뉴·색감만 따르고 "PBL 시연 · 가상 데이터" 표시를 항상 둔다.
