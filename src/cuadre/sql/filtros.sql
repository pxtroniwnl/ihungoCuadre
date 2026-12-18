SELECT
  (SELECT json_agg(json_build_object('id', cliente_id, 'nombre', coalesce(marca, comercio)) ORDER BY comercio)
     FROM dw.dim_cliente WHERE cliente_id > 0) AS clientes,
  (SELECT json_agg(json_build_object('id', programa_id, 'nombre', programa) ORDER BY programa)
     FROM dw.dim_programa WHERE programa_id > 0) AS programas,
  (SELECT json_agg(DISTINCT coalesce(regional, 'SIN REGIONAL')) FROM dw.dim_pdv) AS regionales,
  (SELECT json_agg(json_build_object('id', proveedor_id, 'nombre', proveedor) ORDER BY proveedor)::jsonb
     || jsonb_build_array(jsonb_build_object('id', 0, 'nombre', 'Sin proveedor')) FROM dw.dim_proveedor) AS proveedores;
