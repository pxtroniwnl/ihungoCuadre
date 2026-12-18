// Shared helpers for every Cuadre page: nav, filters, API, formatting, small SVG/HTML charts.

// [href, title, inline SVG icon paths (24x24, stroked)]
const PAGES = [
  ['index.html', 'Portada ejecutiva', '<rect x="3" y="3" width="7" height="7" rx="2"/><rect x="14" y="3" width="7" height="7" rx="2"/><rect x="3" y="14" width="7" height="7" rx="2"/><rect x="14" y="14" width="7" height="7" rx="2"/>'],
  ['rentabilidad.html', 'Rentabilidad y clientes', '<path d="M3 17l6-6 4 4 8-8"/><path d="M15 7h6v6"/>'],
  ['operacion.html', 'Operación y plataforma', '<path d="M22 12h-4l-3 9L9 3l-3 9H2"/>'],
  ['detalle.html', 'Detalle operativo', '<path d="M3 9l1.5-5h15L21 9"/><path d="M4 9v11h16V9"/><path d="M9 20v-6h6v6"/>'],
  ['consultas.html', 'Consultas a la base', '<ellipse cx="12" cy="5" rx="8" ry="3"/><path d="M4 5v14c0 1.7 3.6 3 8 3s8-1.3 8-3V5"/><path d="M4 12c0 1.7 3.6 3 8 3s8-1.3 8-3"/>'],
];

// shortcut: goals hardcoded from the design, until dw.meta_kpi exists in the ETL.
export const METAS = {
  margen_pct: [22, 'MAYOR'], promesa_pct: [93, 'MAYOR'], pedidos_por_hora: [1.8, 'MAYOR'],
  costo_por_pedido: [29000, 'MENOR'], cancelacion_pct: [3.5, 'MENOR'], transferidos_pct: [4, 'MENOR'],
  total_p50: [50, 'MENOR'], integracion_min: [3, 'MENOR'], dias_garantizado_pct: [25, 'MENOR'],
  cumplimiento_turnos: [93, 'MAYOR'],
};
const RIESGO_PCT = 5; // within 5 % of the goal on the wrong side = "En riesgo" (same default as meta_kpi)

export const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const nf = (v, d = 0) => Number(v).toLocaleString('es-CO', { minimumFractionDigits: d, maximumFractionDigits: d });
export const fmt = {
  n: (v, d = 0) => (v == null ? '—' : nf(v, d)),
  pct: (v, d = 1) => (v == null ? '—' : `${nf(v, d)} %`),
  money: (v) => (v == null ? '—' : `$${nf(v)}`),
  M: (v) => (v == null ? '—' : `$${nf(v / 1e6, Math.abs(v) < 1e8 ? 1 : 0)} M`),
  min: (v) => (v == null ? '—' : `${nf(v, 1)} min`),
};

const MESES = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
// '2026-11' -> 'Nov 2026' (short: "Nov '26")
export const mLabel = (m, short = false) => { const [y, mm] = m.split('-'); return short ? `${MESES[mm - 1]} '${y.slice(2)}` : `${MESES[mm - 1]} ${y}`; };

export function estado(key, v) {
  if (v == null || !METAS[key]) return null;
  const [meta, sentido] = METAS[key];
  const gap = sentido === 'MAYOR' ? v - meta : meta - v;
  if (gap >= 0) return 'ok';
  return Math.abs(gap) <= Math.abs(meta) * RIESGO_PCT / 100 ? 'riesgo' : 'bajo';
}
const EST_TXT = { ok: 'En meta', riesgo: 'En riesgo', bajo: 'Bajo meta' };
/** Ratios on tiny volume (a few pedidos or hours) swing wildly: hide them instead of ranking them. */
export const vol = (ok, txt) => (ok ? txt : '<span class="muted" title="Volumen bajo: ratio no representativo">—</span>');
export const MIN_PEDIDOS = 100, MIN_HORAS = 50;
export const chip = (e, txt) => (e ? `<span class="chip ${e}">${esc(txt ?? EST_TXT[e])}</span>` : '');
export const metaTxt = (key, f = (x) => x) => {
  const [m, s] = METAS[key]; return `Meta: ${s === 'MAYOR' ? '≥' : '≤'} ${f(m)}`;
};

// Relative change text vs previous period: pct for amounts, points for percentages.
export function delta(cur, prev, puntos = false) {
  if (cur == null || prev == null || (!puntos && !Number(prev))) return 'sin comparación';
  const d = puntos ? cur - prev : (100 * (cur - prev)) / Math.abs(prev);
  const s = d > 0 ? '+' : d < 0 ? '−' : '';
  return `${s}${nf(Math.abs(d), 1)}${puntos ? ' pts' : ' %'}`;
}

export const pendiente = (titulo, txt) => `<div class="pend"><strong>${esc(titulo)}</strong><span>${esc(txt)}</span></div>`;

// --- API & filters ---------------------------------------------------------
let ctx = null;

async function get(path) {
  const r = await fetch(path);
  if (!r.ok) throw new Error(`${path}: ${r.status}`);
  return r.json();
}

/** Run a named query with the current filters (+ overrides). Returns {rows, pendiente?}. */
export function q(name, over = {}) {
  const p = { ...ctx.params, ...over };
  const qs = new URLSearchParams(Object.entries(p).filter(([, v]) => v != null && v !== ''));
  return get(`/api/q/${name}?${qs}`);
}

/**
 * Builds nav + filter form, then calls render(params) now and on each filter change.
 * filtros: subset of ['cliente', 'programa', 'regional', 'proveedor'] (proveedor 0 = sin proveedor).
 */
export async function init({ page, filtros = [], render }) {
  const url = new URLSearchParams(location.search);
  const nav = document.querySelector('nav.nav');
  const link = ([h, t, ico]) => `<a href="${h}" ${h === page ? 'aria-current="page"' : ''}><svg viewBox="0 0 24 24" aria-hidden="true">${ico}</svg>${t}</a>`;
  nav.innerHTML = `<div class="brand"><img src="img/ihungo-icon.png" alt="Logo de ihungo"><b>ihungo<span>Cuadre</span></b></div>`
    + PAGES.slice(0, -1).map(link).join('') + '<div class="sep"></div>' + link(PAGES.at(-1))
    + `<div class="foot" id="salud">Fuente: base ihungo-etl</div>`;
  nav.addEventListener('click', (e) => { const a = e.target.closest('a'); if (a) a.href = a.getAttribute('href') + location.search; });

  const [per, fil, sal] = await Promise.all([get('/api/q/periodos'), get('/api/q/filtros'), get('/api/q/salud')]);
  const corrida = sal.rows[0];
  if (corrida) document.getElementById('salud').innerHTML = `Datos al ${esc(new Date(corrida.fin ?? corrida.inicio).toLocaleString('es-CO', { dateStyle: 'medium', timeStyle: 'short' }))}<br>Última corrida: ${esc(corrida.estado)}<br>Fuente: base ihungo-etl`;

  const periodos = per.rows;
  const f = fil.rows[0];
  const opts = (list, sel) => list.map(([v, t]) => `<option value="${esc(v)}" ${String(v) === sel ? 'selected' : ''}>${esc(t)}</option>`).join('');
  const defP = (periodos.find((p) => p.liq_completo && p.pedidos_completo) ?? periodos[0])?.mes;
  const sel = { p: url.get('p') ?? defP, cliente: url.get('cliente') ?? '', programa: url.get('programa') ?? '', regional: url.get('regional') ?? '', proveedor: url.get('proveedor') ?? '' };
  const lists = {
    cliente: ['Cliente', f.clientes.map((c) => [c.id, c.nombre])],
    programa: ['Programa', f.programas.map((c) => [c.id, c.nombre])],
    regional: ['Regional', f.regionales.sort().map((r) => [r, r])],
    proveedor: ['Proveedor', f.proveedores.map((p) => [p.id, p.nombre])],
  };
  const form = document.querySelector('form.filters');
  form.insertAdjacentHTML('afterbegin',
    `<label class="fl">Periodo<select name="p">${opts(periodos.map((p) => [p.mes, mLabel(p.mes) + (!p.pedidos_completo ? ' · parcial' : !p.liq_completo ? ' · liquidación parcial' : '')]), sel.p)}</select></label>`
    + filtros.map((k) => `<label class="fl">${lists[k][0]}<select name="${k}"><option value="">Todos</option>${opts(lists[k][1], sel[k])}</select></label>`).join(''));
  if (filtros.includes('proveedor')) form.insertAdjacentHTML('beforeend', '<p class="muted" id="nota-prov" hidden style="flex-basis:100%;text-align:right">Asignación de proveedor vigente aplicada a toda la historia; los PDV con dos proveedores cuentan en ambos.</p>');

  const run = async () => {
    document.querySelector('main').classList.add('loading');
    const fd = Object.fromEntries(new FormData(form));
    const i = Math.max(0, periodos.findIndex((p) => p.mes === fd.p));
    const periodo = periodos[i], prev = periodos[i + 1];
    const keep = Object.fromEntries(Object.entries(fd).filter(([k, v]) => v && (k === 'p' || filtros.includes(k))));
    history.replaceState(null, '', '?' + new URLSearchParams(keep));
    const nota = document.getElementById('nota-prov');
    if (nota) nota.hidden = !fd.proveedor;
    ctx = {
      periodo, prev, periodos,
      params: { desde: periodo.desde, hasta: periodo.hasta, ...Object.fromEntries(filtros.map((k) => [k, fd[k] || null])) },
    };
    ctx.label = mLabel(periodo.mes) + (!periodo.pedidos_completo ? ' (mes en curso, parcial)' : !periodo.liq_completo ? ' (liquidación parcial)' : '');
    document.querySelectorAll('[data-periodo]').forEach((el) => { el.textContent = ctx.label; });
    if (filtros.includes('cliente')) {
      // Grey out clients with no pedidos or liquidación in this month.
      const con = new Set((await q('clientes_periodo')).rows.map((r) => String(r.cliente_id)));
      form.querySelectorAll('select[name=cliente] option[value]:not([value=""])').forEach((o) => {
        o.disabled = !con.has(o.value) && !o.selected;
        o.textContent = o.textContent.replace(/ · sin datos$/, '') + (con.has(o.value) ? '' : ' · sin datos');
      });
    }
    const main = document.querySelector('main');
    try { await render(ctx); animar(main); } catch (e) { console.error(e); document.querySelector('main').insertAdjacentHTML('beforeend', `<p class="err">Error al consultar: ${esc(e.message)}</p>`); }
  };
  const runSafe = () => run().finally(() => document.querySelector('main').classList.remove('loading'));
  form.addEventListener('change', runSafe);
  form.addEventListener('submit', (e) => e.preventDefault());
  await runSafe();
}

// --- Motion ------------------------------------------------------------------
const quieto = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
/** Counts a formatted number ("$375 M", "34.837", "90,6 %") up from 0, keeping prefix, suffix and decimals. */
export function countUp(el, ms = 700) {
  const txt = el.textContent.trim(), m = txt.match(/^([^\d−-]*)([−-]?[\d.]+(?:,\d+)?)(.*)$/);
  if (!m || quieto()) return;
  const [, pre, num, post] = m, dec = (num.split(',')[1] ?? '').length, val = Number(num.replace(/\./g, '').replace(',', '.').replace('−', '-'));
  if (!Number.isFinite(val) || val === 0) return;
  const t0 = performance.now();
  const step = (t) => {
    const k = Math.min(1, (t - t0) / ms), e = 1 - (1 - k) ** 3;  // ease-out cubic
    el.textContent = k < 1 ? `${pre}${nf(val * e, dec)}${post}` : txt;  // end on the exact original text
    if (k < 1) requestAnimationFrame(step);
  };
  requestAnimationFrame(step);
}
/** After each render: stagger card entrances, count KPI numbers up, replay chart animations. */
export function animar(root) {
  root.classList.remove('anim'); void root.offsetWidth; root.classList.add('anim');  // reflow restarts CSS animations
  root.querySelectorAll('.card').forEach((c, i) => c.style.setProperty('--i', Math.min(i, 12)));
  root.querySelectorAll('svg rect, svg circle').forEach((m, i) => m.style.setProperty('--j', i % 24));
  root.querySelectorAll('.heat div').forEach((c, i) => c.style.setProperty('--j', i % 24));
  root.querySelectorAll('.kv').forEach((el) => countUp(el));
}

/** Same query for the previous month (for deltas). */
export const qPrev = (name) => (ctx.prev ? q(name, { desde: ctx.prev.desde, hasta: ctx.prev.hasta }) : Promise.resolve({ rows: [] }));

// --- Charts ------------------------------------------------------------------
/**
 * Grouped vertical bars. series: [{label, color, values[], parcial?[]}], cats: string[].
 * unit 'M' = pesos with the axis in millions, 'n' = plain counts. parcial[i] draws that bar faded and dashed.
 */
export function barsSVG(cats, series, { unit = 'M', hi = -1 } = {}) {
  const W = 640, H = 250, L = 50, B = 220, T = 20;
  const div = unit === 'M' ? 1e6 : 1, show = unit === 'M' ? fmt.M : fmt.n;
  const max = Math.max(1, ...series.flatMap((s) => s.values.map((v) => v ?? 0)));
  const step = 10 ** Math.floor(Math.log10(max / div / 4 || 1)) * div;
  const top = Math.ceil(max / step / 4) * step * 4 || 1;
  const y = (v) => B - ((B - T) * v) / top;
  const gw = (W - L - 10) / cats.length, bw = Math.min(28, (gw - 12) / series.length);
  let s = `<svg viewBox="0 0 ${W} ${H}" role="img" style="width:100%;height:auto" font-family="Poppins, sans-serif" font-size="11">`;
  for (let i = 0; i <= 4; i++) {
    const v = (top * i) / 4;
    s += `<line x1="${L}" x2="${W - 10}" y1="${y(v)}" y2="${y(v)}" stroke="${i ? '#2f3036' : '#45464f'}"/><text x="${L - 8}" y="${y(v) + 4}" fill="#858691" text-anchor="end">${nf(v / div)}</text>`;
  }
  cats.forEach((c, i) => {
    const x0 = L + gw * i + (gw - bw * series.length) / 2;
    series.forEach((se, j) => {
      const v = se.values[i];
      if (v == null) return;
      // Single series + hi: only the selected category keeps its color, the rest go neutral (one bar tells the story).
      const col = series.length === 1 && hi >= 0 && i !== hi ? '#45464f' : se.color;
      const p = se.parcial?.[i] ? ` fill-opacity="0.4" stroke="${col}" stroke-dasharray="3 3"` : '';
      s += `<rect x="${x0 + j * bw}" y="${y(v)}" width="${bw - 2}" height="${B - y(v)}" rx="4" fill="${col}"${p}><title>${esc(c)} · ${esc(se.label)} ${show(v)}${se.parcial?.[i] ? ' (parcial)' : ''}</title></rect>`;
    });
    s += `<text x="${L + gw * i + gw / 2}" y="240" fill="#9a9ba6" text-anchor="middle">${esc(c)}</text>`;
  });
  return s + '</svg>';
}

/**
 * Scatter plot. points: [{x, y, r?, label, hi?, tag?}] (hi = orange highlight, tag = direct label text).
 * opts: xLabel, yLabel, xFmt, yFmt, logX, refs: [{x} | {y} | {k}] target lines (k = slope through 0), corner (text, top-right).
 */
export function scatterSVG(points, { xLabel, yLabel, xFmt = fmt.n, yFmt = fmt.n, logX = false, refs = [], corner = '', yMax = Infinity } = {}) {
  const W = 460, H = 300, L = 58, R = 14, T = 16, B = 252;
  const pts = points.filter((p) => p.x != null && p.y != null && (!logX || p.x > 0));
  if (!pts.length) return '<p class="muted">Sin PDV con datos suficientes.</p>';
  const fx = (v) => (logX ? Math.log10(v) : v);
  // Padding never pushes a non-negative axis below 0 (or past a hard cap like 100 %).
  const ext = (vals, pad, cap = Infinity) => { const lo = Math.min(...vals), hi = Math.max(...vals), d = (hi - lo || Math.abs(hi) || 1) * pad; return [lo >= 0 ? Math.max(0, lo - d) : lo - d, Math.min(cap, hi + d)]; };
  const refX = refs.filter((r) => r.x != null).map((r) => fx(r.x)), refY = refs.filter((r) => r.y != null).map((r) => r.y);
  const [x0, x1] = logX ? (([a, b]) => [a - (b - a) * 0.06, b + (b - a) * 0.06])([Math.min(...pts.map((p) => fx(p.x))), Math.max(...pts.map((p) => fx(p.x)))]) : ext([...pts.map((p) => p.x), ...refs.filter((r) => r.x != null).map((r) => r.x)], 0.06), [y0, y1] = ext([...pts.map((p) => p.y), ...refY], 0.08, yMax);
  const sx = (v) => L + ((fx(v) - x0) / (x1 - x0)) * (W - L - R), sy = (v) => B - ((v - y0) / (y1 - y0)) * (B - T);
  const rMax = Math.max(...pts.map((p) => p.r ?? 1)), rad = (p) => (p.r == null ? 5 : 4 + 6 * Math.sqrt(p.r / rMax));
  let s = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(yLabel)} contra ${esc(xLabel)}" style="width:100%;height:auto" font-family="Poppins, sans-serif" font-size="10">`;
  for (let i = 0; i <= 4; i++) {  // recessive grid, 5 ticks per axis
    const yv = y0 + ((y1 - y0) * i) / 4, xv = x0 + ((x1 - x0) * i) / 4, xr = logX ? 10 ** xv : xv;
    s += `<line x1="${L}" x2="${W - R}" y1="${sy(yv)}" y2="${sy(yv)}" stroke="#2f3036"/><text x="${L - 6}" y="${sy(yv) + 3}" fill="#858691" text-anchor="end">${esc(yFmt(yv))}</text>`;
    s += `<text x="${L + ((W - L - R) * i) / 4}" y="${B + 14}" fill="#858691" text-anchor="middle">${esc(xFmt(xr))}</text>`;
  }
  s += `<line x1="${L}" x2="${W - R}" y1="${B}" y2="${B}" stroke="#45464f"/>`;
  s += `<text x="${(L + W - R) / 2}" y="${H - 6}" fill="#9a9ba6" text-anchor="middle">${esc(xLabel)}${logX ? ' (escala log)' : ''}</text>`;
  s += `<text transform="translate(12 ${(T + B) / 2}) rotate(-90)" fill="#9a9ba6" text-anchor="middle">${esc(yLabel)}</text>`;
  const clip = `<clipPath id="c${W}${pts.length}${Math.round(y1)}"><rect x="${L}" y="${T}" width="${W - L - R}" height="${B - T}"/></clipPath>`;
  s += clip;
  for (const r of refs) {  // dashed target lines with a direct label
    const st = 'stroke="#f28c00" stroke-opacity="0.7" stroke-dasharray="4 4"';
    if (r.x != null) s += `<line x1="${sx(r.x)}" x2="${sx(r.x)}" y1="${T}" y2="${B}" ${st}/><text x="${sx(r.x) + (sx(r.x) > W - 80 ? -4 : 4)}" y="${T + 10}" fill="#ffb45c" text-anchor="${sx(r.x) > W - 80 ? 'end' : 'start'}">${esc(r.label)}</text>`;
    if (r.y != null) s += `<line x1="${L}" x2="${W - R}" y1="${sy(r.y)}" y2="${sy(r.y)}" ${st}/><text x="${W - R - 4}" y="${sy(r.y) - 4}" fill="#ffb45c" text-anchor="end">${esc(r.label)}</text>`;
    if (r.k != null) {
      const xa = logX ? 10 ** x0 : Math.max(x0, 0), xb = logX ? 10 ** x1 : x1;
      s += `<line clip-path="url(#c${W}${pts.length}${Math.round(y1)})" x1="${sx(xa)}" x2="${sx(xb)}" y1="${sy(r.k * xa)}" y2="${sy(r.k * xb)}" ${st}/>`;
      s += `<text x="${W - R - 4}" y="${Math.max(T + 10, sy(r.k * xb) + 12)}" fill="#ffb45c" text-anchor="end">${esc(r.label)}</text>`;
    }
  }
  if (corner) s += `<text x="${W - R - 4}" y="${T + 22}" fill="#858691" text-anchor="end" font-style="italic">${esc(corner)}</text>`;
  const placed = [];  // direct labels skip spots already taken, so names never overlap
  // Highlighted points drawn last so they sit on top; 2px surface ring separates overlaps; wide transparent hit target.
  for (const p of [...pts].sort((a, b) => (a.hi === b.hi ? (b.r ?? 0) - (a.r ?? 0) : a.hi ? 1 : -1))) {
    const cx = sx(p.x), cy = sy(p.y), rr = rad(p);
    s += `<g><title>${esc(p.label)} · ${esc(xLabel)}: ${esc(xFmt(p.x))} · ${esc(yLabel)}: ${esc(yFmt(p.y))}</title>`
      + `<circle cx="${cx}" cy="${cy}" r="${rr}" fill="${p.hi ? '#f28c00' : '#6fb6e6'}" fill-opacity="${p.hi ? 1 : 0.75}" stroke="#232429" stroke-width="2"/>`
      + `<circle cx="${cx}" cy="${cy}" r="${Math.max(rr + 4, 9)}" fill="transparent"/></g>`;
    const right = cx <= W - 110, lx = right ? cx + rr + 3 : cx - rr - 3;
    if (p.tag && !placed.some(([px, py]) => Math.abs(px - lx) < 110 && Math.abs(py - cy) < 12) && placed.push([lx, cy])) s += `<text x="${lx}" y="${cy + 3}" fill="#e8e8ee" text-anchor="${right ? 'start' : 'end'}" paint-order="stroke" stroke="#232429" stroke-width="3">${esc(p.tag)}</text>`;
  }
  return s + '</svg>';
}

/** Progress ring toward a goal (higher is better). frac = value / goal, capped at 1. */
export function ring(frac, center, label, sub) {
  const R = 40, C = 2 * Math.PI * R, f = Math.max(0, Math.min(1, frac ?? 0)), id = `rg${Math.random().toString(36).slice(2, 8)}`;
  return `<div class="ring"><svg viewBox="0 0 104 104" width="112" height="112" role="img" aria-label="${esc(label)}: ${esc(center)}">`
    + `<defs><linearGradient id="${id}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1e90d6"/><stop offset="1" stop-color="#f28c00"/></linearGradient></defs>`
    + `<circle cx="52" cy="52" r="${R}" fill="none" stroke="#2c2d33" stroke-width="9"/>`
    + `<circle cx="52" cy="52" r="${R}" fill="none" stroke="url(#${id})" stroke-width="9" stroke-linecap="round" stroke-dasharray="${C * f} ${C}" transform="rotate(-90 52 52)" class="ring-arc" style="--len:${C * f}"/>`
    + `<text x="52" y="57" text-anchor="middle" fill="#f4f4f7" font-family="Poppins,sans-serif" font-size="17" font-weight="600">${esc(center)}</text></svg>`
    + `<span>${esc(label)}</span><span class="muted">${esc(sub)}</span></div>`;
}

/** Slice-and-dice treemap layout in percent units. items: [{v, ...}] sorted desc. */
export function treemap(items, x = 0, y = 0, w = 100, h = 100) {
  if (!items.length) return [];
  if (items.length === 1) return [{ ...items[0], x, y, w, h }];
  const total = items.reduce((a, b) => a + b.v, 0);
  let acc = 0, i = 0;
  while (i < items.length - 1 && acc + items[i].v <= total / 2) acc += items[i++].v;
  if (i === 0) { acc = items[0].v; i = 1; }
  const f = total ? acc / total : 0.5;
  const [a, b] = [items.slice(0, i), items.slice(i)];
  return w >= h
    ? [...treemap(a, x, y, w * f, h), ...treemap(b, x + w * f, y, w * (1 - f), h)]
    : [...treemap(a, x, y, w, h * f), ...treemap(b, x, y + h * f, w, h * (1 - f))];
}
export const tmBox = (r, inner, style) => `<div title="${esc(r.title ?? '')}" style="left:${r.x}%;top:${r.y}%;width:${r.w}%;height:${r.h}%;${style}">${inner}</div>`;

/** Horizontal bar rows. rows: [{n, v, txt, color}] */
export function hbars(rows, max = Math.max(...rows.map((r) => Math.abs(r.v ?? 0)), 1)) {
  return rows.map((r) => `<div class="hbar"><span>${esc(r.n)}</span><div class="bar"><div style="width:${(100 * Math.abs(r.v ?? 0)) / max}%;background:${r.color ?? '#f28c00'}"></div></div><span>${esc(r.txt)}</span></div>`).join('');
}

export function toCSV(rows) {
  if (!rows.length) return '';
  const cols = Object.keys(rows[0]);
  const cell = (v) => (v == null ? '' : /[",\n;]/.test(String(v)) ? `"${String(v).replace(/"/g, '""')}"` : String(v));
  return [cols.join(','), ...rows.map((r) => cols.map((c) => cell(r[c])).join(','))].join('\n');
}
export function download(name, text) {
  const a = Object.assign(document.createElement('a'), { href: URL.createObjectURL(new Blob(['\ufeff' + text], { type: 'text/csv' })), download: name });
  a.click(); URL.revokeObjectURL(a.href);
}

// --- Forecasts ---------------------------------------------------------------
const FC_SERIES = {
  pedidos: ['Pedidos entregados', (v) => fmt.n(v)], horas: ['Horas trabajadas', (v) => fmt.n(v)],
  liquidado: ['Liquidado', fmt.M], facturado: ['Facturado', fmt.M],
};
const dLabel = (iso, mensual) => { const [y, m, d] = iso.split('-'); return mensual ? `${MESES[m - 1]} '${y.slice(2)}` : `${+d} ${MESES[m - 1]}`; };

/** History line + forecast line with 80 % and 95 % bands. hist: [{fecha, y}], fc: [{fecha, yhat, lo80, hi80, lo95, hi95}]. */
export function forecastSVG(hist, fc, { yFmt = fmt.n, mensual = false } = {}) {
  const W = 640, H = 250, L = 58, R = 12, T = 14, B = 218;
  const n = hist.length + fc.length, top = Math.max(1, ...hist.map((p) => p.y), ...fc.map((p) => p.hi95)) * 1.05;
  const sx = (i) => L + (i / Math.max(1, n - 1)) * (W - L - R), sy = (v) => B - ((B - T) * v) / top;
  const line = (pts) => pts.map(([i, v], k) => `${k ? 'L' : 'M'}${sx(i).toFixed(1)},${sy(v).toFixed(1)}`).join('');
  const h0 = hist.length - 1, fi = fc.map((_, k) => hist.length + k);
  const band = (lo, hi) => line([[h0, hist[h0]?.y ?? 0], ...fc.map((p, k) => [fi[k], p[hi]])]) + fc.map((p, k) => [fi[k], p[lo]]).reverse().map(([i, v]) => `L${sx(i).toFixed(1)},${sy(v).toFixed(1)}`).join('') + 'Z';
  let s = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Historia y pronóstico con intervalos de 80 y 95 %" style="width:100%;height:auto" font-family="Poppins, sans-serif" font-size="10">`;
  for (let i = 0; i <= 4; i++) s += `<line x1="${L}" x2="${W - R}" y1="${sy((top * i) / 4)}" y2="${sy((top * i) / 4)}" stroke="${i ? '#2f3036' : '#45464f'}"/><text x="${L - 6}" y="${sy((top * i) / 4) + 3}" fill="#858691" text-anchor="end">${esc(yFmt((top * i) / 4))}</text>`;
  const all = [...hist.map((p) => p.fecha), ...fc.map((p) => p.fecha)], every = Math.max(1, Math.round(n / 7));
  all.forEach((f, i) => { if (i % every === 0) s += `<text x="${sx(i)}" y="${B + 16}" fill="#858691" text-anchor="middle">${esc(dLabel(f, mensual))}</text>`; });
  if (fc.length) {
    s += `<path d="${band('lo95', 'hi95')}" fill="#f28c00" fill-opacity="0.14"/><path d="${band('lo80', 'hi80')}" fill="#f28c00" fill-opacity="0.28"/>`;
    s += `<line x1="${sx(h0)}" x2="${sx(h0)}" y1="${T}" y2="${B}" stroke="#45464f" stroke-dasharray="3 3"/><text x="${sx(h0) + (sx(h0) > W - 90 ? -4 : 4)}" y="${T + 10}" fill="#9a9ba6" text-anchor="${sx(h0) > W - 90 ? 'end' : 'start'}">Pronóstico</text>`;
  }
  s += `<path d="${line(hist.map((p, i) => [i, p.y]))}" fill="none" stroke="#6fb6e6" stroke-width="1.6"/>`;
  if (fc.length) s += `<path d="${line([[h0, hist[h0]?.y ?? 0], ...fc.map((p, k) => [fi[k], p.yhat])])}" fill="none" stroke="#f28c00" stroke-width="2" stroke-dasharray="5 3"/>`;
  const wd = (W - L - R) / Math.max(1, n - 1);  // invisible hover columns carry the tooltip for each point
  hist.forEach((p, i) => { s += `<rect x="${sx(i) - wd / 2}" y="${T}" width="${wd}" height="${B - T}" fill="transparent"><title>${esc(p.fecha)} · real ${esc(yFmt(p.y))}</title></rect>`; });
  fc.forEach((p, k) => { s += `<rect x="${sx(fi[k]) - wd / 2}" y="${T}" width="${wd}" height="${B - T}" fill="transparent"><title>${esc(p.fecha)} · pronóstico ${esc(yFmt(p.yhat))} · 80 %: ${esc(yFmt(p.lo80))}–${esc(yFmt(p.hi80))} · 95 %: ${esc(yFmt(p.lo95))}–${esc(yFmt(p.hi95))}</title></rect>`; });
  return s + '</svg>';
}

/** Fills el (a .card) with the forecast of serie under the current filters (+ overrides, e.g. {pdv}). Not awaited by pages: fits can take seconds. */
export async function pronostico(el, serie, over = {}) {
  const [titulo, yFmt] = FC_SERIES[serie];
  const p = { ...ctx.params, ...over };
  delete p.desde; delete p.hasta;  // forecasts always start after the latest loaded data, whatever month is shown
  const qs = new URLSearchParams(Object.entries(p).filter(([, v]) => v != null && v !== ''));
  const key = `${serie}?${qs}`;
  el.dataset.fc = key;
  el.innerHTML = `<div class="row"><h2>Pronóstico · ${esc(titulo)}</h2></div><p class="muted">Ajustando modelos…</p>`;
  let r;
  try { r = await get(`/api/forecast/${key}`); } catch (e) { r = { pendiente: e.message }; }
  if (el.dataset.fc !== key) return;  // filters changed while this was fitting
  if (r.pendiente) {
    el.innerHTML = `<div class="row"><h2>Pronóstico · ${esc(titulo)}</h2></div><div class="pend"><strong>Sin pronóstico</strong><span>${esc(r.pendiente)}</span></div>`;
    return;
  }
  const mensual = r.freq === 'MS', total = r.fc.reduce((a, x) => a + x.yhat, 0);
  const mejora = r.mase_naive ? Math.round(100 * (1 - r.mase / r.mase_naive)) : 0;
  const naive = r.modelo === 'Ingenuo estacional';
  el.innerHTML = `<div class="row"><div><h2>Pronóstico · ${esc(titulo)}</h2><span class="muted">${mensual ? 'Próximos 2 meses' : 'Próximas 8 semanas'} desde ${esc(dLabel(r.fc[0].fecha, mensual))} · total esperado ${esc(yFmt(total))}</span></div><span class="chip ola">${esc(r.modelo)}</span></div>`
    + forecastSVG(r.hist, r.fc, { yFmt, mensual })
    + `<div class="legend"><span><span class="sw" style="background:#6fb6e6"></span>Real</span><span><span class="sw" style="background:#f28c00"></span>Pronóstico</span><span><span class="sw" style="background:rgba(242,140,0,.45)"></span>Intervalo 80 %</span><span><span class="sw" style="background:rgba(242,140,0,.2)"></span>Intervalo 95 %</span></div>`
    + `<p class="muted">${naive ? 'Ningún modelo le ganó a repetir la última temporada (ingenuo estacional), así que se muestra ese.' : `Error ${mejora} % menor que repetir la última temporada (ingenuo).`}`
    + ` En la validación con datos pasados, el valor real cayó dentro de la banda de 80 % el ${Math.round(100 * r.cobertura80)} % de las veces${r.cobertura80 > 0.9 ? ' (banda conservadora)' : r.cobertura80 < 0.7 ? ' (banda optimista: tómala con cautela)' : ''}.</p>`;
}
