"""Catalog of metrics the engine tracks, grouped by business area.

Each metric carries: area, a human label, ₹/unit direction (is 'up' good?), and
an `impact_kind` used by detectors to size ₹ impact.
"""
from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class MetricDef:
    key: str
    area: str
    label: str
    higher_is_better: bool
    impact_kind: str           # 'revenue' | 'count' | 'rate' | 'ratio'
    unit: str = ""


AREAS = ["Revenue", "Users", "Product Mix", "Trading Behavior", "Acquisition", "Churn"]

_M = [
    # Revenue
    MetricDef("total_brokerage", "Revenue", "Total brokerage", True, "revenue", "INR"),
    MetricDef("eq_brokerage", "Revenue", "Equity brokerage", True, "revenue", "INR"),
    MetricDef("fno_brokerage", "Revenue", "F&O brokerage", True, "revenue", "INR"),
    MetricDef("mtf_brokerage", "Revenue", "MTF brokerage", True, "revenue", "INR"),
    MetricDef("intraday_brokerage", "Revenue", "Intraday brokerage", True, "revenue", "INR"),
    MetricDef("delivery_brokerage", "Revenue", "Delivery brokerage", True, "revenue", "INR"),
    MetricDef("etf_brokerage", "Revenue", "ETF brokerage", True, "revenue", "INR"),
    MetricDef("brokerage_per_order", "Revenue", "Brokerage / order", True, "ratio", "INR"),
    # Users
    MetricDef("mtu", "Users", "Active traders", True, "count", "users"),
    MetricDef("new_traders", "Acquisition", "New first-time traders", True, "count", "users"),
    MetricDef("single_product_users", "Product Mix", "Single-product users", False, "count", "users"),
    MetricDef("multi_product_users", "Product Mix", "Multi-product users", True, "count", "users"),
    # Product mix
    MetricDef("cross_sell_rate", "Product Mix", "Cross-sell rate (multi/total)", True, "rate", "%"),
    MetricDef("avg_products_per_user", "Product Mix", "Avg products / active user", True, "ratio", ""),
    # Trading behavior
    MetricDef("orders", "Trading Behavior", "Total orders", True, "count", "orders"),
    MetricDef("turnover", "Trading Behavior", "Total turnover", True, "revenue", "INR"),
    MetricDef("avg_ticket", "Trading Behavior", "Avg turnover / order", True, "ratio", "INR"),
    MetricDef("buy_sell_ratio", "Trading Behavior", "Buy:Sell order ratio", True, "ratio", ""),
    MetricDef("mkt_lmt_ratio", "Trading Behavior", "Market:Limit order ratio", True, "ratio", ""),
    MetricDef("investment_idea_share", "Trading Behavior", "Research-led order share", True, "rate", "%"),
    # Churn
    MetricDef("active_users_7d", "Churn", "7-day active users", True, "count", "users"),
]

METRIC_CATALOG: dict[str, MetricDef] = {m.key: m for m in _M}
