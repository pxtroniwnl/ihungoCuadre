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
    p = next(x for x in periodos if x["liq_completo"])
    for name in SQL:
        r = client.get(f"/api/q/{name}", params={"desde": p["desde"], "hasta": p["hasta"]})
        assert r.status_code == 200, name
        assert isinstance(r.json()["rows"], list), name


@needs_db
def test_filters_narrow_results():
    p = next(x for x in client.get("/api/q/periodos").json()["rows"] if x["liq_completo"])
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
    p = next(x for x in client.get("/api/q/periodos").json()["rows"] if x["liq_completo"])
    base = {"desde": p["desde"], "hasta": p["hasta"]}
    pago = client.get("/api/q/q12_pago", params=base).json()["rows"][0]
    parts = sum(pago[k] or 0 for k in ("horas", "pedidos", "especiales", "km_adicional", "descuentos"))
    assert parts == pytest.approx(pago["pagado"], rel=1e-9)
    for row in client.get("/api/q/q08_garantizado", params=base).json()["rows"]:
        assert 0 <= row["dias_garantizado_pct"] <= 100


@needs_db
def test_periods_are_whole_contiguous_calendar_months():
    import calendar
    from datetime import date
    from itertools import pairwise

    meses = client.get("/api/q/periodos").json()["rows"]
    for m in meses:
        d, h = date.fromisoformat(m["desde"]), date.fromisoformat(m["hasta"])
        assert d.day == 1 and h == d.replace(day=calendar.monthrange(d.year, d.month)[1]), m
    for newer, older in pairwise(meses):
        assert date.fromisoformat(older["hasta"]).toordinal() + 1 == date.fromisoformat(newer["desde"]).toordinal()


@needs_db
def test_monthly_cards_match_monthly_series():
    m = next(x for x in client.get("/api/q/periodos").json()["rows"] if x["liq_completo"])
    base = {"desde": m["desde"], "hasta": m["hasta"]}
    card = client.get("/api/q/q01_dinero", params=base).json()["rows"][0]
    serie = client.get("/api/q/q02_serie", params=base).json()["rows"]
    row = next(r for r in serie if r["mes"] == m["mes"])
    assert row["liquidado"] == pytest.approx(card["pagado"])
    assert row["pedidos"] == card["entregados"]
    assert row["facturado"] == card["facturado"]  # both None until fact_facturacion loads
    # The 12-month series adds up to the liquidación of the whole range.
    first = next(r for r in client.get("/api/q/periodos").json()["rows"] if r["mes"] == serie[0]["mes"])
    total = client.get("/api/q/q01_dinero", params={"desde": first["desde"], "hasta": m["hasta"]}).json()["rows"][0]
    assert sum(r["liquidado"] or 0 for r in serie) == pytest.approx(total["pagado"] or 0)


@needs_db
def test_facturacion_does_not_cross_months():
    """Billing must be dated per day or per calendar month, or it can't be split by month."""
    from cuadre import db

    n = db.query(
        "SELECT count(*) AS n FROM dw.fact_facturacion "
        "WHERE date_trunc('month', periodo_inicio) <> date_trunc('month', periodo_fin)",
        {},
    )[0]["n"]
    assert n == 0, f"{n} fact_facturacion rows span two months"


@needs_db
def test_pdv_liquidado_adds_up_to_total():
    m = next(x for x in client.get("/api/q/periodos").json()["rows"] if x["liq_completo"])
    base = {"desde": m["desde"], "hasta": m["hasta"]}
    pdv = client.get("/api/q/q09_pdv", params=base).json()["rows"]
    total = client.get("/api/q/q01_dinero", params=base).json()["rows"][0]["pagado"]
    assert sum(r["liquidado"] or 0 for r in pdv) == pytest.approx(total)


@needs_db
def test_cities_add_up_to_total_pedidos():
    m = next(x for x in client.get("/api/q/periodos").json()["rows"] if x["liq_completo"])
    base = {"desde": m["desde"], "hasta": m["hasta"]}
    ciu = client.get("/api/q/q05_ciudades", params=base).json()["rows"]
    assert (
        sum(c["pedidos"] for c in ciu) == client.get("/api/q/q01_dinero", params=base).json()["rows"][0]["entregados"]
    )


@needs_db
def test_open_month_bajas_only_after_30_days_without_turno():
    from cuadre import db

    m = client.get("/api/q/periodos").json()["rows"][0]  # newest month, usually still open
    bajas = client.get("/api/q/q13_rotacion", params={"desde": m["desde"], "hasta": m["hasta"]}).json()["rows"][0][
        "bajas"
    ]
    early = db.query(
        "SELECT count(*) AS n FROM dw.dim_asociado WHERE ultimo_turno BETWEEN %(d)s::date - 30 AND %(h)s::date - 30 "
        "AND ultimo_turno > (SELECT max(d.fecha) FROM dw.fact_turno f JOIN dw.dim_fecha d USING (fecha_id)) - 30",
        {"d": m["desde"], "h": m["hasta"]},
    )[0]["n"]
    total = db.query(
        "SELECT count(*) AS n FROM dw.dim_asociado WHERE ultimo_turno BETWEEN %(d)s::date - 30 AND %(h)s::date - 30",
        {"d": m["desde"], "h": m["hasta"]},
    )[0]["n"]
    assert bajas == total - early  # workers seen in the last 30 loaded days are not counted as gone


@needs_db
def test_stages_cover_creation_to_picking():
    m = next(x for x in client.get("/api/q/periodos").json()["rows"] if x["liq_completo"])
    t = client.get("/api/q/q07_etapas", params={"desde": m["desde"], "hasta": m["hasta"]}).json()["rows"][0]
    assert t["es_total"] and t["espera_alistamiento_min"] is not None
    assert 0 < t["con_espera_alistamiento"] <= t["pedidos"]


@needs_db
def test_pdv_metrics_add_up_to_totals():
    m = next(x for x in client.get("/api/q/periodos").json()["rows"] if x["liq_completo"])
    base = {"desde": m["desde"], "hasta": m["hasta"]}
    pdv = client.get("/api/q/q09_pdv", params=base).json()["rows"]
    o = client.get("/api/q/q03_pedidos", params=base).json()["rows"][0]
    cap = client.get("/api/q/q11_capacidad", params=base).json()["rows"]
    assert (
        sum(r["pedidos"] or 0 for r in pdv)
        == client.get("/api/q/q01_dinero", params=base).json()["rows"][0]["entregados"]
    )
    con = sum(r["con_promesa"] or 0 for r in pdv)
    assert sum((r["promesa_pct"] or 0) * (r["con_promesa"] or 0) for r in pdv) / con == pytest.approx(
        o["promesa_pct"], abs=0.1
    )
    assert sum(r["horas_dom"] or 0 for r in pdv) == pytest.approx(sum(c["ejecutadas_dom"] or 0 for c in cap), rel=1e-6)


def test_unknown_forecast_series_is_404():
    assert client.get("/api/forecast/drop_everything").status_code == 404


@needs_db
def test_forecast_endpoint_national_and_pdv():
    for params in ({}, {"pdv": "103"}):
        r = client.get("/api/forecast/pedidos", params=params)
        assert r.status_code == 200
        assert len(r.json()["fc"]) == 56, params
    assert "pendiente" in client.get("/api/forecast/pedidos", params={"pdv": "NO-EXISTE"}).json()


@needs_db
def test_proveedor_filter_narrows_results():
    assert {"id": 0, "nombre": "Sin proveedor"} in client.get("/api/q/filtros").json()["rows"][0]["proveedores"]
    p = next(x for x in client.get("/api/q/periodos").json()["rows"] if x["liq_completo"])
    base = {"desde": p["desde"], "hasta": p["hasta"]}
    todo = client.get("/api/q/q03_pedidos", params=base).json()["rows"][0]["entregados"]
    for proveedor in (2, 0):  # WUALA, sin proveedor
        n = client.get("/api/q/q03_pedidos", params={**base, "proveedor": proveedor}).json()["rows"][0]["entregados"]
        assert 0 < n < todo, proveedor
    assert len(client.get("/api/forecast/pedidos", params={"proveedor": 2}).json()["fc"]) == 56
