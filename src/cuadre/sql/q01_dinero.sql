-- shortcut: proveedor filter uses the current dw.pdv_proveedor mapping for all history (vigente_desde is the load date); respect vigencia once the ETL loads real dates. 0 = sin proveedor.
-- Q1 · money cards. Facturado comes only from fact_facturacion (ola 2): NULL until loaded, never a fake proxy.
-- cobro_pedidos is shown apart, with its coverage (few pedidos carry valor_a_cobrar today).
WITH fact AS (
  SELECT sum(f.valor) AS facturado FROM dw.fact_facturacion f
  WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int))),
pago AS (
  SELECT sum(f.valor_pagado) AS pagado, count(DISTINCT f.asociado_id) AS asociados_liq FROM dw.fact_liquidacion f
  WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int))),
ped AS (
  SELECT count(*) FILTER (WHERE NOT f.es_cancelado) AS entregados,
         sum(f.valor_a_cobrar) FILTER (WHERE NOT f.es_cancelado) AS cobro_pedidos,
         count(f.valor_a_cobrar) FILTER (WHERE NOT f.es_cancelado) AS con_cobro
  FROM dw.fact_pedido f
  WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int))),
tur AS (  -- liquidación coverage: paid asociados vs asociados with a shift
  SELECT count(DISTINCT f.asociado_id) AS asociados_turno FROM dw.fact_turno f
  WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int))),
base AS (
  SELECT fact.facturado, ped.cobro_pedidos, pago.asociados_liq, tur.asociados_turno,
         round(100.0 * ped.con_cobro / nullif(ped.entregados, 0), 1) AS cobro_cobertura_pct, pago.pagado, ped.entregados
  FROM fact, pago, ped, tur)
SELECT facturado, cobro_pedidos, cobro_cobertura_pct, asociados_liq, asociados_turno, pagado,
       facturado - pagado AS margen,
       round(100 * (facturado - pagado) / nullif(facturado, 0), 1) AS margen_pct,
       entregados,
       round(pagado / nullif(entregados, 0)) AS costo_por_pedido,
       round((facturado - pagado) / nullif(entregados, 0)) AS margen_por_pedido
FROM base;
