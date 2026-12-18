"""FastAPI app: one generic endpoint runs the named, whitelisted SQL files in sql/."""

from datetime import date, timedelta
from functools import lru_cache
from pathlib import Path

import psycopg
from fastapi import FastAPI, HTTPException
from fastapi.staticfiles import StaticFiles

from cuadre import db, forecast

SQL = {p.stem: p.read_text() for p in sorted((Path(__file__).parent / "sql").glob("*.sql"))}
WEB = Path(__file__).resolve().parents[2] / "web"

app = FastAPI(title="Cuadre")


@app.get("/api/sql")
def sql_texts() -> dict[str, str]:
    return SQL


@app.get("/api/q/{name}")
def run(
    name: str,
    desde: date | None = None,
    hasta: date | None = None,
    cliente: int | None = None,
    programa: int | None = None,
    regional: str | None = None,
    proveedor: int | None = None,
    pdv: str | None = None,
) -> dict:
    if name not in SQL:
        raise HTTPException(404, f"Unknown query {name}")
    params = {"desde": desde, "hasta": hasta, "cliente": cliente, "programa": programa, "regional": regional, "proveedor": proveedor, "pdv": pdv}
    try:
        return {"rows": db.query(SQL[name], params)}
    except (psycopg.errors.UndefinedTable, psycopg.errors.UndefinedColumn) as e:
        # Model pieces not built yet (e.g. dw.dim_ciudad): the UI shows "pendiente" instead of failing.
        return {"rows": [], "pendiente": e.diag.message_primary}


SERIES = {"pedidos": "D", "horas": "D", "liquidado": "D", "facturado": "MS"}  # facturado is billed per quincena


@lru_cache(maxsize=256)  # data only changes with the nightly ETL; restart the app to refresh
def _forecast(serie: str, hasta, cliente, programa, regional, proveedor, pdv) -> dict:
    params = {"desde": None, "hasta": hasta, "cliente": cliente, "programa": programa, "regional": regional, "proveedor": proveedor, "pdv": pdv}
    rows = db.query(SQL["q14_diaria"], params)
    if not rows:
        return {"pendiente": "Sin datos para este filtro"}
    fin = rows[0][f"fin_{serie}"]
    if fin is None:
        return {"pendiente": f"Sin datos de {serie} cargados"}
    # The last loaded day is a partial extract (e.g. 44 pedidos vs ~1200): forecast from the day before.
    fin = min(fin - timedelta(days=1), hasta) if hasta else fin - timedelta(days=1)
    freq = SERIES[serie]
    s = forecast.preparar([r["fecha"] for r in rows], [r[serie] for r in rows], fin, freq)
    return forecast.pronosticar(s, freq)


@app.get("/api/forecast/{serie}")
def forecast_endpoint(
    serie: str,
    hasta: date | None = None,
    cliente: int | None = None,
    programa: int | None = None,
    regional: str | None = None,
    proveedor: int | None = None,
    pdv: str | None = None,
) -> dict:
    if serie not in SERIES:
        raise HTTPException(404, f"Unknown series {serie}")
    return _forecast(serie, hasta, cliente, programa, regional, proveedor, pdv)


app.mount("/", StaticFiles(directory=WEB, html=True), name="web")
