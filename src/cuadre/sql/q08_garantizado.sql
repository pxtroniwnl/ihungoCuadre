-- Q8 · sobrecosto por garantizado: total row (codigo_pdv NULL) + top 5 PDV.
WITH g AS (
  SELECT GROUPING(p.codigo_pdv) = 1 AS es_total, p.codigo_pdv, p.tienda, p.ciudad,
         -- Days = distinct asociado-día: one day can have several liquidación rows.
         round(100.0 * count(DISTINCT (f.asociado_id, f.fecha_id)) FILTER (WHERE f.definicion = 'GARANTIZADO')
               / nullif(count(DISTINCT (f.asociado_id, f.fecha_id)), 0), 1) AS dias_garantizado_pct,
         sum(f.valor_horas - f.valor_pedidos) FILTER (WHERE f.definicion = 'GARANTIZADO') AS sobrecosto
  FROM dw.fact_liquidacion f JOIN dw.dim_pdv p USING (pdv_id)
  WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
    AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text))
  GROUP BY GROUPING SETS ((p.codigo_pdv, p.tienda, p.ciudad), ()))
(SELECT * FROM g WHERE es_total)
UNION ALL
(SELECT * FROM g WHERE NOT es_total ORDER BY sobrecosto DESC NULLS LAST LIMIT 5);
