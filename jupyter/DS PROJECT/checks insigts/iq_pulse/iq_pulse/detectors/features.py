"""User-level feature engineering over a time window (shared by ML detectors)."""
from __future__ import annotations

import numpy as np
import pandas as pd

FEATURE_COLS = [
    "n_days_active", "total_orders", "total_brokerage", "total_turnover",
    "avg_ticket", "distinct_products", "recency_days", "buy_ratio",
    "mkt_ratio", "etf_share", "idea_share", "tenure_days",
]


def products_in_window(events: pd.DataFrame, start, end) -> pd.Series:
    """client_id -> set of sub_products traded in [start, end]."""
    w = events[(events["traded_date"] >= start) & (events["traded_date"] <= end)]
    return w.groupby("client_id")["sub_product"].agg(lambda s: set(s.unique()))


def build_user_features(events: pd.DataFrame, start, end) -> pd.DataFrame:
    """Per-user behavioural features computed over [start, end]."""
    w = events[(events["traded_date"] >= start) & (events["traded_date"] <= end)].copy()
    if w.empty:
        return pd.DataFrame(columns=FEATURE_COLS)

    g = w.groupby("client_id")
    feat = pd.DataFrame(index=g.size().index)
    feat["n_days_active"] = g["traded_date"].nunique()
    feat["total_orders"] = g["orders"].sum()
    feat["total_brokerage"] = g["brokerage"].sum()
    feat["total_turnover"] = g["turnover"].sum()
    feat["avg_ticket"] = (feat["total_turnover"] / feat["total_orders"].replace(0, np.nan))
    feat["distinct_products"] = g["sub_product"].nunique()
    last_trade = g["traded_date"].max()
    feat["recency_days"] = (pd.Timestamp(end) - last_trade).dt.days

    buy = w[w["txn_type"] == "B"].groupby("client_id")["orders"].sum()
    feat["buy_ratio"] = (buy / feat["total_orders"]).reindex(feat.index).fillna(0)
    mkt = w[w["original_order_type"] == "MKT"].groupby("client_id")["orders"].sum()
    feat["mkt_ratio"] = (mkt / feat["total_orders"]).reindex(feat.index).fillna(0)
    etf = w[w["etf_flag"] == 1].groupby("client_id")["orders"].sum()
    feat["etf_share"] = (etf / feat["total_orders"]).reindex(feat.index).fillna(0)
    idea = w[w["investment_idea_flag"] == 1].groupby("client_id")["orders"].sum()
    feat["idea_share"] = (idea / feat["total_orders"]).reindex(feat.index).fillna(0)

    if "first_trade_date" in w.columns:
        ftd = g["first_trade_date"].min()
        feat["tenure_days"] = (pd.Timestamp(end) - ftd).dt.days
    else:
        feat["tenure_days"] = feat["n_days_active"]

    feat = feat.replace([np.inf, -np.inf], np.nan).fillna(0.0)
    return feat[FEATURE_COLS]
