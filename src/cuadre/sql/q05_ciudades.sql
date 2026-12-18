-- shortcut: proveedor filter uses the current dw.pdv_proveedor mapping for all history (vigente_desde is the load date); respect vigencia once the ETL loads real dates. 0 = sin proveedor.
-- Q5 · pedidos y promesa por ciudad. Map coordinates need dw.dim_ciudad (not built yet): table only.
-- Virtual PDVs have no real city: grouped in one row so the cities still add up to the total.
SELECT CASE WHEN coalesce(p.es_virtual, false) THEN 'PDV virtuales' ELSE p.ciudad END AS ciudad, coalesce(p.regional, 'SIN REGIONAL') AS regional,
       count(*) FILTER (WHERE NOT f.es_cancelado) AS pedidos,
       round(100.0 * count(*) FILTER (WHERE NOT f.es_cancelado AND f.ts_fin_tracking <= f.ts_promesa)
             / nullif(count(*) FILTER (WHERE NOT f.es_cancelado AND f.ts_promesa IS NOT NULL), 0), 1) AS promesa_pct
FROM dw.fact_pedido f JOIN dw.dim_pdv p USING (pdv_id)
WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) AND (%(proveedor)s::int IS NULL OR f.pdv_id IN (SELECT d.pdv_id FROM dw.dim_pdv d LEFT JOIN dw.pdv_proveedor x USING (codigo_pdv) WHERE coalesce(x.proveedor_id, 0) = %(proveedor)s::int))
GROUP BY 1, 2
ORDER BY pedidos DESC;
