"""Realistic synthetic event generator.

Mirrors `analytics_team.pml_product_orders_brokerage_table_v2` and intentionally
embeds patterns so the detectors have something real to find:

* weekday seasonality (Mon-Fri active, weekends quiet)
* gentle MoM growth trend
* an injected FNO/Web anomaly (sharp brokerage drop in a recent window)
* a structural changepoint in the cross-sell rate
* a cohort of users who go dormant (churn signal)
* a cross-sell signal: heavy Delivery users with high turnover adopt MTF/FNO
"""
from __future__ import annotations

import numpy as np
import pandas as pd

from .schema import PRODUCT_LINES

RNG_DEFAULT = 7

# per-order economics by product line (mean brokerage, mean turnover)
_BROK = {"Delivery": 12.0, "Intraday": 18.0, "MTF": 26.0, "T5": 22.0, "FNO": 20.0}
_TURN = {"Delivery": 45000, "Intraday": 80000, "MTF": 120000, "T5": 60000, "FNO": 9000}
_PLATFORM_W = {"Delivery": [0.55, 0.25, 0.20], "Intraday": [0.5, 0.45, 0.05],
               "MTF": [0.6, 0.4, 0.0], "T5": [0.6, 0.4, 0.0], "FNO": [0.35, 0.65, 0.0]}
_PLATFORMS = ["Main", "Web", "Stock_sip"]


def generate_events(days: int = 200, users: int = 6000, seed: int = RNG_DEFAULT) -> pd.DataFrame:
    rng = np.random.default_rng(seed)
    end = pd.Timestamp.today().normalize()
    start = end - pd.Timedelta(days=days - 1)
    dates = pd.date_range(start, end, freq="D")
    n_days = len(dates)

    # changepoint + anomaly anchors (relative to end)
    cp_idx = int(n_days * 0.6)             # cross-sell rate steps down here
    anom_start = n_days - 9                  # FNO/Web anomaly in last ~9 days
    anom_end = n_days - 3

    # assign each user a primary product line + propensity profile
    primary = rng.choice(PRODUCT_LINES, size=users, p=[0.46, 0.16, 0.14, 0.04, 0.20])
    activity = rng.gamma(shape=1.4, scale=1.0, size=users)        # base trades/day intensity
    turnover_aff = rng.lognormal(mean=0.0, sigma=0.6, size=users) # turnover affinity
    # a dormant cohort: ~12% of users stop trading after 65% of the window
    dormant = rng.random(users) < 0.12
    dormant_day = (rng.uniform(0.55, 0.8, users) * n_days).astype(int)

    rows = []
    weekday_mult = np.array([1.0, 1.05, 1.08, 1.06, 1.0, 0.25, 0.18])  # Mon..Sun

    for d_i, dt in enumerate(dates):
        growth = 1.0 + 0.0016 * d_i                  # ~ +5% / month
        wd = weekday_mult[dt.weekday()]
        day_load = growth * wd

        # cross-sell propensity drops after the changepoint
        xsell_rate = 0.20 if d_i < cp_idx else 0.145

        # how many users active today (vectorized sampling)
        base_p = np.clip(0.18 * activity * day_load / activity.mean(), 0, 0.95)
        if np.any(dormant):
            inactive = dormant & (d_i >= dormant_day)
            base_p = np.where(inactive, base_p * 0.03, base_p)
        active_mask = rng.random(users) < base_p
        active_idx = np.flatnonzero(active_mask)
        if active_idx.size == 0:
            continue

        for u in active_idx:
            line = primary[u]
            # cross-sell: some delivery/intraday users also do a second line
            lines = [line]
            if rng.random() < xsell_rate and line in ("Delivery", "Intraday"):
                second = rng.choice(["MTF", "FNO", "Intraday"], p=[0.4, 0.35, 0.25])
                if second != line:
                    lines.append(second)
            # high-turnover delivery users adopt MTF more (cross-sell signal)
            if line == "Delivery" and turnover_aff[u] > 1.6 and rng.random() < 0.25:
                if "MTF" not in lines:
                    lines.append("MTF")

            for ln in lines:
                n_ord = 1 + rng.poisson(max(0.2, activity[u] * day_load))
                main_product = "FNO" if ln == "FNO" else "Equity"
                etf = int(ln in ("Delivery", "Intraday") and rng.random() < 0.12)
                plat = rng.choice(_PLATFORMS, p=_PLATFORM_W[ln])
                # SIP only on delivery
                if ln != "Delivery" and plat == "Stock_sip":
                    plat = "Main"

                br=_BROK[ln]; turn=_TURN[ln]
                brokerage = n_ord * br
                turnover = n_ord * turn * turnover_aff[u]

                # inject the anomaly: FNO on Web collapses for a few recent days
                if ln == "FNO" and plat == "Web" and anom_start <= d_i <= anom_end:
                    brokerage *= 0.25
                    n_ord = max(1, int(n_ord * 0.3))

                rows.append((
                    str(1_000_000 + int(u)), dt, main_product, ln, etf, plat,
                    "B" if rng.random() < 0.52 else "S",
                    "MKT" if rng.random() < 0.6 else "LMT",
                    int(rng.random() < 0.08),
                    int(n_ord), round(float(brokerage), 3), round(float(turnover), 2),
                ))

    cols = ["client_id", "traded_date", "main_product", "sub_product", "etf_flag",
            "platform", "txn_type", "original_order_type", "investment_idea_flag",
            "orders", "brokerage", "turnover"]
    df = pd.DataFrame.from_records(rows, columns=cols)

    # first_trade_date enrichment
    ftd = df.groupby("client_id")["traded_date"].min().rename("first_trade_date")
    df = df.merge(ftd, on="client_id", how="left")
    return df
