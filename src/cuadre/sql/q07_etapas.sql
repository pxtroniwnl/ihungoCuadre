-- shortcut: proveedor filter uses the current dw.pdv_proveedor mapping for all history (vigente_desde is the load date); respect vigencia once the ETL loads real dates. 0 = sin proveedor.
-- Q7 · mediana por etapa; tipo_orden NULL row = total.
-- Only valid intervals count: espera needs distinct timestamps (the source often copies fin_picking into
-- inicio_tracking), and totals outside 0–24 h or negative routes are excluded and counted.
SELECT f.tipo_orden, GROUPING(f.tipo_orden) = 1 AS es_total, count(*) AS pedidos,
  count(*) FILTER (WHERE f.ts_creacion_cliente IS NOT NULL) AS con_integracion,
  percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM f.ts_creacion_wuala - f.ts_creacion_cliente) / 60)
    FILTER (WHERE f.ts_creacion_wuala >= f.ts_creacion_cliente) AS integracion_min,
  percentile_cont(0.9) WITHIN GROUP (ORDER BY extract(epoch FROM f.ts_creacion_wuala - f.ts_creacion_cliente) / 60)
    FILTER (WHERE f.ts_creacion_wuala >= f.ts_creacion_cliente) AS integracion_p90,
  -- Creation -> start of picking: without it the stages skip ~half an hour of the total.
  percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM f.ts_inicio_picking - f.ts_creacion_wuala) / 60)
    FILTER (WHERE f.ts_inicio_picking >= f.ts_creacion_wuala) AS espera_alistamiento_min,
  count(*) FILTER (WHERE f.ts_inicio_picking >= f.ts_creacion_wuala) AS con_espera_alistamiento,
  percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM f.ts_fin_picking - f.ts_inicio_picking) / 60)
    FILTER (WHERE f.ts_fin_picking >= f.ts_inicio_picking) AS alistamiento_min,
  percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM f.ts_inicio_tracking - f.ts_fin_picking) / 60)
    FILTER (WHERE f.ts_inicio_tracking > f.ts_fin_picking) AS espera_despacho_min,
  count(*) FILTER (WHERE f.ts_inicio_tracking > f.ts_fin_picking) AS con_espera,
  percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM f.ts_fin_tracking - f.ts_inicio_tracking) / 60)
    FILTER (WHERE f.ts_fin_tracking >= f.ts_inicio_tracking) AS ruta_min,
  percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM f.ts_fin_tracking - f.ts_creacion_wuala) / 60)
    FILTER (WHERE f.ts_fin_tracking - f.ts_creacion_wuala BETWEEN interval '0' AND interval '24 hours') AS total_p50,
  percentile_cont(0.9) WITHIN GROUP (ORDER BY extract(epoch FROM f.ts_fin_tracking - f.ts_creacion_wuala) / 60)
    FILTER (WHERE f.ts_fin_tracking - f.ts_creacion_wuala BETWEEN interval '0' AND interval '24 hours') AS total_p90,
  count(*) FILTER (WHERE f.ts_fin_tracking - f.ts_creacion_wuala BETWEEN interval '0' AND interval '24 hours') AS con_total
FROM dw.fact_pedido f
WHERE NOT f.es_cancelado AND f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int))
GROUP BY GROUPING SETS ((f.tipo_orden), ())
ORDER BY es_total DESC, pedidos DESC;
