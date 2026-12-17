SELECT
  (SELECT json_agg(json_build_object('id', cliente_id, 'nombre', coalesce(marca, comercio)) ORDER BY comercio)
     FROM dw.dim_cliente WHERE cliente_id > 0) AS clientes,
  (SELECT json_agg(json_build_object('id', programa_id, 'nombre', programa) ORDER BY programa)
     FROM dw.dim_programa WHERE programa_id > 0) AS programas,
  (SELECT json_agg(DISTINCT coalesce(regional, 'SIN REGIONAL')) FROM dw.dim_pdv) AS regionales;
