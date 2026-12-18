-- shortcut: proveedor filter uses the current dw.pdv_proveedor mapping for all history (vigente_desde is the load date); respect vigencia once the ETL loads real dates. 0 = sin proveedor.
-- Q9 · indicadores por PDV. People only as counts.
WITH t AS (
  SELECT f.pdv_id, sum(f.horas_ejecutadas) AS horas, sum(f.horas_nocturnas) AS nocturnas,
         count(DISTINCT f.asociado_id) AS asociados, count(DISTINCT (f.asociado_id, f.fecha_id)) AS asociado_dias,
         sum(f.valor_total_horas) AS valor_horas,
         sum(f.horas_ejecutadas) FILTER (WHERE s.rol = 'DOMICILIARIO') AS horas_dom  -- delivery hours, as in q03_ph
  FROM dw.fact_turno f JOIN dw.dim_servicio s USING (servicio_id) WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s) AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int)) GROUP BY 1),
p AS (
  SELECT f.pdv_id, count(*) AS pedidos,
         count(*) FILTER (WHERE f.es_alta_demanda) AS alta, sum(f.km_recorridos) AS km,
         count(*) FILTER (WHERE f.km_adicionales > 0) AS con_km_adic,
         count(*) FILTER (WHERE f.ts_fin_tracking <= f.ts_promesa AND f.ts_promesa >= f.ts_creacion_wuala) AS a_tiempo,
         count(*) FILTER (WHERE f.ts_promesa >= f.ts_creacion_wuala) AS con_promesa
  FROM dw.fact_pedido f WHERE NOT f.es_cancelado AND f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s) AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int)) GROUP BY 1),
fac AS (SELECT f.pdv_id, sum(f.valor) AS facturado FROM dw.fact_facturacion f WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s) AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int)) GROUP BY 1),
liq AS (SELECT f.pdv_id, sum(f.valor_pagado) AS liquidado FROM dw.fact_liquidacion f WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s) AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int)) GROUP BY 1)
SELECT d.codigo_pdv, d.tienda, d.ciudad,
       (SELECT string_agg(pv.proveedor, ', ' ORDER BY pv.proveedor) FROM dw.pdv_proveedor x JOIN dw.dim_proveedor pv USING (proveedor_id)
         WHERE x.codigo_pdv = d.codigo_pdv) AS proveedores, fac.facturado, liq.liquidado, coalesce(d.regional, 'SIN REGIONAL') AS regional, d.es_virtual,
       t.horas, round(100 * t.nocturnas / nullif(t.horas, 0)) AS nocturnas_pct, t.asociados,
       round(p.pedidos::numeric / nullif(t.asociado_dias, 0), 1) AS pedidos_asociado_dia, p.pedidos,
       round(100.0 * p.alta / nullif(p.pedidos, 0)) AS alta_demanda_pct,
       round(p.km / nullif(p.pedidos, 0), 1) AS km_pedido,
       round(100.0 * p.con_km_adic / nullif(p.pedidos, 0)) AS km_adic_pct,
       round(t.valor_horas / nullif(t.horas, 0)) AS costo_hora,
       round(100.0 * p.a_tiempo / nullif(p.con_promesa, 0), 1) AS promesa_pct, p.con_promesa,
       t.horas_dom, round(p.pedidos / nullif(t.horas_dom, 0), 2) AS pedidos_por_hora,
       round(liq.liquidado / nullif(p.pedidos, 0)) AS costo_por_pedido
FROM t FULL JOIN p USING (pdv_id) FULL JOIN fac USING (pdv_id) FULL JOIN liq USING (pdv_id) JOIN dw.dim_pdv d USING (pdv_id)
ORDER BY t.horas DESC NULLS LAST;
