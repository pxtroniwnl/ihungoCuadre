-- shortcut: proveedor filter uses the current dw.pdv_proveedor mapping for all history (vigente_desde is the load date); respect vigencia once the ETL loads real dates. 0 = sin proveedor.
-- Q6 · rentabilidad por cliente y programa. Facturado NULL until fact_facturacion loads (ola 2).
WITH cobro AS (SELECT f.cliente_id, f.programa_id, sum(f.valor) AS facturado FROM dw.fact_facturacion f
  WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s) AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int)) GROUP BY 1, 2),
pago AS (SELECT f.cliente_id, f.programa_id, sum(f.valor_pagado) AS pagado FROM dw.fact_liquidacion f
  WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s) AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int)) GROUP BY 1, 2),
ped AS (SELECT f.cliente_id, f.programa_id, count(*) AS pedidos FROM dw.fact_pedido f
  WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s) AND NOT f.es_cancelado AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int)) GROUP BY 1, 2),
x AS (
  SELECT cliente_id, programa_id, cobro.facturado AS facturado, pago.pagado, ped.pedidos
  FROM cobro FULL JOIN pago USING (cliente_id, programa_id) FULL JOIN ped USING (cliente_id, programa_id))
SELECT coalesce(c.marca, c.comercio) AS cliente, pr.programa, x.facturado, x.pagado,
       x.facturado - x.pagado AS margen,
       round(100 * (x.facturado - x.pagado) / nullif(x.facturado, 0), 1) AS margen_pct,
       x.pedidos,
       round((x.facturado - x.pagado) / nullif(x.pedidos, 0)) AS margen_por_pedido
FROM x JOIN dw.dim_cliente c USING (cliente_id) JOIN dw.dim_programa pr USING (programa_id)
WHERE coalesce(x.facturado, 0) > 0 OR coalesce(x.pagado, 0) > 0
ORDER BY margen_pct DESC NULLS LAST;
