"""Time-series forecasts with prediction intervals, picked by rolling-origin backtest against a seasonal-naive baseline."""

import numpy as np
import pandas as pd
from statsforecast import StatsForecast
from statsforecast.models import MSTL, AutoARIMA, AutoETS, SeasonalNaive

LEVELS = [80, 95]
NAIVE = "Ingenuo estacional"
# freq, season length, horizon, backtest windows, minimum history (points)
CFG = {
    "D": {"season": 7, "h": 56, "windows": 3, "min_len": 180},
    "MS": {"season": 12, "h": 2, "windows": 3, "min_len": 24},
}
GAP_DIAS = 7  # an observed gap longer than this is missing data (e.g. unloaded quincenas), not zeros


def preparar(fechas, valores, fin, freq: str = "D") -> pd.Series:
    """Regular series up to fin: drops history before the last long gap, fills short gaps with 0."""
    s = pd.Series(valores, index=pd.to_datetime(list(fechas)), dtype=float).dropna()
    s = s[s.index <= pd.Timestamp(fin)].sort_index()
    if s.empty:
        return s
    if freq == "MS":
        s = s.resample("MS").sum()
        if pd.Timestamp(fin) < s.index[-1] + pd.offsets.MonthEnd(0):
            s = s.iloc[:-1]  # last month not fully loaded
        return s
    gaps = s.index.to_series().diff().dt.days
    if (gaps > GAP_DIAS).any():
        s = s[s.index >= gaps[gaps > GAP_DIAS].index[-1]]
    return s.reindex(pd.date_range(s.index[0], pd.Timestamp(fin), freq="D"), fill_value=0.0)


def _modelos(n: int, season: int, freq: str) -> list:
    ms = [SeasonalNaive(season, alias=NAIVE), AutoETS(season_length=season, alias="ETS")]
    if freq == "MS":  # shortcut: AutoARIMA takes ~20 s on 3 years of daily data and did not win; monthly only
        ms.append(AutoARIMA(season_length=season, alias="ARIMA"))
    if freq == "D" and n >= 2 * 365 + 56:
        ms.append(MSTL(season_length=[7, 365], trend_forecaster=AutoETS(model="ZZN"), alias="MSTL semanal+anual"))
    return ms


def pronosticar(serie: pd.Series, freq: str = "D") -> dict:
    c = CFG[freq]
    if len(serie) < c["min_len"] or serie.abs().sum() == 0:
        return {"pendiente": f"Historia insuficiente ({len(serie)} puntos, mínimo {c['min_len']})"}
    df = pd.DataFrame({"unique_id": "s", "ds": serie.index, "y": serie.to_numpy()})
    models = _modelos(len(serie), c["season"], freq)
    sf = StatsForecast(models=models, freq=freq, n_jobs=1)

    # Backtest: each window is fit only on data before its cutoff (no leakage).
    cv = sf.cross_validation(df=df, h=c["h"], step_size=c["h"], n_windows=c["windows"], level=[80])
    first_cut = cv["cutoff"].min()
    train = serie[serie.index <= first_cut].to_numpy()
    scale = np.mean(np.abs(train[c["season"]:] - train[: -c["season"]])) or 1.0
    names = [m.alias for m in models]
    mase = {m: float(np.mean(np.abs(cv["y"] - cv[m])) / scale) for m in names}
    ganador = min(names, key=lambda m: mase[m])
    cob = float(np.mean((cv["y"] >= cv[f"{ganador}-lo-80"]) & (cv["y"] <= cv[f"{ganador}-hi-80"])))

    fc = StatsForecast(models=[next(m for m in models if m.alias == ganador)], freq=freq, n_jobs=1).forecast(
        df=df, h=c["h"], level=LEVELS)
    g = ganador
    out = [{"fecha": d.date().isoformat(), "yhat": y, "lo80": l8, "hi80": h8, "lo95": l9, "hi95": h9}
           for d, y, l8, h8, l9, h9 in zip(fc["ds"], *(fc[k].clip(lower=0).tolist() for k in (
               g, f"{g}-lo-80", f"{g}-hi-80", f"{g}-lo-95", f"{g}-hi-95")))]
    return {"modelo": ganador, "mase": mase[ganador], "mase_naive": mase[NAIVE], "cobertura80": cob,
            "hist": [{"fecha": d.date().isoformat(), "y": float(v)} for d, v in serie.iloc[-120:].items()],
            "fc": out, "freq": freq}
