# Cuadre · dashboard de ihungo

Dashboard (FastAPI + HTML/JS) sobre el data warehouse `ihungo_dw` en PostgreSQL. Diseño basado en el artifact "ihungo Cuadre"; queries Q1–Q11 en `src/cuadre/sql/`.

```bash
cp .env.example .env        # set DATABASE_URL (read-only role)
uv sync
uv run uvicorn cuadre.app:app --host 127.0.0.1 --port 8765
# http://127.0.0.1:8765
uv run --env-file .env pytest
```

- Add a chart: drop a `.sql` file in `src/cuadre/sql/` (params `%(desde)s`, `%(hasta)s`, `%(cliente)s`, `%(programa)s`, `%(regional)s`) and call `q('<file>')` from the page.
- Connection is forced read-only (`default_transaction_read_only`) and queries never select cédula or nombre.
- Pending in the ETL: `dw.fact_facturacion` (margin), `dw.dim_ciudad` (map), `dw.meta_kpi` (goals, hardcoded in `web/js/common.js`).
