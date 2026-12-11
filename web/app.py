"""SW중심대학사업단 프로그램 운영 데이터 시연 사이트 (PBL4)

로컬 실행:  python3 web/app.py            → http://localhost:5000
Render 배포: render.yaml (gunicorn --chdir web app:app), 안내는 web/DEPLOY_RENDER.md

웹은 화면만 그린다. 로그인 확인, 역할별 접근 제한, 신청 정원 확인은 모두 DB(pbl4 함수와 DB 역할)가 한다.
그래서 학생으로 로그인한 채 /admin 에 들어가도 웹이 막는 게 아니라 DB가 'permission denied'로 거부한다.
"""
import json
import os
import secrets
from datetime import date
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


@app.route("/my/profile", methods=["GET", "POST"])
@login_required
def my_profile():
    if request.method == "POST":
        r = call("pbl4.fn_student_profile_update(:'token'::uuid, :'email')", email=request.form.get("email", ""))
        flash(r["msg"], "ok" if r["ok"] else "error")
        return redirect(url_for("my_profile"))
    return render_template("profile.html", d=call("pbl4.fn_student_profile(:'token'::uuid)"), tab="info")


@app.route("/my/password", methods=["POST"])
@login_required
def my_password():
    r = call("pbl4.fn_student_password_change(:'token'::uuid, :'cur', :'new', :'conf')",
             cur=request.form.get("current", ""), new=request.form.get("new", ""),
             conf=request.form.get("confirm", ""))
    flash(r["msg"], "ok" if r["ok"] else "error")
    return render_template("profile.html", d=call("pbl4.fn_student_profile(:'token'::uuid)"), tab="password")


@app.route("/my/surveys")
@login_required
def my_surveys():
    d = call("pbl4.fn_student_surveys(:'token'::uuid)")
    sid = request.args.get("session", "").strip()
    form = call("pbl4.fn_student_survey_form(:'token'::uuid, :'sid'::int)", sid=sid) if sid else None
    return render_template("surveys.html", d=d, form=form)


@app.route("/my/surveys/submit/<int:sid>", methods=["POST"])
@login_required
def my_survey_submit(sid):
    scores = {k[2:]: v for k, v in request.form.items() if k.startswith("q_") and v}
    r = call("pbl4.fn_student_survey_submit(:'token'::uuid, :'sid'::int, :'scores'::jsonb, :'c')",
             sid=sid, scores=json.dumps(scores), c=request.form.get("comment", ""))
    flash(r["msg"], "ok" if r["ok"] else "error")
    return redirect(url_for("my_surveys"))


# ---------------------------------------------------------------------------
# 교수 (예산 집행 현황)
# ---------------------------------------------------------------------------
@app.route("/prof")
@login_required
def prof_page():
    return render_template("prof.html", d=call("pbl4.fn_prof_budget(:'token'::uuid)"))


# ---------------------------------------------------------------------------
# 관리자
# ---------------------------------------------------------------------------
# LNB 그룹: (그룹명, [(탭키, 라벨), ...])
ADMIN_GROUPS = [
    ("운영 분석", [("overview", "운영 현황"), ("satisfaction", "만족도"),
                 ("outcome", "프로그램 성과"), ("finance", "예산 관리")]),
    ("운영 관리", [("register", "프로그램 등록")]),
    ("학생 관리", [("student", "학생 조회"), ("changes", "회원정보 변경 내역")]),
]
ADMIN_TABS = [t for _, ts in ADMIN_GROUPS for t in ts]
PROGRAM_TYPES = [("LECTURE", "특강"), ("STUDY", "스터디"), ("CAMP", "캠프"),
                 ("CONTEST", "경진대회"), ("MENTORING", "멘토링"), ("CAREER", "취업·진로")]
BUDGET_ITEMS = [("INSTRUCTOR_FEE", "강사료"), ("CATERING", "다과·식비"), ("VENUE", "장소 대관"),
                ("MATERIAL", "재료·교재비"), ("PRIZE", "시상금"), ("PLATFORM", "온라인 플랫폼")]
# 전임교원(교수) 지출은 국가 R&D 비목 체계를 쓴다. 그 외(사업단·외부기관)는 BUDGET_ITEMS.
PROF_ITEMS = [("SALARY", "인건비"), ("STUDENT_SALARY", "학생인건비"), ("EQUIPMENT", "연구장비·시설비"),
              ("RESEARCH_ACTIVITY", "연구활동비"), ("RESEARCH_MATERIAL", "연구재료비"),
              ("RESEARCH_ALLOWANCE", "연구수당"), ("INDIRECT", "간접비")]
SUBJECT_TYPES = ["전임교원", "사업단", "외부기관"]


@app.route("/admin")
@login_required
def admin_page():
    tab = request.args.get("tab", "overview")
    if tab not in dict(ADMIN_TABS):
        abort(404)
    no = request.args.get("no", "").strip()
    pid = request.args.get("pid", "").strip()
    if tab == "student":
        d = call("pbl4.fn_admin_student(:'token'::uuid, :'no')", no=no) if no else None
    elif tab == "register":
        d = call("pbl4.fn_admin_programs(:'token'::uuid)")
    elif tab == "outcome" and pid.isdigit():
        d = call("pbl4.fn_admin_outcome_detail(:'token'::uuid, :'pid'::int)", pid=pid)
    else:
        d = call(f"pbl4.fn_admin_{tab}(:'token'::uuid)")
    return render_template("admin.html", tab=tab, groups=ADMIN_GROUPS, tabs=ADMIN_TABS, d=d, no=no, pid=pid,
                           ptypes=PROGRAM_TYPES, bitems=BUDGET_ITEMS, pitems=PROF_ITEMS, subjects=SUBJECT_TYPES,
                           today=date.today().isoformat())


@app.route("/admin/register", methods=["POST"])
@login_required
def admin_register():
    r = call("pbl4.fn_admin_create_program(:'token'::uuid, :'name', :'type', :'cap'::int, :'org')",
             name=request.form.get("name", ""), type=request.form.get("type", ""),
             cap=request.form.get("capacity", "0"), org=request.form.get("organizer", ""))
    flash(r["msg"], "ok" if r["ok"] else "error")
    return redirect(url_for("admin_page", tab="register"))


@app.route("/admin/budget-set", methods=["POST"])
@login_required
def admin_budget_set():
    r = call("pbl4.fn_admin_budget_set(:'token'::uuid, :'item', :'ini'::bigint, :'lim'::bigint)",
             item=request.form.get("item", ""), ini=request.form.get("initial", "0"),
             lim=request.form.get("limit", "0"))
    flash(r["msg"], "ok" if r["ok"] else "error")
    return redirect(url_for("admin_page", tab="finance") + "#plan")


@app.route("/admin/expense", methods=["POST"])
@login_required
def admin_expense():
    r = call("pbl4.fn_admin_expense_create(:'token'::uuid, :'d'::date, :'subj', :'item', "
             ":'prof'::int, :'amt'::bigint, :'desc')",
             d=request.form.get("date", ""), subj=request.form.get("subject", ""),
             item=request.form.get("item", ""), prof=request.form.get("prof") or None,
             amt=request.form.get("amount", "0"), desc=request.form.get("desc", ""))
    flash(r["msg"], "ok" if r["ok"] else "error")
    return redirect(url_for("admin_page", tab="finance") + "#pending")


@app.route("/admin/expense/<int:rid>/<decision>", methods=["POST"])
@login_required
def admin_expense_decide(rid, decision):
    if decision not in ("approve", "reject"):
        abort(404)
    r = call("pbl4.fn_admin_expense_decide(:'token'::uuid, :'id'::int, :'ok'::boolean, :'note')",
             id=rid, ok="true" if decision == "approve" else "false", note=request.form.get("note", ""))
    flash(r["msg"], "ok" if r["ok"] else "error")
    return redirect(url_for("admin_page", tab="finance") + "#pending")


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
                                      "bash pbl4/push_remote.sh \"<External Database URL>\"\n\n"
                                      + e.message), 503
    return render_template("denied.html", detail=e.message, title="DB 오류"), 500


if __name__ == "__main__":
    port = int(os.environ.get("PORT", "5000"))
    target = "DATABASE_URL" if os.environ.get("DATABASE_URL") else os.environ.get("PGDATABASE")
    print(f" * DB 드라이버: {db.DRIVER}, 접속: {target}")
    app.run(host=os.environ.get("HOST", "127.0.0.1"), port=port, debug=False)
