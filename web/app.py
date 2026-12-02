"""SW중심대학사업단 프로그램 운영 데이터 시연 사이트 (PBL4)

로컬 실행:  python3 web/app.py            → http://localhost:5000
Render 배포: render.yaml (gunicorn --chdir web app:app), 안내는 web/DEPLOY_RENDER.md

웹은 화면만 그린다. 로그인 확인, 역할별 접근 제한, 신청 정원 확인은 모두 DB(pbl4 함수와 DB 역할)가 한다.
그래서 학생으로 로그인한 채 /admin 에 들어가도 웹이 막는 게 아니라 DB가 'permission denied'로 거부한다.
"""
import os
import secrets
from functools import wraps

from flask import (Flask, abort, flash, redirect, render_template, request,
                   session, url_for)

import db

app = Flask(__name__)
app.secret_key = os.environ.get("SECRET_KEY") or secrets.token_hex(32)
app.config.update(SESSION_COOKIE_HTTPONLY=True, SESSION_COOKIE_SAMESITE="Lax")

# Render 같은 HTTPS 프록시 뒤에서 실행될 때 (Render는 RENDER=true 환경변수를 넣어 준다)
if os.environ.get("RENDER") or os.environ.get("BEHIND_PROXY"):
    from werkzeug.middleware.proxy_fix import ProxyFix
    app.wsgi_app = ProxyFix(app.wsgi_app, x_for=1, x_proto=1, x_host=1)
    app.config.update(SESSION_COOKIE_SECURE=True, PREFERRED_URL_SCHEME="https")

MENU = [
    ("programs", "연도별 프로그램"),
    ("internship", "인턴십"),
    ("kobid", "KoBID 교육센터"),
    ("focus", "FOCUS"),
    ("about", "사업단 소개"),
    ("community", "커뮤니티"),
]
ROLE_HOME = {"STUDENT": "my_page", "PROFESSOR": "prof_page", "ADMIN": "admin_page"}
ROLE_NAME = {"STUDENT": "학생", "PROFESSOR": "교수", "ADMIN": "관리자"}


# ---------------------------------------------------------------------------
# 공통
# ---------------------------------------------------------------------------
@app.context_processor
def inject_globals():
    return {
        "menu": MENU,
        "user": session.get("user"),
        "role_home": ROLE_HOME,
        "role_name": ROLE_NAME,
        "csrf": _csrf_token(),
        "driver": db.DRIVER,
    }


def _csrf_token():
    if "csrf" not in session:
        session["csrf"] = secrets.token_hex(16)
    return session["csrf"]


@app.before_request
def check_csrf():
    if request.method == "POST" and request.form.get("csrf") != session.get("csrf"):
        abort(400, "잘못된 요청입니다 (페이지를 새로 고친 뒤 다시 시도하세요).")


def call(sql, **params):
    """로그인한 역할로 DB 함수를 호출한다. 토큰은 세션에서 꺼내 넣는다."""
    user = session.get("user")
    role = user["role"] if user else None
    if user:
        params.setdefault("token", user["token"])
    return db.call(role, sql, **params)


def login_required(view):
    @wraps(view)
    def wrapper(*args, **kwargs):
        if not session.get("user"):
            flash("로그인이 필요합니다.")
            return redirect(url_for("login", next=request.path))
        try:
            return view(*args, **kwargs)
        except db.DBError as e:
            if e.kind == "auth":
                session.pop("user", None)
                flash("로그인 시간이 지났습니다. 다시 로그인하세요.")
                return redirect(url_for("login", next=request.path))
            if e.kind == "forbidden":
                return render_template("denied.html", detail=e.message), 403
            raise
    return wrapper


# ---------------------------------------------------------------------------
# 공개 화면
# ---------------------------------------------------------------------------
@app.route("/healthz")
def healthz():
    """Render 배포 확인용. DB를 보지 않으므로 DB가 비어 있어도 배포가 끝난다."""
    return "ok", 200


@app.route("/")
def home():
    return render_template("home.html", d=call("pbl4.fn_home()"))


@app.route("/page/<slug>")
def menu_page(slug):
    title = dict(MENU).get(slug)
    if not title:
        abort(404)
    return render_template("placeholder.html", title=title, slug=slug)


@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        r = db.call(None, "pbl4.fn_login(:'id', :'pw')",
                    id=request.form.get("login_id", ""), pw=request.form.get("password", ""))
        if not r.get("ok"):
            flash(r.get("msg", "로그인에 실패했습니다."))
            return render_template("login.html", login_id=request.form.get("login_id", "")), 401
        session.clear()
        session["user"] = {k: r[k] for k in ("token", "role", "name", "login_id")}
        nxt = request.form.get("next") or ""
        if nxt.startswith("/") and not nxt.startswith("//"):
            return redirect(nxt)
        return redirect(url_for(ROLE_HOME[r["role"]]))
    return render_template("login.html", login_id="")


@app.route("/logout")
def logout():
    user = session.get("user")
    if user:
        try:
            db.call(user["role"], "SELECT json_build_object('ok', true) FROM pbl4.fn_logout(:'token'::uuid)",
                    token=user["token"])
        except db.DBError:
            pass
    session.clear()
    return redirect(url_for("home"))


# ---------------------------------------------------------------------------
# 학생
# ---------------------------------------------------------------------------
@app.route("/my")
@login_required
def my_page():
    return render_template("student.html", d=call("pbl4.fn_student_home(:'token'::uuid)"))


@app.route("/my/<action>/<int:sid>", methods=["POST"])
@login_required
def my_apply(action, sid):
    fn = {"apply": "fn_student_apply", "cancel": "fn_student_cancel"}.get(action)
    if not fn:
        abort(404)
    r = call(f"pbl4.{fn}(:'token'::uuid, :'sid'::int)", sid=sid)
    flash(r["msg"], "ok" if r["ok"] else "error")
    return redirect(url_for("my_page") + "#apply")


# ---------------------------------------------------------------------------
# 교수
# ---------------------------------------------------------------------------
@app.route("/prof")
@login_required
def prof_page():
    d = call("pbl4.fn_prof_home(:'token'::uuid)")
    no = request.args.get("no", "").strip()
    stu = call("pbl4.fn_prof_student(:'token'::uuid, :'no')", no=no) if no else None
    return render_template("prof.html", d=d, no=no, stu=stu)


# ---------------------------------------------------------------------------
# 관리자
# ---------------------------------------------------------------------------
ADMIN_TABS = [
    ("overview", "운영 현황"),
    ("satisfaction", "만족도 진단"),
    ("schedule", "회차 일정 점검"),
    ("budget", "예산 효율"),
    ("student", "학생 활동 조회"),
]


@app.route("/admin")
@login_required
def admin_page():
    tab = request.args.get("tab", "overview")
    if tab not in dict(ADMIN_TABS):
        abort(404)
    no = request.args.get("no", "").strip()
    if tab == "student":
        d = call("pbl4.fn_admin_student(:'token'::uuid, :'no')", no=no) if no else None
    else:
        d = call(f"pbl4.fn_admin_{tab}(:'token'::uuid)")
    return render_template("admin.html", tab=tab, tabs=ADMIN_TABS, d=d, no=no)


@app.route("/admin/refresh", methods=["POST"])
@login_required
def admin_refresh():
    r = call("pbl4.fn_admin_refresh(:'token'::uuid)")
    flash(r["msg"], "ok")
    return redirect(url_for("admin_page", tab="satisfaction"))


@app.errorhandler(db.DBError)
def db_error(e):
    # Render Logs에서 원인을 바로 볼 수 있게 남긴다
    app.logger.error("DB 오류 [%s] %s: %s", e.kind, request.path, e.message.replace("\n", " | "))
    if "does not exist" in e.message:
        # pbl4 스키마가 아직 없음 = 데이터를 넣기 전
        return render_template("denied.html", title="DB 준비 전",
                               detail="DB에 데이터가 아직 없습니다. PC에서 다음을 실행하세요.\n"
                                      "bash pbl4/init_remote.sh \"<External Database URL>\"\n\n"
                                      + e.message), 503
    return render_template("denied.html", detail=e.message, title="DB 오류"), 500


if __name__ == "__main__":
    port = int(os.environ.get("PORT", "5000"))
    target = "DATABASE_URL" if os.environ.get("DATABASE_URL") else os.environ.get("PGDATABASE")
    print(f" * DB 드라이버: {db.DRIVER}, 접속: {target}")
    app.run(host=os.environ.get("HOST", "127.0.0.1"), port=port, debug=False)
