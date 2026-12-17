-- Rotación (Detalle): activos = with a turno in range; altas = first turno in range;
-- bajas = last turno 30+ days before the reference date, inside the range shifted 30 days back.
-- Reference = hasta, capped at the last loaded turno: otherwise an open month counts workers as gone.
SELECT
  (SELECT count(DISTINCT asociado_id) FROM dw.fact_turno
    WHERE fecha_id IN (SELECT fecha_id FROM dw.dim_fecha WHERE fecha BETWEEN %(desde)s AND %(hasta)s)) AS activos,
  (SELECT count(*) FROM dw.dim_asociado WHERE primer_turno BETWEEN %(desde)s AND %(hasta)s) AS altas,
  (SELECT count(*) FROM dw.dim_asociado
    WHERE ultimo_turno BETWEEN %(desde)s::date - 30
      AND least(%(hasta)s::date, (SELECT d.fecha FROM dw.dim_fecha d WHERE d.fecha_id = (SELECT max(fecha_id) FROM dw.fact_turno))) - 30) AS bajas;
