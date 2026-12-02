# Render 배포 안내

웹(Flask)과 DB(PostgreSQL)를 Render 무료 플랜에 올린다. 연결한 브랜치에 push하면 웹이 자동으로 다시 배포된다.
설정은 저장소 루트의 `render.yaml` 하나에 들어 있다.

## 무료 플랜에서 알아둘 것
- 웹은 15분 동안 아무도 안 들어오면 쉰다. 다음 접속 때 깨어나는 데 1분 정도 걸리므로 **발표 5분 전에 한 번 열어 둔다.**
- 무료 DB는 **만든 날부터 30일 뒤 만료**된다. 평가가 끝나기 전에 만료되면 DB만 새로 만들고 3단계를 다시 하면 된다.
- Render DB는 superuser가 아니다. 그래도 pbl3·pbl4 설치와 역할별 접근 제어가 모두 되는 것을 확인했다
  (superuser가 아닌 PostgreSQL 16 계정에서 검사 T0~T10 통과).

## 1. 저장소 준비 (한 번)
`render.yaml` 이 들어 있는 브랜치가 GitHub에 올라가 있어야 한다.
```bash
git switch feat/pbl4-web
git push -u origin feat/pbl4-web
```
main에 merge한 뒤 main으로 배포해도 되고, 발표 전까지 `feat/pbl4-web` 으로 배포해도 된다.

## 2. Render에서 만들기 (5분)
1. https://render.com 가입 → GitHub 계정으로 로그인 (카드 등록 필요 없음)
2. 대시보드 **New → Blueprint** → `WS1101/sql-swknudb-project` 선택
   - 저장소가 안 보이면 "Configure GitHub App"에서 이 저장소 접근을 허용
3. Branch를 `feat/pbl4-web`(또는 main)으로 고르고 **Apply**
   → `swknu-db`(PostgreSQL)와 `swknu-pbl4`(웹) 두 개가 만들어진다
4. 웹 첫 배포는 DB가 비어 있어서 화면에 오류가 난다. 정상이다. 3단계에서 데이터를 넣으면 된다.

## 3. 데이터 넣기 (PC에서, 약 1~3분)
1. Render 대시보드 → `swknu-db` → **Connect → External** 탭의 **External Database URL** 복사
2. 저장소 루트에서
```bash
bash pbl4/init_remote.sh "postgresql://swknu:....@dpg-xxxx.singapore-postgres.render.com/swknu_db"
```
   pbl3 생성 → 2번 모델 → pbl4 → 접근 제어 검사 순서로 돌고, 마지막에 `T0~T10 모두 통과` 가 나오면 끝.
   (2번 모델은 PC의 파이썬에서 돈다. `ai_class` 환경처럼 pandas·scikit-learn이 있는 환경에서 실행)

## 4. 접속
`swknu-pbl4` 페이지 위쪽의 `https://swknu-pbl4.onrender.com` 같은 주소로 들어간다.
시연 계정은 로그인 화면에 있다 (비밀번호 공통 `demo1234`).

## 운영
| 하고 싶은 것 | 방법 |
|---|---|
| 화면·코드 수정 반영 | 연결한 브랜치에 push → 자동 재배포 (2~3분) |
| 시연 후 신청 상태 초기화 | `psql "<External URL>" -f pbl4/reset_pbl4.sql` |
| pbl3 데이터부터 다시 | `bash pbl4/init_remote.sh "<External URL>"` |
| DB를 직접 보기 | `psql "<External URL>"` |
| 오류 확인 | Render → `swknu-pbl4` → **Logs** |
| DB 만료 후 | 대시보드에서 DB 새로 만들기 → 웹의 `DATABASE_URL`이 Blueprint로 다시 연결되는지 확인 → 3단계 |

## 문제 해결
- **`could not connect` / `SSL` 오류 (3단계)**: URL을 External 탭에서 복사했는지 확인 (Internal URL은 Render 안에서만 됨).
- **화면에 "DB 오류" / `relation ... does not exist`**: 3단계를 아직 안 했거나 중간에 실패. `/tmp/init_*.log` 확인.
- **로그인하면 다시 로그인 화면으로**: 브라우저가 `http://` 로 열려 있는지 확인 (`https://` 주소로 접속).
- **첫 화면이 1분 넘게 로딩**: 무료 플랜이 깨어나는 중. 기다리면 열린다.
