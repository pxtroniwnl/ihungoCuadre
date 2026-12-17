-- Q7 · mediana por etapa; tipo_orden NULL row = total.
SELECT f.tipo_orden, GROUPING(f.tipo_orden) = 1 AS es_total, count(*) AS pedidos,
  percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM f.ts_creacion_wuala - f.ts_creacion_cliente) / 60) AS integracion_min,
  percentile_cont(0.9) WITHIN GROUP (ORDER BY extract(epoch FROM f.ts_creacion_wuala - f.ts_creacion_cliente) / 60) AS integracion_p90,
  percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM f.ts_fin_picking - f.ts_inicio_picking) / 60) AS alistamiento_min,
  percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM f.ts_inicio_tracking - f.ts_fin_picking) / 60) AS espera_despacho_min,
  percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM f.ts_fin_tracking - f.ts_inicio_tracking) / 60) AS ruta_min,
  percentile_cont(0.5) WITHIN GROUP (ORDER BY f.minutos_totales) AS total_p50,
  percentile_cont(0.9) WITHIN GROUP (ORDER BY f.minutos_totales) AS total_p90
FROM dw.fact_pedido f
WHERE NOT f.es_cancelado AND f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text))
GROUP BY GROUPING SETS ((f.tipo_orden), ())
ORDER BY es_total DESC, pedidos DESC;
