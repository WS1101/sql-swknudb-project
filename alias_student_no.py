"""학생 활동 조회: 예시 학생 3명을 팀원 학번으로 '표시만' 바꾼다.
   데이터(내부 학번)는 그대로 두고, 화면에 보이는 번호와 검색만 바꾼다.
   저장소 루트에서:  python3 alias_student_no.py
"""
import re, sys
p = 'docs/tabs/student.js'
s = open(p, encoding='utf8').read()
if 'const ALIAS' in s:
    sys.exit('이미 적용되어 있습니다.')

# 표시 학번 → 실제(내부) 학번
pairs = [('202202206', '202406024'), ('202202189', '202405016'), ('202202216', '202307007')]

# 1) 예시 버튼 학번 (P3가 붙어 있든 없든)
for a, b in pairs:
    s = re.sub(rf"'(P3)?{b}'", f"'{a}'", s)
s = s.replace("].filter(([, no]) => byNo.has(no));", "].filter(([, no]) => byNo.has(resolve(no)));")

# 2) 별명 표 추가
s = s.replace(
    "const byNo = new Map(D.students.map(s => [s.no, s]));",
    "const byNo = new Map(D.students.map(s => [s.no, s]));\n"
    "    // 시연용 표시 학번: 화면에는 팀원 학번을 보여주고, 데이터는 가상 학번으로 찾는다 (가상 데이터)\n"
    "    const ALIAS = { " + ", ".join(f"'{a}': '{b}'" for a, b in pairs) + " };\n"
    "    const SHOWN = Object.fromEntries(Object.entries(ALIAS).map(([a, b]) => [b, a]));\n"
    "    const resolve = no => ALIAS[no] || no;", 1)

# 3) 검색: 별명 → 내부 학번
s = s.replace("const s = byNo.get(no);", "const s = byNo.get(resolve(no));")

# 4) 화면 표시: 별명이 있으면 별명으로, 입학연도는 숨김(학번 연도와 어긋나므로)
s = s.replace('<h1 class="num">${s.no}</h1>', '<h1 class="num">${SHOWN[s.no] || s.no}</h1>')
s = s.replace("<span>${s.adm} 입학${s.tr ? ' (편입)' : ''}</span>",
              "${SHOWN[s.no] ? '' : `<span>${s.adm} 입학${s.tr ? ' (편입)' : ''}</span>`}")

checks = ['const ALIAS', 'byNo.has(resolve(no))', 'byNo.get(resolve(no))', 'SHOWN[s.no] || s.no', "'202202206'"]
missing = [c for c in checks if c not in s]
if missing:
    sys.exit(f'일부를 찾지 못해 저장하지 않았습니다: {missing}')
open(p, 'w', encoding='utf8').write(s)
print('적용 완료:', p)
