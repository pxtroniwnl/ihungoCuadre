-- Composición del pago (Detalle). Asociado-día = one liquidación row.
SELECT sum(f.valor_horas) AS horas, sum(f.valor_pedidos) AS pedidos, sum(f.valor_especiales) AS especiales,
       sum(f.valor_km_adicional) AS km_adicional, -sum(f.valor_descuentos) AS descuentos,
       sum(f.valor_pagado) AS pagado, round(sum(f.valor_pagado) / nullif(count(DISTINCT (f.asociado_id, f.fecha_id)), 0)) AS pago_asociado_dia
FROM dw.fact_liquidacion f
WHERE f.fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)
  AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text));
