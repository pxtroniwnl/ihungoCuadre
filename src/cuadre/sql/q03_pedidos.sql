-- Q3 · pedidos, promesa, cancelación, transferidos.
SELECT count(*) FILTER (WHERE NOT f.es_cancelado) AS entregados,
       round(100.0 * count(*) FILTER (WHERE NOT f.es_cancelado AND f.ts_fin_tracking <= f.ts_promesa)
             / nullif(count(*) FILTER (WHERE NOT f.es_cancelado AND f.ts_promesa IS NOT NULL), 0), 1) AS promesa_pct,
       round(100.0 * count(*) FILTER (WHERE f.es_cancelado) / nullif(count(*), 0), 1) AS cancelacion_pct,
       round(100.0 * count(*) FILTER (WHERE f.es_transferido) / nullif(count(*), 0), 1) AS transferidos_pct
FROM dw.fact_pedido f
WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text));
