-- Q2 · facturado vs pagado for the quincenas of the last ~90 days up to :hasta. Order by date, never by label.
WITH q AS (
  SELECT fecha_id, quincena_inicio, quincena_corte FROM dw.dim_fecha
  WHERE quincena_inicio BETWEEN %(hasta)s::date - 90 AND %(hasta)s::date),
fac AS (SELECT q.quincena_inicio, sum(f.valor) AS v FROM dw.fact_facturacion f JOIN q USING (fecha_id)
  WHERE true AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) GROUP BY 1),
pag AS (SELECT q.quincena_inicio, sum(f.valor_pagado) AS v FROM dw.fact_liquidacion f JOIN q USING (fecha_id)
  WHERE true AND (%(cliente)s::int IS NULL OR f.cliente_id = %(cliente)s::int)
  AND (%(programa)s::int IS NULL OR f.programa_id = %(programa)s::int)
  AND (%(regional)s::text IS NULL OR f.pdv_id IN (SELECT pdv_id FROM dw.dim_pdv WHERE coalesce(regional, 'SIN REGIONAL') = %(regional)s::text)) GROUP BY 1)
SELECT qq.quincena_inicio, qq.quincena_corte, fac.v AS facturado, pag.v AS pagado
FROM (SELECT DISTINCT quincena_inicio, quincena_corte FROM q) qq
LEFT JOIN fac USING (quincena_inicio) LEFT JOIN pag USING (quincena_inicio)
ORDER BY qq.quincena_inicio;
