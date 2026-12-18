-- shortcut: proveedor filter uses the current dw.pdv_proveedor mapping for all history (vigente_desde is the load date); respect vigencia once the ETL loads real dates. 0 = sin proveedor.
-- Q3 · pedidos, promesa, cancelación, transferidos.
-- sin_marca_cancelacion: the source leaves es_cancelado empty in some months (jul, oct, dic 2026), so a zero rate is missing data.
-- es_transferido is only set on cancelled pedidos: it means "cancelado por transferencia".
SELECT count(*) FILTER (WHERE NOT f.es_cancelado) AS entregados,
       round(100.0 * count(*) FILTER (WHERE NOT f.es_cancelado AND f.ts_fin_tracking <= f.ts_promesa AND f.ts_promesa >= f.ts_creacion_wuala)
             / nullif(count(*) FILTER (WHERE NOT f.es_cancelado AND f.ts_promesa >= f.ts_creacion_wuala), 0), 1) AS promesa_pct,
       round(100.0 * count(*) FILTER (WHERE f.es_cancelado) / nullif(count(*), 0), 1) AS cancelacion_pct,
       round(100.0 * count(*) FILTER (WHERE f.es_transferido) / nullif(count(*), 0), 1) AS transferidos_pct,
       count(*) FILTER (WHERE f.es_cancelado) = 0 AND count(*) > 0 AS sin_marca_cancelacion
FROM dw.fact_pedido f
WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int));
