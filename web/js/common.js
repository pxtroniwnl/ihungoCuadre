// Shared helpers for every Cuadre page: nav, filters, API, formatting, small SVG/HTML charts.

const PAGES = [
  ['index.html', 'Portada ejecutiva'],
  ['rentabilidad.html', 'Rentabilidad y clientes'],
  ['operacion.html', 'Operación y plataforma'],
  ['detalle.html', 'Detalle operativo'],
  ['consultas.html', 'Consultas a la base'],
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
 * filtros: subset of ['cliente', 'programa', 'regional'].
 */
export async function init({ page, filtros = [], render }) {
  const url = new URLSearchParams(location.search);
  const nav = document.querySelector('nav.nav');
  nav.innerHTML = `<div class="brand"><b>Cuadre</b><span>by ihungo</span></div>`
    + PAGES.map(([h, t]) => `<a href="${h}" ${h === page ? 'aria-current="page"' : ''}>${t}</a>`).join('')
    + `<div class="foot" id="salud">Fuente: base ihungo-etl</div>`;
  nav.addEventListener('click', (e) => { const a = e.target.closest('a'); if (a) a.href = a.getAttribute('href') + location.search; });

  const [per, fil, sal] = await Promise.all([get('/api/q/periodos'), get('/api/q/filtros'), get('/api/q/salud')]);
  const corrida = sal.rows[0];
  if (corrida) document.getElementById('salud').innerHTML = `Datos al ${esc(new Date(corrida.fin ?? corrida.inicio).toLocaleString('es-CO', { dateStyle: 'medium', timeStyle: 'short' }))}<br>Última corrida: ${esc(corrida.estado)}<br>Fuente: base ihungo-etl`;

  const periodos = per.rows;
  const f = fil.rows[0];
  const opts = (list, sel) => list.map(([v, t]) => `<option value="${esc(v)}" ${String(v) === sel ? 'selected' : ''}>${esc(t)}</option>`).join('');
  const defP = (periodos.find((p) => p.liq_completo && p.pedidos_completo) ?? periodos[0])?.mes;
  const sel = { p: url.get('p') ?? defP, cliente: url.get('cliente') ?? '', programa: url.get('programa') ?? '', regional: url.get('regional') ?? '' };
  const lists = {
    cliente: ['Cliente', f.clientes.map((c) => [c.id, c.nombre])],
    programa: ['Programa', f.programas.map((c) => [c.id, c.nombre])],
    regional: ['Regional', f.regionales.sort().map((r) => [r, r])],
  };
  const form = document.querySelector('form.filters');
  form.insertAdjacentHTML('afterbegin',
    `<label class="fl">Periodo<select name="p">${opts(periodos.map((p) => [p.mes, mLabel(p.mes) + (!p.pedidos_completo ? ' · parcial' : !p.liq_completo ? ' · liquidación parcial' : '')]), sel.p)}</select></label>`
    + filtros.map((k) => `<label class="fl">${lists[k][0]}<select name="${k}"><option value="">Todos</option>${opts(lists[k][1], sel[k])}</select></label>`).join(''));

  const run = async () => {
    const fd = Object.fromEntries(new FormData(form));
    const i = Math.max(0, periodos.findIndex((p) => p.mes === fd.p));
    const periodo = periodos[i], prev = periodos[i + 1];
    const keep = Object.fromEntries(Object.entries(fd).filter(([k, v]) => v && (k === 'p' || filtros.includes(k))));
    history.replaceState(null, '', '?' + new URLSearchParams(keep));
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
    try { await render(ctx); } catch (e) { console.error(e); document.querySelector('main').insertAdjacentHTML('beforeend', `<p class="err">Error al consultar: ${esc(e.message)}</p>`); }
  };
  form.addEventListener('change', run);
  form.addEventListener('submit', (e) => e.preventDefault());
  await run();
}

/** Same query for the previous month (for deltas). */
export const qPrev = (name) => (ctx.prev ? q(name, { desde: ctx.prev.desde, hasta: ctx.prev.hasta }) : Promise.resolve({ rows: [] }));

// --- Charts ------------------------------------------------------------------
/**
 * Grouped vertical bars. series: [{label, color, values[], parcial?[]}], cats: string[].
 * unit 'M' = pesos with the axis in millions, 'n' = plain counts. parcial[i] draws that bar faded and dashed.
 */
export function barsSVG(cats, series, { unit = 'M' } = {}) {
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
    s += `<line x1="${L}" x2="${W - 10}" y1="${y(v)}" y2="${y(v)}" stroke="${i ? '#1d3a78' : '#3a5a99'}"/><text x="${L - 8}" y="${y(v) + 4}" fill="#8fa3c8" text-anchor="end">${nf(v / div)}</text>`;
  }
  cats.forEach((c, i) => {
    const x0 = L + gw * i + (gw - bw * series.length) / 2;
    series.forEach((se, j) => {
      const v = se.values[i];
      if (v == null) return;
      const p = se.parcial?.[i] ? ` fill-opacity="0.4" stroke="${se.color}" stroke-dasharray="3 3"` : '';
      s += `<rect x="${x0 + j * bw}" y="${y(v)}" width="${bw - 2}" height="${B - y(v)}" rx="4" fill="${se.color}"${p}><title>${esc(c)} · ${esc(se.label)} ${show(v)}${se.parcial?.[i] ? ' (parcial)' : ''}</title></rect>`;
    });
    s += `<text x="${L + gw * i + gw / 2}" y="240" fill="#a9b8d6" text-anchor="middle">${esc(c)}</text>`;
  });
  return s + '</svg>';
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
  return rows.map((r) => `<div class="hbar"><span>${esc(r.n)}</span><div class="bar"><div style="width:${(100 * Math.abs(r.v ?? 0)) / max}%;background:${r.color ?? '#ef7322'}"></div></div><span>${esc(r.txt)}</span></div>`).join('');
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
