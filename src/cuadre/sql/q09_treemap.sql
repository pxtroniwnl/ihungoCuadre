-- Q9 · pedidos por regional y tienda (UI groups the tail into "Otros").
SELECT coalesce(p.regional, 'SIN REGIONAL') AS regional, p.codigo_pdv, p.tienda,
       count(*) FILTER (WHERE NOT f.es_cancelado) AS pedidos
FROM dw.fact_pedido f JOIN dw.dim_pdv p USING (pdv_id)
WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text))
GROUP BY 1, 2, 3
ORDER BY pedidos DESC;
