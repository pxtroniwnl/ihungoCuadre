"""FastAPI app: one generic endpoint runs the named, whitelisted SQL files in sql/."""

from datetime import date
from pathlib import Path

import psycopg
from fastapi import FastAPI, HTTPException
from fastapi.staticfiles import StaticFiles

from cuadre import db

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
) -> dict:
    if name not in SQL:
        raise HTTPException(404, f"Unknown query {name}")
    params = {"desde": desde, "hasta": hasta, "cliente": cliente, "programa": programa, "regional": regional}
    try:
        return {"rows": db.query(SQL[name], params)}
    except (psycopg.errors.UndefinedTable, psycopg.errors.UndefinedColumn) as e:
        # Model pieces not built yet (e.g. dw.dim_ciudad): the UI shows "pendiente" instead of failing.
        return {"rows": [], "pendiente": e.diag.message_primary}


app.mount("/", StaticFiles(directory=WEB, html=True), name="web")
