-- Q3 · pedidos por hora (official view). The view has no cliente/programa ids, so only regional filters it.
SELECT round(sum(pedidos) / nullif(sum(coalesce(horas_ejecutadas, horas_pagadas)), 0), 2) AS pedidos_por_hora
FROM mart.vw_base_regresion
WHERE fecha BETWEEN %(desde)s AND %(hasta)s
  AND (%(regional)s::text IS NULL OR coalesce(regional, 'SIN REGIONAL') = %(regional)s::text);
