import os
import re

import pytest
from fastapi.testclient import TestClient

from cuadre.app import SQL, app

client = TestClient(app)
needs_db = pytest.mark.skipif(not os.environ.get("DATABASE_URL"), reason="DATABASE_URL not set")


def test_unknown_query_is_404():
    assert client.get("/api/q/drop_everything").status_code == 404


def test_bad_date_is_rejected():
    assert client.get("/api/q/q01_dinero?desde=hoy").status_code == 422


def test_no_query_reads_personal_data():
    for name, sql in SQL.items():
        code = re.sub(r"'[^']*'", "", sql)  # string literals (e.g. JSON keys) are not column reads
        assert not re.search(r"\b(cedula|nombre)\b", code), name


@needs_db
def test_every_query_runs_on_latest_paid_quincena():
    periodos = client.get("/api/q/periodos").json()["rows"]
    p = next(x for x in periodos if x["con_pago"])
    for name in SQL:
        r = client.get(f"/api/q/{name}", params={"desde": p["desde"], "hasta": p["hasta"]})
        assert r.status_code == 200, name
        assert isinstance(r.json()["rows"], list), name


@needs_db
def test_filters_narrow_results():
    p = next(x for x in client.get("/api/q/periodos").json()["rows"] if x["con_pago"])
    base = {"desde": p["desde"], "hasta": p["hasta"]}
    todo = client.get("/api/q/q03_pedidos", params=base).json()["rows"][0]["entregados"]
    costa = client.get("/api/q/q03_pedidos", params={**base, "regional": "COSTA"}).json()["rows"][0]["entregados"]
    assert 0 < costa < todo


@needs_db
def test_connection_is_read_only():
    from cuadre import db

    with pytest.raises(Exception, match="read-only"):
        db.query("CREATE TEMP TABLE x (a int)", {})


@needs_db
def test_money_parts_add_up_and_percentages_are_bounded():
    p = next(x for x in client.get("/api/q/periodos").json()["rows"] if x["con_pago"])
    base = {"desde": p["desde"], "hasta": p["hasta"]}
    pago = client.get("/api/q/q12_pago", params=base).json()["rows"][0]
    parts = sum(pago[k] or 0 for k in ("horas", "pedidos", "especiales", "km_adicional", "descuentos"))
    assert parts == pytest.approx(pago["pagado"], rel=1e-9)
    for row in client.get("/api/q/q08_garantizado", params=base).json()["rows"]:
        assert 0 <= row["dias_garantizado_pct"] <= 100
