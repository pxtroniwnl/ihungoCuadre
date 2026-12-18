-- shortcut: proveedor filter uses the current dw.pdv_proveedor mapping for all history (vigente_desde is the load date); respect vigencia once the ETL loads real dates. 0 = sin proveedor.
-- Q11 · capacidad por regional (all shifts) + pedidos por hora (DOMICILIARIO shifts only).
WITH t AS (
  SELECT coalesce(p.regional, 'SIN REGIONAL') AS regional,
         sum(f.horas_programadas) AS programadas, sum(f.horas_ejecutadas) AS ejecutadas,
         sum(f.horas_ejecutadas) FILTER (WHERE f.tipo_disponibilidad = 'APOYO') AS apoyo,
         sum(f.horas_de_mas) AS horas_de_mas,
         sum(f.horas_ejecutadas) FILTER (WHERE s.rol = 'DOMICILIARIO') AS ejecutadas_dom
  FROM dw.fact_turno f JOIN dw.dim_pdv p USING (pdv_id) JOIN dw.dim_servicio s USING (servicio_id)
  WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s) AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int)) GROUP BY 1),
ped AS (
  SELECT coalesce(p.regional, 'SIN REGIONAL') AS regional, count(*) AS pedidos
  FROM dw.fact_pedido f JOIN dw.dim_pdv p USING (pdv_id)
  WHERE NOT f.es_cancelado AND f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s) AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int)) GROUP BY 1)
SELECT t.regional, t.programadas, t.ejecutadas,
       round(100 * t.ejecutadas / nullif(t.programadas, 0), 1) AS cumplimiento_turnos,
       round(100 * t.apoyo / nullif(t.ejecutadas, 0), 1) AS apoyo_pct,
       t.horas_de_mas, t.ejecutadas_dom, ped.pedidos,
       round(ped.pedidos / nullif(t.ejecutadas_dom, 0), 2) AS pedidos_por_hora  -- delivery hours only
FROM t LEFT JOIN ped USING (regional)
ORDER BY cumplimiento_turnos DESC NULLS LAST;
