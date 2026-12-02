"""DB 호출 계층.

모든 화면 데이터는 pbl4 함수 하나를 호출해 JSON 하나로 받는다.
요청마다 트랜잭션을 열고 SET LOCAL ROLE 로 로그인 역할(web_student 등)로 내려간 뒤 실행하므로,
권한 판단은 웹 코드가 아니라 DB가 한다.

드라이버
  - psycopg2 가 설치돼 있으면 그것을 쓴다 (pip install psycopg2-binary).
  - 없으면 psql 명령으로 실행한다 (팀 환경에 psql은 항상 있으므로 설치 없이도 동작).

접속 정보: DATABASE_URL(Render가 넣어 줌)이 있으면 그것을, 없으면 표준 PostgreSQL 환경변수
(PGDATABASE, PGHOST, PGUSER, PGPASSWORD, PGPORT)를 따른다. 기본 DB 이름은 swknu_db.
"""
import json
import os
import re
import subprocess

ROLE_DB = {
    None: "web_guest",
    "STUDENT": "web_student",
    "PROFESSOR": "web_professor",
    "ADMIN": "web_admin",
}

os.environ.setdefault("PGDATABASE", "swknu_db")

try:
    import psycopg2  # type: ignore
    import psycopg2.extras  # noqa: F401
    DRIVER = "psycopg2"
except ImportError:  # pragma: no cover - 환경에 따라 다름
    psycopg2 = None
    DRIVER = "psql"


class DBError(Exception):
    """DB가 돌려준 오류. kind: auth(로그인 필요) / forbidden(권한 없음) / other"""

    def __init__(self, kind, message):
        super().__init__(message)
        self.kind = kind
        self.message = message


def _classify(text):
    if "AUTH_REQUIRED" in text:
        return "auth"
    if "FORBIDDEN" in text or "permission denied" in text:
        return "forbidden"
    return "other"


_PARAM = re.compile(r":'(\w+)'")


def call(role, sql, **params):
    """role: None(비로그인)/STUDENT/PROFESSOR/ADMIN
    sql : 결과가 JSON 한 개인 SELECT. 매개변수는 :'이름' 으로 쓴다 (예: pbl4.fn_login(:'id', :'pw'))."""
    db_role = ROLE_DB[role]
    params = {k: ("" if v is None else str(v)) for k, v in params.items()}
    if DRIVER == "psycopg2":
        return _call_psycopg2(db_role, sql, params)
    return _call_psql(db_role, sql, params)


def _call_psycopg2(db_role, sql, params):
    conn = psycopg2.connect(os.environ.get("DATABASE_URL", ""))
    try:
        with conn, conn.cursor() as cur:
            cur.execute(f"SET LOCAL ROLE {db_role}")
            cur.execute("SELECT (" + _PARAM.sub(r"%(\1)s", sql) + ")::jsonb", params)
            return cur.fetchone()[0]
    except psycopg2.Error as e:  # type: ignore[union-attr]
        text = (e.pgerror or str(e)).strip()
        raise DBError(_classify(text), text) from None
    finally:
        conn.close()


def _call_psql(db_role, sql, params):
    script = (
        "\\set ON_ERROR_STOP on\n"
        "BEGIN;\n"
        f"SET LOCAL ROLE {db_role};\n"
        f"SELECT ({sql})::jsonb;\n"
        "COMMIT;\n"
    )
    cmd = ["psql", "-X", "-q", "-A", "-t"]
    if os.environ.get("DATABASE_URL"):
        cmd += ["-d", os.environ["DATABASE_URL"]]
    for k, v in params.items():
        cmd += ["-v", f"{k}={v}"]
    proc = subprocess.run(cmd, input=script, capture_output=True, text=True, timeout=30)
    if proc.returncode != 0:
        text = proc.stderr.strip()
        text = re.sub(r"^psql:<stdin>:\d+: ", "", text, flags=re.M)
        raise DBError(_classify(text), text)
    for line in proc.stdout.splitlines():
        line = line.strip()
        if line[:1] in "{[" or line == "null":
            return json.loads(line)
    return None
