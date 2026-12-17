-- Rotación (Detalle): activos = with a turno in range; altas = first turno in range;
-- bajas = last turno 30+ days before :hasta but inside the range shifted 30 days back.
SELECT
  (SELECT count(DISTINCT asociado_id) FROM dw.fact_turno
    WHERE fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)) AS activos,
  (SELECT count(*) FROM dw.dim_asociado WHERE primer_turno BETWEEN %(desde)s AND %(hasta)s) AS altas,
  (SELECT count(*) FROM dw.dim_asociado
    WHERE ultimo_turno BETWEEN %(desde)s::date - 30 AND %(hasta)s::date - 30) AS bajas;
