// 아주 작은 SVG 차트 (외부 라이브러리 없음)
// <div class="chart" data-chart='{"labels":[..], "unit":"회", "right":false, "min":0, "max":100,
//   "series":[{"name":"나","kind":"bar"|"line","values":[..],"color":"#..","dash":true,"axis":"right"}]}'></div>
//   min/max 를 주면 왼쪽 축 범위를 고정한다(없으면 데이터에서 자동 계산).
(function () {
  const NS = 'http://www.w3.org/2000/svg';
  const PALETTE = ['#1f4ea3', '#3bb0a0', '#9aa6b8', '#4f8fe8'];
  const el = (tag, attrs, parent) => {
    const e = document.createElementNS(NS, tag);
    for (const k in attrs) e.setAttribute(k, attrs[k]);
    if (parent) parent.appendChild(e);
    return e;
  };
  const nice = (v) => {
    if (v <= 0) return 1;
    const p = Math.pow(10, Math.floor(Math.log10(v)));
    const n = v / p;
    return (n <= 1 ? 1 : n <= 2 ? 2 : n <= 2.5 ? 2.5 : n <= 5 ? 5 : 10) * p;
  };
  const fmt = (v) => (v == null ? '' : Math.abs(v) >= 1000 ? v.toLocaleString('ko-KR') : String(+(+v).toFixed(2)));

  function draw(box) {
    const spec = JSON.parse(box.dataset.chart);
    const W = Math.max(box.clientWidth, 320), H = box.classList.contains('short') ? 200 : 260;
    const m = { t: 16, r: spec.right ? 44 : 14, b: 46, l: 40 };
    const iw = W - m.l - m.r, ih = H - m.t - m.b;
    const n = spec.labels.length;
    const left = spec.series.filter((s) => s.axis !== 'right');
    const right = spec.series.filter((s) => s.axis === 'right');
    const maxOf = (ss) => Math.max(0, ...ss.flatMap((s) => s.values.filter((v) => v != null)));
    const lmax = spec.max != null ? spec.max : nice(maxOf(left) * 1.1), rmax = right.length ? nice(maxOf(right) * 1.1) : 1;
    const lmin = spec.min != null ? spec.min : 0;
    const y = (v, ax) => m.t + ih - ((v - (ax === 'right' ? 0 : lmin)) / ((ax === 'right' ? rmax : lmax) - (ax === 'right' ? 0 : lmin))) * ih;
    const band = iw / n;
    const x = (i) => m.l + band * (i + 0.5);

    box.innerHTML = '';
    const svg = el('svg', { viewBox: `0 0 ${W} ${H}`, width: '100%', height: H, role: 'img' }, box);
    // 격자
    for (let k = 0; k <= 4; k++) {
      const v = lmin + ((lmax - lmin) * k) / 4, yy = y(v);
      el('line', { x1: m.l, x2: W - m.r, y1: yy, y2: yy, class: k ? 'grid' : 'axis' }, svg);
      el('text', { x: m.l - 6, y: yy + 4, 'text-anchor': 'end', class: 'tick' }, svg).textContent = fmt(v);
      if (right.length) el('text', { x: W - m.r + 6, y: yy + 4, class: 'tick' }, svg).textContent = fmt((rmax * k) / 4);
    }
    spec.labels.forEach((lb, i) => {
      const t = el('text', { x: x(i), y: H - m.b + 18, 'text-anchor': 'middle', class: 'tick' }, svg);
      const parts = String(lb).split(' ');
      if (parts.length > 1 && band < 90) {
        t.textContent = parts[0];
        el('tspan', { x: x(i), dy: 13 }, t).textContent = parts.slice(1).join(' ');
      } else t.textContent = lb;
    });
    // 막대
    const bars = spec.series.filter((s) => s.kind === 'bar');
    const bw = Math.min(34, (band * 0.62) / Math.max(bars.length, 1));
    bars.forEach((s, bi) => {
      const c = s.color || PALETTE[spec.series.indexOf(s) % PALETTE.length];
      s.values.forEach((v, i) => {
        if (v == null) return;
        const bx = x(i) - (bw * bars.length) / 2 + bi * bw, yy = y(v, s.axis);
        el('rect', { x: bx + 1, y: yy, width: bw - 2, height: Math.max(0, m.t + ih - yy), fill: c }, svg);
        if (v > 0) el('text', { x: bx + bw / 2, y: yy - 4, 'text-anchor': 'middle', class: 'val' }, svg).textContent = fmt(v);
      });
    });
    // 선
    spec.series.filter((s) => s.kind === 'line').forEach((s) => {
      const c = s.color || PALETTE[spec.series.indexOf(s) % PALETTE.length];
      let d = '', pen = false;
      s.values.forEach((v, i) => {
        if (v == null) { pen = false; return; }
        d += `${pen ? 'L' : 'M'}${x(i)},${y(v, s.axis)}`; pen = true;
      });
      el('path', { d, fill: 'none', stroke: c, 'stroke-width': s.dash ? 1.6 : 2.4, 'stroke-dasharray': s.dash ? '5 4' : '' }, svg);
      s.values.forEach((v, i) => {
        if (v == null) return;
        el('circle', { cx: x(i), cy: y(v, s.axis), r: s.dash ? 2.5 : 4, fill: s.dash ? c : '#fff', stroke: c, 'stroke-width': 2 }, svg);
        if (!s.dash) el('text', { x: x(i), y: y(v, s.axis) - 9, 'text-anchor': 'middle', class: 'val strong' }, svg).textContent = fmt(v);
      });
    });
    // 범례
    if (spec.series.length > 1) {
      const lg = document.createElement('div');
      lg.className = 'legend';
      spec.series.forEach((s) => {
        const c = s.color || PALETTE[spec.series.indexOf(s) % PALETTE.length];
        const it = document.createElement('span');
        it.innerHTML = `<i class="${s.kind}${s.dash ? ' dash' : ''}" style="--c:${c}"></i>${s.name}`;
        lg.appendChild(it);
      });
      box.appendChild(lg);
    }
  }

  const all = () => document.querySelectorAll('[data-chart]').forEach(draw);
  document.addEventListener('DOMContentLoaded', all);
  let t;
  window.addEventListener('resize', () => { clearTimeout(t); t = setTimeout(all, 150); });
})();
