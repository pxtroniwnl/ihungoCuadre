-- Quincenas with pedidos loaded; con_pago = liquidación covers the whole quincena.
WITH lim AS (
  SELECT (SELECT max(d.fecha) FROM dw.dim_fecha d WHERE d.fecha_id = (SELECT max(fecha_id) FROM dw.fact_pedido)) AS max_ped,
         (SELECT min(d.fecha) FROM dw.dim_fecha d WHERE d.fecha_id = (SELECT min(fecha_id) FROM dw.fact_pedido)) AS min_ped,
         (SELECT max(d.fecha) FROM dw.dim_fecha d WHERE d.fecha_id = (SELECT max(fecha_id) FROM dw.fact_liquidacion)) AS max_liq)
SELECT q.quincena_corte, q.quincena_inicio AS desde, q.quincena_fin AS hasta,
       q.quincena_fin <= lim.max_liq AS con_pago
FROM (SELECT DISTINCT quincena_corte, quincena_inicio, quincena_fin FROM dw.dim_fecha) q, lim
WHERE q.quincena_inicio <= lim.max_ped AND q.quincena_fin >= lim.min_ped
ORDER BY q.quincena_inicio DESC;
