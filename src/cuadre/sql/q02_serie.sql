-- shortcut: proveedor filter uses the current dw.pdv_proveedor mapping for all history (vigente_desde is the load date); respect vigencia once the ETL loads real dates. 0 = sin proveedor.
-- Q2 · facturado, liquidado and pedidos per calendar month: the 12 months ending at the month of hasta.
-- Facts are dated per day, so each day lands in its own month (a 26-10 pay quincena is split across two months).
WITH lim AS (
  SELECT (SELECT d.fecha FROM dw.dim_fecha d WHERE d.fecha_id = (SELECT min(fecha_id) FROM dw.fact_pedido)) AS min_ped,
         (SELECT d.fecha FROM dw.dim_fecha d WHERE d.fecha_id = (SELECT max(fecha_id) FROM dw.fact_pedido)) AS max_ped,
         (SELECT d.fecha FROM dw.dim_fecha d WHERE d.fecha_id = (SELECT max(fecha_id) FROM dw.fact_liquidacion)) AS max_liq),
d AS (
  SELECT fecha_id, date_trunc('month', fecha)::date AS mes FROM dw.dim_fecha
  WHERE fecha BETWEEN (date_trunc('month', %(hasta)s::date) - interval '11 months')::date AND %(hasta)s::date),
fac AS (SELECT d.mes, sum(f.valor) AS v FROM dw.fact_facturacion f JOIN d USING (fecha_id) WHERE true AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int)) GROUP BY 1),
liq AS (SELECT d.mes, sum(f.valor_pagado) AS v FROM dw.fact_liquidacion f JOIN d USING (fecha_id) WHERE true AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int)) GROUP BY 1),
ped AS (SELECT d.mes, count(*) AS v FROM dw.fact_pedido f JOIN d USING (fecha_id) WHERE NOT f.es_cancelado AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int)) GROUP BY 1)
SELECT to_char(m.mes, 'YYYY-MM') AS mes, fac.v AS facturado, liq.v AS liquidado, ped.v AS pedidos,
       lim.max_ped >= (m.mes + interval '1 month - 1 day')::date AS pedidos_completo,
       coalesce(lim.max_liq >= (m.mes + interval '1 month - 1 day')::date, false) AS liq_completo
FROM (SELECT DISTINCT mes FROM d) m CROSS JOIN lim
LEFT JOIN fac USING (mes) LEFT JOIN liq USING (mes) LEFT JOIN ped USING (mes)
WHERE m.mes <= lim.max_ped AND (m.mes + interval '1 month - 1 day')::date >= lim.min_ped
ORDER BY m.mes;
