import numpy as np
import pandas as pd

from cuadre import forecast


def _weekly(n=400, seed=0):
    rng = np.random.default_rng(seed)
    idx = pd.date_range("2025-01-01", periods=n, freq="D")
    y = 100 + 30 * np.sin(2 * np.pi * np.arange(n) / 7) + rng.normal(0, 5, n)
    return idx, y


def test_forecast_shape_bands_and_baseline():
    idx, y = _weekly()
    r = forecast.pronosticar(forecast.preparar(idx, y, idx[-1]))
    assert len(r["fc"]) == 56
    for p in r["fc"]:
        assert 0 <= p["lo95"] <= p["lo80"] <= p["yhat"] <= p["hi80"] <= p["hi95"]
    assert r["mase"] <= r["mase_naive"]
    assert 0 <= r["cobertura80"] <= 1


def test_short_history_is_pending():
    idx, y = _weekly(60)
    assert "pendiente" in forecast.pronosticar(forecast.preparar(idx, y, idx[-1]))


def test_prepare_drops_history_before_long_gap_and_fills_short_gaps():
    idx = pd.to_datetime(["2025-01-01", "2025-01-02", "2025-03-01", "2025-03-03"])
    s = forecast.preparar(idx, [5, 5, 7, 9], "2025-03-04")
    assert s.index[0] == pd.Timestamp("2025-03-01")
    assert s.tolist() == [7, 0, 9, 0]


def test_prepare_monthly_drops_incomplete_last_month():
    idx = pd.to_datetime(["2025-01-10", "2025-01-25", "2025-02-10"])
    s = forecast.preparar(idx, [1, 2, 3], "2025-02-20", "MS")
    assert s.tolist() == [3]
