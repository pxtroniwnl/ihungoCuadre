-- Q3 · pedidos por hora: delivered pedidos over hours worked by DOMICILIARIO shifts (alistadores don't deliver).
SELECT round(
  (SELECT count(*) FROM dw.fact_pedido f WHERE NOT f.es_cancelado AND f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s) AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)))::numeric
  / nullif((SELECT sum(f.horas_ejecutadas) FROM dw.fact_turno f JOIN dw.dim_servicio s USING (servicio_id)
            WHERE s.rol = 'DOMICILIARIO' AND f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s) AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text))), 0), 2) AS pedidos_por_hora;
