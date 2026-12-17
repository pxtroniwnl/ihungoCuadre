-- Clients with pedidos or liquidación in the selected month (to grey out empty filter options).
SELECT DISTINCT f.cliente_id FROM dw.fact_pedido f WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
UNION
SELECT DISTINCT f.cliente_id FROM dw.fact_liquidacion f WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s);
