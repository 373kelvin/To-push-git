"""The data contract.

Defines the event-table schema the engine expects. This is a 1:1 map of
`analytics_team.pml_product_orders_brokerage_table_v2` (user x day x product grain).
"""
from __future__ import annotations

import pandas as pd

# (column, dtype-ish, required?)
COLUMN_SPEC: list[tuple[str, str, bool]] = [
    ("client_id", "str", True),
    ("traded_date", "date", True),
    ("main_product", "category", True),     # Equity | FNO
    ("sub_product", "category", True),       # Delivery | Intraday | MTF | T5 | FNO
    ("etf_flag", "int", True),               # 0 | 1
    ("platform", "category", True),          # Main | Web | Stock_sip
    ("txn_type", "category", True),          # B | S
    ("original_order_type", "category", True),  # MKT | LMT
    ("investment_idea_flag", "int", True),   # 0 | 1
    ("orders", "int", True),
    ("brokerage", "float", True),
    ("turnover", "float", True),
    # optional enrichments
    ("first_trade_date", "date", False),
    ("acquisition_channel", "category", False),
    ("city_tier", "category", False),
]

REQUIRED_COLUMNS = [c for c, _, req in COLUMN_SPEC if req]

# canonical category values (used by the synthetic generator + validation hints)
CATEGORIES = {
    "main_product": ["Equity", "FNO"],
    "sub_product": ["Delivery", "Intraday", "MTF", "T5", "FNO"],
    "platform": ["Main", "Web", "Stock_sip"],
    "txn_type": ["B", "S"],
    "original_order_type": ["MKT", "LMT"],
}

PRODUCT_LINES = ["Delivery", "Intraday", "MTF", "T5", "FNO"]


def validate_events(df: pd.DataFrame) -> pd.DataFrame:
    """Validate and lightly coerce an events frame to the contract.

    Raises ValueError on missing required columns; coerces dtypes where safe.
    """
    missing = [c for c in REQUIRED_COLUMNS if c not in df.columns]
    if missing:
        raise ValueError(f"events frame is missing required columns: {missing}")

    out = df.copy()
    out["traded_date"] = pd.to_datetime(out["traded_date"]).dt.normalize()
    out["client_id"] = out["client_id"].astype(str)
    for col in ("etf_flag", "investment_idea_flag", "orders"):
        out[col] = pd.to_numeric(out[col], errors="coerce").fillna(0).astype(int)
    for col in ("brokerage", "turnover"):
        out[col] = pd.to_numeric(out[col], errors="coerce").fillna(0.0).astype(float)
    if "first_trade_date" in out.columns:
        out["first_trade_date"] = pd.to_datetime(out["first_trade_date"]).dt.normalize()
    return out
