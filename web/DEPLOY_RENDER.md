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

## 3. 데이터 넣기 (PC에서)
Render 무료 DB는 pbl3의 무거운 계산(회차×학생 22만 행, `mv_candidate`)을 하다가 연결을 끊는다.
그래서 **계산은 PC의 로컬 DB에서 끝내고 결과만 옮긴다.**

```bash
# (한 번) 로컬 DB에 pbl3 + 2번 모델 결과가 있어야 함
psql -d swknu_db -f pbl3/reset_pbl3.sql
bash pbl3/p2/run_participation.sh

# Render > swknu-db > Connect > External 탭의 External Database URL
bash pbl4/push_remote.sh "postgresql://swknu:....render.com/swknu_db"
```
로컬 복사본에서 무거운 materialized view 2개(`mv_candidate`, `mv_p2_whatif`)를 계산 결과 그대로 일반 테이블로 바꾼 뒤
(`pbl4/mv_to_table.sql`, 이름·컬럼·인덱스 동일) Render로 복원하고, 그 위에 pbl4를 설치·검사한다. 전송 약 4MB, 1분 이내.
채점용 정답지 `pbl3_truth` 는 올리지 않는다. 마지막에 `T0~T10 모두 통과` 가 나오면 끝.

> `pbl4/init_remote.sh` (Render에서 pbl3를 직접 생성)는 무료 DB에서는 실패한다. 유료 DB나 다른 호스팅용으로만 남겨 둔다.

## 4. 접속
`swknu-pbl4` 페이지 위쪽의 `https://swknu-pbl4.onrender.com` 같은 주소로 들어간다.
시연 계정은 로그인 화면에 있다 (비밀번호 공통 `demo1234`).

## 운영
| 하고 싶은 것 | 방법 |
|---|---|
| 화면·코드 수정 반영 | 연결한 브랜치에 push → 자동 재배포 (2~3분) |
| 시연 후 신청 상태 초기화 | `psql "<External URL>" -f pbl4/reset_pbl4.sql` |
| pbl3 데이터부터 다시 | 로컬에서 pbl3 다시 만든 뒤 `bash pbl4/push_remote.sh "<External URL>"` |
| DB를 직접 보기 | `psql "<External URL>"` |
| 오류 확인 | Render → `swknu-pbl4` → **Logs** |
| DB 만료 후 | 대시보드에서 DB 새로 만들기 → 웹의 `DATABASE_URL`이 Blueprint로 다시 연결되는지 확인 → 3단계 (`push_remote.sh`) |

## 문제 해결
- **`could not connect` / `SSL` 오류 (3단계)**: URL을 External 탭에서 복사했는지 확인 (Internal URL은 Render 안에서만 됨).
- **화면에 "DB 준비 전" / `relation ... does not exist`**: 3단계를 아직 안 했거나 중간에 실패. `/tmp/push_pbl4.log` 확인.
- **`SSL connection has been closed unexpectedly` (init_remote.sh)**: 무료 DB가 무거운 계산을 못 버팀. `push_remote.sh` 사용.
- **로그인하면 다시 로그인 화면으로**: 브라우저가 `http://` 로 열려 있는지 확인 (`https://` 주소로 접속).
- **첫 화면이 1분 넘게 로딩**: 무료 플랜이 깨어나는 중. 기다리면 열린다.
