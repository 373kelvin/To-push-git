"""Build the daily metric panel from raw events.

Produces:
  * totals : DataFrame indexed by date, one column per metric (the 'ALL' segment)
  * long   : long DataFrame [date, metric, dim, segment, value] for sliced metrics
"""
from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np
import pandas as pd

# metrics that are additive and therefore safe to slice by a single dimension
SLICEABLE = ["brokerage", "orders", "turnover", "mtu"]


@dataclass
class PanelResult:
    totals: pd.DataFrame
    long: pd.DataFrame
    dates: pd.DatetimeIndex = field(default_factory=lambda: pd.DatetimeIndex([]))

    def series(self, metric: str) -> pd.Series:
        if metric not in self.totals.columns:
            return pd.Series(dtype=float)
        return self.totals[metric].dropna()

    def list_segments(self, metric: str, dim: str) -> list[str]:
        m = self.long[(self.long["metric"] == metric) & (self.long["dim"] == dim)]
        return sorted(m["segment"].unique().tolist())

    def seg_series(self, metric: str, dim: str, segment: str) -> pd.Series:
        m = self.long[(self.long["metric"] == metric) & (self.long["dim"] == dim)
                      & (self.long["segment"] == segment)]
        return m.set_index("date")["value"].sort_index()


def _safe_ratio(a: pd.Series, b: pd.Series) -> pd.Series:
    return (a / b.replace(0, np.nan)).replace([np.inf, -np.inf], np.nan)


def build_panel(events: pd.DataFrame, segment_dimensions: list[str] | None = None) -> PanelResult:
    segment_dimensions = segment_dimensions or ["sub_product", "platform", "main_product"]
    ev = events.copy()
    g = ev.groupby("traded_date", sort=True)

    def s_where(mask_col_val):
        col, val = mask_col_val
        return ev[ev[col] == val].groupby("traded_date")["brokerage"].sum()

    totals = pd.DataFrame(index=pd.DatetimeIndex(sorted(ev["traded_date"].unique())))
    totals.index.name = "date"

    totals["total_brokerage"] = g["brokerage"].sum()
    totals["eq_brokerage"] = s_where(("main_product", "Equity"))
    totals["fno_brokerage"] = s_where(("sub_product", "FNO"))
    totals["mtf_brokerage"] = s_where(("sub_product", "MTF"))
    totals["intraday_brokerage"] = s_where(("sub_product", "Intraday"))
    totals["delivery_brokerage"] = s_where(("sub_product", "Delivery"))
    totals["etf_brokerage"] = ev[ev["etf_flag"] == 1].groupby("traded_date")["brokerage"].sum()
    totals["orders"] = g["orders"].sum()
    totals["turnover"] = g["turnover"].sum()
    totals["mtu"] = g["client_id"].nunique()
    totals["brokerage_per_order"] = _safe_ratio(totals["total_brokerage"], totals["orders"])
    totals["avg_ticket"] = _safe_ratio(totals["turnover"], totals["orders"])

    buy = ev[ev["txn_type"] == "B"].groupby("traded_date")["orders"].sum()
    sell = ev[ev["txn_type"] == "S"].groupby("traded_date")["orders"].sum()
    totals["buy_sell_ratio"] = _safe_ratio(buy, sell)
    mkt = ev[ev["original_order_type"] == "MKT"].groupby("traded_date")["orders"].sum()
    lmt = ev[ev["original_order_type"] == "LMT"].groupby("traded_date")["orders"].sum()
    totals["mkt_lmt_ratio"] = _safe_ratio(mkt, lmt)
    idea = ev[ev["investment_idea_flag"] == 1].groupby("traded_date")["orders"].sum()
    totals["investment_idea_share"] = _safe_ratio(idea, totals["orders"]) * 100.0

    # product breadth per active user per day -> cross-sell metrics
    per_user = ev.groupby(["traded_date", "client_id"])["sub_product"].nunique()
    breadth = per_user.groupby("traded_date")
    multi = breadth.apply(lambda x: int((x > 1).sum()))
    single = breadth.apply(lambda x: int((x == 1).sum()))
    totals["multi_product_users"] = multi
    totals["single_product_users"] = single
    totals["cross_sell_rate"] = _safe_ratio(multi, (multi + single)) * 100.0
    totals["avg_products_per_user"] = breadth.mean()

    # new first-time traders (if enrichment present)
    if "first_trade_date" in ev.columns:
        ftd = ev.groupby("client_id")["first_trade_date"].min()
        new_counts = ftd.value_counts().sort_index()
        totals["new_traders"] = new_counts.reindex(totals.index)

    # rolling 7-day active users
    active_pairs = ev[["traded_date", "client_id"]].drop_duplicates()
    a7 = []
    idx = totals.index
    for d in idx:
        lo = d - pd.Timedelta(days=6)
        n = active_pairs.loc[(active_pairs["traded_date"] >= lo)
                             & (active_pairs["traded_date"] <= d), "client_id"].nunique()
        a7.append(n)
    totals["active_users_7d"] = a7

    # ---- sliced (long) panel for additive metrics ----
    long_rows = []
    for dim in segment_dimensions:
        grp = ev.groupby(["traded_date", dim])
        brok = grp["brokerage"].sum()
        ords = grp["orders"].sum()
        turn = grp["turnover"].sum()
        mtu = grp["client_id"].nunique()
        for (date, seg), val in brok.items():
            long_rows.append((date, "brokerage", dim, str(seg), float(val)))
        for (date, seg), val in ords.items():
            long_rows.append((date, "orders", dim, str(seg), float(val)))
        for (date, seg), val in turn.items():
            long_rows.append((date, "turnover", dim, str(seg), float(val)))
        for (date, seg), val in mtu.items():
            long_rows.append((date, "mtu", dim, str(seg), float(val)))

    long = pd.DataFrame(long_rows, columns=["date", "metric", "dim", "segment", "value"])
    return PanelResult(totals=totals.sort_index(), long=long, dates=totals.index)
