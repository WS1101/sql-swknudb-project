"""역할별 트랜잭션에서 pbl4 함수를 호출하고 JSON을 받는다.

psycopg2가 없으면 psql을 사용한다. DATABASE_URL을 우선하고 없으면 PG* 환경변수를 따른다.
기본 DB는 swknu_db이며 접근 권한은 SET LOCAL ROLE과 DB 함수가 검사한다.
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
