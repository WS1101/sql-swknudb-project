"""Read-only checks of committed web snapshots; never connects to a database.

Run from any directory: python tests/db_integrity/check_frontend_artifacts.py
Only aggregate counts, statuses and source paths are printed, not student records.
"""
from collections import defaultdict
from decimal import Decimal, ROUND_HALF_UP
from hashlib import sha256
from pathlib import Path
import json
import subprocess


def main():
    repo = Path(__file__).resolve().parents[2]
    data_dir = repo / "docs" / "data"
    load = lambda name: json.loads((data_dir / name).read_text(encoding="utf-8-sig"))
    students = load("students.json")
    checks = []

    def add(name, checked, violations, status=None, **extra):
        checks.append(dict(check=name, status=status or ("FAIL" if violations else "PASS"),
                           checked=checked, violations=violations, **extra))

    rows = students["students"]
    groups, term_groups = defaultdict(list), defaultdict(list)
    known_terms = {row["id"] for row in students["terms"]}
    totals = dict(attendance=0, mileage=0, program_attendance=0, term_reference=0)
    for row in rows:
        groups[row["grp"]].append(row)
        for term, attendance, mileage in row["terms"]:
            term_groups[(row["grp"], str(term))].append(attendance)
        totals["attendance"] += row["att"] != sum(t[1] for t in row["terms"])
        totals["mileage"] += row["mil"] != sum(t[2] for t in row["terms"])
        totals["program_attendance"] += row["att"] != sum(p["n"] for p in row.get("progs") or [])
        totals["term_reference"] += any(t[0] not in known_terms for t in row["terms"])
    add("student_number_unique", len(rows), len(rows) - len({r["no"] for r in rows}))
    for key, count in totals.items():
        add("students_" + key, len(rows), count)

    average_violations = 0
    for (group, term), values in term_groups.items():
        expected = (Decimal(sum(values)) / len(values)).quantize(Decimal(".01"), rounding=ROUND_HALF_UP)
        actual = students["groupAvg"].get(group, {}).get(term)
        average_violations += actual is None or expected != Decimal(str(actual))
    add("student_group_term_average", len(term_groups), average_violations)
    rank_violations = 0
    for rows_in_group in groups.values():
        for row in rows_in_group:
            below = sum(other["att"] < row["att"] for other in rows_in_group)
            expected = (100 * (Decimal(1) - Decimal(below) / max(1, len(rows_in_group) - 1)))
            expected = expected.quantize(Decimal("1"), rounding=ROUND_HALF_UP)
            rank_violations += expected != Decimal(str(row["top"]))
    add("student_percent_rank", len(rows), rank_violations)

    schedule = load("schedule.json")["sessions"]
    add("schedule_25_slots", len(schedule), sum(len(s["slots"]) != 25 for s in schedule))
    add("schedule_one_current_slot", len(schedule),
        sum(sum(bool(slot.get("cur")) for slot in s["slots"]) != 1 for s in schedule))
    add("schedule_unique_slots", len(schedule),
        sum(len({(slot["date"], slot["t"]) for slot in s["slots"]}) != len(s["slots"]) for s in schedule))

    satisfaction = load("satisfaction.json")
    response_sum = sum(p["response_count"] for p in satisfaction["programs"])
    add("satisfaction_program_response_sum", len(satisfaction["programs"]),
        int(response_sum != satisfaction["meta"]["valid_responses"]), response_sum=response_sum)
    sources = satisfaction["meta"]["sources"]
    unavailable, mismatch, current_missing = [], [], []
    for source in sources:
        path = (repo / source["path"]).resolve()
        if not path.is_relative_to(repo):
            unavailable.append(source["path"])
            continue
        if not path.is_file():
            current_missing.append(source["path"])
        result = subprocess.run(["git", "show", source["git_ref"] + ":" + source["path"]],
                                cwd=repo, capture_output=True)
        if result.returncode:
            unavailable.append(source["path"])
        elif sha256(result.stdout).hexdigest() != source["sha256"]:
            mismatch.append(source["path"])
    status = "FAIL" if mismatch else "NOT VERIFIED" if unavailable else "PASS"
    add("satisfaction_historical_git_sha256", len(sources) - len(unavailable), len(mismatch),
        status=status, unavailable=unavailable)

    budget = load("budget.json")
    print(json.dumps(dict(scope="Static JSON/Git checks only; no live DB comparison or writes.",
                          checks=checks, missing_current_provenance_files=current_missing,
                          budget_snapshot=dict(mode=budget.get("mode"), source=budget.get("source"),
                                               programs=len(budget.get("programs", [])))),
                     ensure_ascii=False, indent=2))
    return 1 if any(c["status"] == "FAIL" for c in checks) else 0


if __name__ == "__main__":
    raise SystemExit(main())
