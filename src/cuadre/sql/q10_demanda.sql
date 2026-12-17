-- Q10 · pedidos por día de la semana y hora.
SELECT d.dia_semana, extract(hour FROM coalesce(f.ts_creacion_cliente, f.ts_creacion_wuala))::int AS hora,
       count(*) AS pedidos
FROM dw.fact_pedido f JOIN dw.dim_fecha d USING (fecha_id)
WHERE NOT f.es_cancelado AND d.fecha BETWEEN %(desde)s AND %(hasta)s
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text))
GROUP BY 1, 2;
