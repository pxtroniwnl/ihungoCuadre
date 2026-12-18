-- shortcut: proveedor filter uses the current dw.pdv_proveedor mapping for all history (vigente_desde is the load date); respect vigencia once the ETL loads real dates. 0 = sin proveedor.
-- Composición del pago (Detalle). The base pay of a row is either its horas or its pedidos value, never both
-- (GARANTIZADO pays max(horas, pedidos), PRODUCCION pays pedidos), so we attribute the base to whichever matches.
WITH x AS (
  SELECT f.*, coalesce(f.valor_pagado, 0) - coalesce(f.valor_especiales, 0) - coalesce(f.valor_km_adicional, 0)
              + coalesce(f.valor_descuentos, 0) AS base
  FROM dw.fact_liquidacion f
  WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
    AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int)))
SELECT sum(base) FILTER (WHERE abs(base - coalesce(valor_horas, 0)) <= abs(base - coalesce(valor_pedidos, 0))) AS horas,
       sum(base) FILTER (WHERE abs(base - coalesce(valor_horas, 0)) > abs(base - coalesce(valor_pedidos, 0))) AS pedidos,
       sum(valor_especiales) AS especiales, sum(valor_km_adicional) AS km_adicional, -sum(valor_descuentos) AS descuentos,
       sum(valor_pagado) AS pagado,
       round(sum(valor_pagado) / nullif(count(DISTINCT (asociado_id, fecha_id)), 0)) AS pago_asociado_dia
FROM x;
