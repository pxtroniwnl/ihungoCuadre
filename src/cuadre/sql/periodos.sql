-- Calendar months with pedidos loaded. Each source has its own completeness flag:
-- liquidación stops earlier than pedidos, so a month can be complete for one and partial for the other.
WITH lim AS (
  SELECT (SELECT d.fecha FROM dw.dim_fecha d WHERE d.fecha_id = (SELECT min(fecha_id) FROM dw.fact_pedido)) AS min_ped,
         (SELECT d.fecha FROM dw.dim_fecha d WHERE d.fecha_id = (SELECT max(fecha_id) FROM dw.fact_pedido)) AS max_ped,
         (SELECT d.fecha FROM dw.dim_fecha d WHERE d.fecha_id = (SELECT max(fecha_id) FROM dw.fact_liquidacion)) AS max_liq),
m AS (SELECT anio, mes, min(fecha) AS desde, max(fecha) AS hasta FROM dw.dim_fecha WHERE fecha_id > 0 GROUP BY 1, 2)
SELECT to_char(m.desde, 'YYYY-MM') AS mes, m.desde, m.hasta,
       lim.max_ped >= m.hasta AS pedidos_completo,
       coalesce(lim.max_liq >= m.hasta, false) AS liq_completo
FROM m, lim
WHERE m.hasta >= lim.min_ped AND m.desde <= lim.max_ped
ORDER BY m.desde DESC;
