-- shortcut: proveedor filter uses the current dw.pdv_proveedor mapping for all history (vigente_desde is the load date); respect vigencia once the ETL loads real dates. 0 = sin proveedor.
-- Q14 · daily series up to hasta (whole history) for the forecasts, plus the last loaded day of each fact.
-- Extra filter %(pdv)s: codigo_pdv (e.g. '103'); used by the PDV profile in Detalle.
WITH flt AS (
  SELECT pdv_id FROM dw.dim_pdv
  WHERE (%(regional)s::text IS NULL OR coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)
    AND (%(pdv)s::text IS NULL OR codigo_pdv = %(pdv)s::text)
    AND (%(proveedor)s::int IS NULL OR pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int))),
d AS (SELECT fecha_id, fecha FROM dw.dim_fecha WHERE %(hasta)s::date IS NULL OR fecha <= %(hasta)s::date),
ped AS (SELECT d.fecha, count(*) AS v FROM dw.fact_pedido f JOIN d USING (fecha_id) WHERE NOT f.es_cancelado AND f.pdv_id IN (SELECT pdv_id FROM flt)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int) AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int) GROUP BY 1),
hor AS (SELECT d.fecha, sum(f.horas_ejecutadas) AS v FROM dw.fact_turno f JOIN d USING (fecha_id) WHERE f.pdv_id IN (SELECT pdv_id FROM flt)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int) AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int) GROUP BY 1),
liq AS (SELECT d.fecha, sum(f.valor_pagado) AS v FROM dw.fact_liquidacion f JOIN d USING (fecha_id) WHERE f.pdv_id IN (SELECT pdv_id FROM flt)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int) AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int) GROUP BY 1),
fac AS (SELECT d.fecha, sum(f.valor) AS v FROM dw.fact_facturacion f JOIN d USING (fecha_id) WHERE f.pdv_id IN (SELECT pdv_id FROM flt)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int) AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int) GROUP BY 1),
lim AS (SELECT (SELECT fecha FROM dw.dim_fecha WHERE fecha_id = (SELECT max(fecha_id) FROM dw.fact_pedido)) AS fin_pedidos,
               (SELECT fecha FROM dw.dim_fecha WHERE fecha_id = (SELECT max(fecha_id) FROM dw.fact_turno)) AS fin_horas,
               (SELECT fecha FROM dw.dim_fecha WHERE fecha_id = (SELECT max(fecha_id) FROM dw.fact_liquidacion)) AS fin_liquidado,
               (SELECT fecha FROM dw.dim_fecha WHERE fecha_id = (SELECT max(fecha_id) FROM dw.fact_facturacion)) AS fin_facturado)
SELECT fecha, ped.v AS pedidos, hor.v AS horas, liq.v AS liquidado, fac.v AS facturado, lim.*
FROM ped FULL JOIN hor USING (fecha) FULL JOIN liq USING (fecha) FULL JOIN fac USING (fecha) CROSS JOIN lim
ORDER BY fecha;
