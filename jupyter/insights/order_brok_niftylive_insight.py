#!/usr/bin/env python
# coding: utf-8

# In[10]:


from datetime import datetime
import pytz, sys

ist = pytz.timezone("Asia/Kolkata")
now = datetime.now(ist)
start = now.replace(hour=9,  minute=20, second=0, microsecond=0)
end   = now.replace(hour=16, minute=30, second=0, microsecond=0)

if not (start <= now <= end):
    print(f"Outside trading hours ({now.strftime('%H:%M')} IST) — skipping.")
    sys.exit(0)


# In[1]:


import redshift_connector
import pandas as pd
import os
import re
import textwrap
import time
from openai import AzureOpenAI
from datetime import datetime

# ── Config ─────────────────────────────────────────────────────────
REDSHIFT_HOST = "analytics-prod-bi.c75vxyvniarw.ap-south-1.redshift.amazonaws.com"
REDSHIFT_DB   = "analytics_bi"
REDSHIFT_USER = "python_ro_user"
REDSHIFT_PWD  = os.environ.get("REDSHIFT_PWD", "")

os.environ["AZURE_OPENAI_ENDPOINT"] = "https://pml-openai.openai.azure.com/"
os.environ["AZURE_OPENAI_API_KEY"] = os.environ.get("AZURE_OPENAI_API_KEY", "")

ai_client = AzureOpenAI(
    azure_endpoint=os.environ["AZURE_OPENAI_ENDPOINT"],
    api_key=os.environ["AZURE_OPENAI_API_KEY"],
    api_version="2024-12-01-preview"
)

t0 = time.time()

# ── Queries ────────────────────────────────────────────────────────
ORDER_QUERY = """
    SELECT *
    FROM analytics_team.vw_order_d0_d1_d7
    ORDER BY
        CASE
            WHEN period LIKE 'D0%' THEN 0
            WHEN period LIKE 'D1%' OR period LIKE 'D2%' OR period LIKE 'D3%'
              OR period LIKE 'D4%' OR period LIKE 'D5%' THEN 1
            ELSE 2
        END
"""

USER_QUERY = """
    SELECT *
    FROM analytics_team.vw_user_d0_d1_d7
    ORDER BY
        CASE
            WHEN period LIKE 'D0%' THEN 0
            WHEN period LIKE 'D1%' OR period LIKE 'D2%' OR period LIKE 'D3%'
              OR period LIKE 'D4%' OR period LIKE 'D5%' THEN 1
            ELSE 2
        END
"""

# ── Connect & Fetch ────────────────────────────────────────────────
conn = redshift_connector.connect(
    host=REDSHIFT_HOST,
    database=REDSHIFT_DB,
    user=REDSHIFT_USER,
    password=REDSHIFT_PWD,
    # Python 3.12 dropped ssl module defaults — be explicit
    ssl=True,
    sslmode="verify-ca",
)
print(f"[{time.time()-t0:.2f}s] Connected to Redshift")

cursor = conn.cursor()

cursor.execute(ORDER_QUERY)
order_cols = [c[0] for c in cursor.description]
df_orders  = pd.DataFrame(cursor.fetchall(), columns=order_cols)
print(f"[{time.time()-t0:.2f}s] Orders fetched — {len(df_orders)} rows")

cursor.execute(USER_QUERY)
user_cols = [c[0] for c in cursor.description]
df_users  = pd.DataFrame(cursor.fetchall(), columns=user_cols)
print(f"[{time.time()-t0:.2f}s] Users fetched — {len(df_users)} rows")

cursor.close()
conn.close()
print(f"[{time.time()-t0:.2f}s] Connection closed")

# ── Helpers ────────────────────────────────────────────────────────
def safe_pct(a, b):
    """Safe percentage change; returns 0 if denominator is falsy or zero."""
    try:
        b_val = float(b)
        a_val = float(a)
    except (TypeError, ValueError):
        return 0.0
    return ((a_val - b_val) / b_val * 100) if b_val != 0 else 0.0

def fmt(n) -> str:
    """Indian number formatting (e.g. 12,34,567)."""
    n = int(n)
    s = str(abs(n))
    if len(s) <= 3:
        return ("-" if n < 0 else "") + s
    last3 = s[-3:]
    rest   = s[:-3]
    groups: list[str] = []
    while len(rest) > 2:
        groups.append(rest[-2:])
        rest = rest[:-2]
    if rest:
        groups.append(rest)
    groups.reverse()
    return ("-" if n < 0 else "") + ",".join(groups) + "," + last3

def get_row(df: pd.DataFrame, period_prefix: str):
    matches = df[df["period"].str.startswith(period_prefix)]
    return matches.iloc[0] if not matches.empty else None

def get_insights(prompt: str, label: str) -> list[str]:
    response = ai_client.chat.completions.create(
        model="gpt-4o",
        messages=[{"role": "user", "content": prompt}],
        temperature=0.3,
    )
    print(f"[{time.time()-t0:.2f}s] GPT response received for {label}")
    return [
        re.sub(r"\*\*(.*?)\*\*", r"\1", line.strip("-•123456789. ").strip())
        for line in response.choices[0].message.content.split("\n")
        if line.strip()
    ][:10]

# ── Extract rows ───────────────────────────────────────────────────
o_d0 = get_row(df_orders, "D0")
o_d1 = get_row(df_orders, "D1")
o_d7 = get_row(df_orders, "D7")

u_d0 = get_row(df_users,  "D0")
u_d1 = get_row(df_users,  "D1")
u_d7 = get_row(df_users,  "D7")

d0_trading = o_d0 is not None
d1_trading = o_d1 is not None
d7_trading = o_d7 is not None

if not d0_trading: print("NOTE: D0 row missing — today is a non-trading day")
if not d1_trading: print("NOTE: D1 row missing — previous trading day was a holiday")
if not d7_trading: print("NOTE: D7 row missing — 7 days ago was a holiday")

def period_label(df: pd.DataFrame, prefix: str, fallback: str) -> str:
    matches = df[df["period"].str.startswith(prefix)]
    return str(matches.iloc[0]["period"]) if not matches.empty else fallback

d0_label = period_label(df_orders, "D0", "D0 — Non-Trading Day")
d1_label = period_label(df_orders, "D1", "D1 — Non-Trading Day")
d7_label = period_label(df_orders, "D7", "D7 — Non-Trading Day")

# ── Pre-calculate ORDER metrics ────────────────────────────────────
order_facts = ""

if o_d0 is not None and o_d1 is not None:
    eq_dod         = safe_pct(o_d0["eq_orders"],     o_d1["eq_orders"])
    fo_dod         = safe_pct(o_d0["fo_orders"],     o_d1["fo_orders"])
    mtf_dod        = safe_pct(o_d0["mtf_orders"],    o_d1["mtf_orders"])
    nse_fo_dod     = safe_pct(o_d0["nse_fo"],        o_d1["nse_fo"])
    bse_fo_dod     = safe_pct(o_d0["bse_fo"],        o_d1["bse_fo"])
    optidx_dod     = safe_pct(o_d0["optidx_fo"],     o_d1["optidx_fo"])
    optstk_dod     = safe_pct(o_d0["optstk_fo"],     o_d1["optstk_fo"])
    fo_buy_sell_d0 = safe_pct(o_d0["fo_buy_orders"], o_d0["fo_sell_orders"])
    fo_buy_sell_d1 = safe_pct(o_d1["fo_buy_orders"], o_d1["fo_sell_orders"])

    order_facts += f"""
ORDER METRICS — D0 vs D1:
Period Labels    : D0 = {d0_label} | D1 = {d1_label}
EQ Orders        : D0={fmt(o_d0['eq_orders'])}   | D1={fmt(o_d1['eq_orders'])}   | DoD: {eq_dod:+.1f}%
F&O Orders       : D0={fmt(o_d0['fo_orders'])}   | D1={fmt(o_d1['fo_orders'])}   | DoD: {fo_dod:+.1f}%
MTF Orders       : D0={fmt(o_d0['mtf_orders'])}  | D1={fmt(o_d1['mtf_orders'])}  | DoD: {mtf_dod:+.1f}%
NSE F&O          : D0={fmt(o_d0['nse_fo'])}      | D1={fmt(o_d1['nse_fo'])}      | DoD: {nse_fo_dod:+.1f}%
BSE F&O          : D0={fmt(o_d0['bse_fo'])}      | D1={fmt(o_d1['bse_fo'])}      | DoD: {bse_fo_dod:+.1f}%
OPTIDX           : D0={fmt(o_d0['optidx_fo'])}   | D1={fmt(o_d1['optidx_fo'])}   | DoD: {optidx_dod:+.1f}%
OPTSTK           : D0={fmt(o_d0['optstk_fo'])}   | D1={fmt(o_d1['optstk_fo'])}   | DoD: {optstk_dod:+.1f}%
F&O Buy/Sell     : D0 Buy={fmt(o_d0['fo_buy_orders'])} Sell={fmt(o_d0['fo_sell_orders'])} ({fo_buy_sell_d0:+.1f}%) | D1 ({fo_buy_sell_d1:+.1f}%)
"""

if o_d0 is not None and o_d7 is not None:
    eq_wow  = safe_pct(o_d0["eq_orders"],  o_d7["eq_orders"])
    fo_wow  = safe_pct(o_d0["fo_orders"],  o_d7["fo_orders"])
    mtf_wow = safe_pct(o_d0["mtf_orders"], o_d7["mtf_orders"])
    nse_wow = safe_pct(o_d0["nse_fo"],     o_d7["nse_fo"])
    bse_wow = safe_pct(o_d0["bse_fo"],     o_d7["bse_fo"])

    order_facts += f"""
ORDER METRICS — D0 vs D7:
Period Labels    : D0 = {d0_label} | D7 = {d7_label}
EQ Orders WoW   : D0={fmt(o_d0['eq_orders'])}  | D7={fmt(o_d7['eq_orders'])}  | WoW: {eq_wow:+.1f}%
F&O Orders WoW  : D0={fmt(o_d0['fo_orders'])}  | D7={fmt(o_d7['fo_orders'])}  | WoW: {fo_wow:+.1f}%
MTF Orders WoW  : D0={fmt(o_d0['mtf_orders'])} | D7={fmt(o_d7['mtf_orders'])} | WoW: {mtf_wow:+.1f}%
NSE F&O WoW     : D0={fmt(o_d0['nse_fo'])}     | D7={fmt(o_d7['nse_fo'])}     | WoW: {nse_wow:+.1f}%
BSE F&O WoW     : D0={fmt(o_d0['bse_fo'])}     | D7={fmt(o_d7['bse_fo'])}     | WoW: {bse_wow:+.1f}%
"""

if o_d1 is not None and o_d7 is not None:
    eq_d1d7     = safe_pct(o_d1["eq_orders"],  o_d7["eq_orders"])
    fo_d1d7     = safe_pct(o_d1["fo_orders"],  o_d7["fo_orders"])
    mtf_d1d7    = safe_pct(o_d1["mtf_orders"], o_d7["mtf_orders"])
    nse_d1d7    = safe_pct(o_d1["nse_fo"],     o_d7["nse_fo"])
    bse_d1d7    = safe_pct(o_d1["bse_fo"],     o_d7["bse_fo"])
    optidx_d1d7 = safe_pct(o_d1["optidx_fo"],  o_d7["optidx_fo"])
    optstk_d1d7 = safe_pct(o_d1["optstk_fo"],  o_d7["optstk_fo"])

    order_facts += f"""
ORDER METRICS — D1 vs D7:
Period Labels    : D1 = {d1_label} | D7 = {d7_label}
EQ Orders        : D1={fmt(o_d1['eq_orders'])}   | D7={fmt(o_d7['eq_orders'])}   | WoW: {eq_d1d7:+.1f}%
F&O Orders       : D1={fmt(o_d1['fo_orders'])}   | D7={fmt(o_d7['fo_orders'])}   | WoW: {fo_d1d7:+.1f}%
MTF Orders       : D1={fmt(o_d1['mtf_orders'])}  | D7={fmt(o_d7['mtf_orders'])}  | WoW: {mtf_d1d7:+.1f}%
NSE F&O          : D1={fmt(o_d1['nse_fo'])}      | D7={fmt(o_d7['nse_fo'])}      | WoW: {nse_d1d7:+.1f}%
BSE F&O          : D1={fmt(o_d1['bse_fo'])}      | D7={fmt(o_d7['bse_fo'])}      | WoW: {bse_d1d7:+.1f}%
OPTIDX           : D1={fmt(o_d1['optidx_fo'])}   | D7={fmt(o_d7['optidx_fo'])}   | WoW: {optidx_d1d7:+.1f}%
OPTSTK           : D1={fmt(o_d1['optstk_fo'])}   | D7={fmt(o_d7['optstk_fo'])}   | WoW: {optstk_d1d7:+.1f}%
F&O Buy/Sell D1  : Buy={fmt(o_d1['fo_buy_orders'])} | Sell={fmt(o_d1['fo_sell_orders'])}
"""

if not d0_trading:
    order_facts += f"\nNOTE: Today ({d0_label}) is a non-trading day — use D1 vs D7 only.\n"

# ── Pre-calculate USER metrics ─────────────────────────────────────
user_facts = ""

if u_d0 is not None and u_d1 is not None:
    total_dod_u  = safe_pct(u_d0["total_users"],  u_d1["total_users"])
    eq_u_dod     = safe_pct(u_d0["eq_users"],     u_d1["eq_users"])
    fo_u_dod     = safe_pct(u_d0["fo_users"],     u_d1["fo_users"])
    mtf_u_dod    = safe_pct(u_d0["mtf_users"],    u_d1["mtf_users"])
    int_u_dod    = safe_pct(u_d0["int_users"],    u_d1["int_users"])
    optidx_u_dod = safe_pct(u_d0["optidx_users"], u_d1["optidx_users"])
    nse_fo_u_dod = safe_pct(u_d0["nse_fo_users"], u_d1["nse_fo_users"])
    bse_fo_u_dod = safe_pct(u_d0["bse_fo_users"], u_d1["bse_fo_users"])

    fo_opu_d0 = fo_opu_d1 = intensity_dod = 0.0
    if float(u_d0["fo_users"]) > 0 and o_d0 is not None:
        fo_opu_d0     = float(o_d0["fo_orders"]) / float(u_d0["fo_users"])
        fo_opu_d1     = float(o_d1["fo_orders"]) / float(u_d1["fo_users"]) if float(u_d1["fo_users"]) > 0 else 0.0
        intensity_dod = safe_pct(fo_opu_d0, fo_opu_d1)

    user_facts += f"""
USER METRICS — D0 vs D1:
Period Labels     : D0 = {d0_label} | D1 = {d1_label}
Total Users       : D0={fmt(u_d0['total_users'])}   | D1={fmt(u_d1['total_users'])}   | DoD: {total_dod_u:+.1f}%
EQ Users          : D0={fmt(u_d0['eq_users'])}      | D1={fmt(u_d1['eq_users'])}      | DoD: {eq_u_dod:+.1f}%
F&O Users         : D0={fmt(u_d0['fo_users'])}      | D1={fmt(u_d1['fo_users'])}      | DoD: {fo_u_dod:+.1f}%
MTF Users         : D0={fmt(u_d0['mtf_users'])}     | D1={fmt(u_d1['mtf_users'])}     | DoD: {mtf_u_dod:+.1f}%
Intraday Users    : D0={fmt(u_d0['int_users'])}     | D1={fmt(u_d1['int_users'])}     | DoD: {int_u_dod:+.1f}%
OPTIDX Users      : D0={fmt(u_d0['optidx_users'])}  | D1={fmt(u_d1['optidx_users'])}  | DoD: {optidx_u_dod:+.1f}%
NSE F&O Users     : D0={fmt(u_d0['nse_fo_users'])}  | D1={fmt(u_d1['nse_fo_users'])}  | DoD: {nse_fo_u_dod:+.1f}%
BSE F&O Users     : D0={fmt(u_d0['bse_fo_users'])}  | D1={fmt(u_d1['bse_fo_users'])}  | DoD: {bse_fo_u_dod:+.1f}%
F&O Orders/User   : D0={fo_opu_d0:.1f}              | D1={fo_opu_d1:.1f}              | DoD: {intensity_dod:+.1f}%
"""

if u_d0 is not None and u_d7 is not None:
    total_wow_u = safe_pct(u_d0["total_users"], u_d7["total_users"])
    fo_wow_u    = safe_pct(u_d0["fo_users"],    u_d7["fo_users"])
    eq_wow_u    = safe_pct(u_d0["eq_users"],    u_d7["eq_users"])
    mtf_wow_u   = safe_pct(u_d0["mtf_users"],   u_d7["mtf_users"])
    int_wow_u   = safe_pct(u_d0["int_users"],   u_d7["int_users"])

    user_facts += f"""
USER METRICS — D0 vs D7:
Period Labels    : D0 = {d0_label} | D7 = {d7_label}
Total Users WoW  : D0={fmt(u_d0['total_users'])}  | D7={fmt(u_d7['total_users'])}  | WoW: {total_wow_u:+.1f}%
F&O Users WoW    : D0={fmt(u_d0['fo_users'])}     | D7={fmt(u_d7['fo_users'])}     | WoW: {fo_wow_u:+.1f}%
EQ Users WoW     : D0={fmt(u_d0['eq_users'])}     | D7={fmt(u_d7['eq_users'])}     | WoW: {eq_wow_u:+.1f}%
MTF Users WoW    : D0={fmt(u_d0['mtf_users'])}    | D7={fmt(u_d7['mtf_users'])}    | WoW: {mtf_wow_u:+.1f}%
Intraday WoW     : D0={fmt(u_d0['int_users'])}    | D7={fmt(u_d7['int_users'])}    | WoW: {int_wow_u:+.1f}%
"""

if u_d1 is not None and u_d7 is not None:
    total_d1d7_u = safe_pct(u_d1["total_users"],  u_d7["total_users"])
    fo_d1d7_u    = safe_pct(u_d1["fo_users"],     u_d7["fo_users"])
    eq_d1d7_u    = safe_pct(u_d1["eq_users"],     u_d7["eq_users"])
    mtf_d1d7_u   = safe_pct(u_d1["mtf_users"],    u_d7["mtf_users"])
    int_d1d7_u   = safe_pct(u_d1["int_users"],    u_d7["int_users"])
    nse_d1d7_u   = safe_pct(u_d1["nse_fo_users"], u_d7["nse_fo_users"])
    bse_d1d7_u   = safe_pct(u_d1["bse_fo_users"], u_d7["bse_fo_users"])

    fo_opu_d1 = fo_opu_d7 = intensity_d1d7 = 0.0
    # FIX: added guard for o_d7 being None (was missing in original)
    if o_d1 is not None and o_d7 is not None and float(u_d1["fo_users"]) > 0:
        fo_opu_d1      = float(o_d1["fo_orders"]) / float(u_d1["fo_users"])
        fo_opu_d7      = float(o_d7["fo_orders"]) / float(u_d7["fo_users"]) if float(u_d7["fo_users"]) > 0 else 0.0
        intensity_d1d7 = safe_pct(fo_opu_d1, fo_opu_d7)

    user_facts += f"""
USER METRICS — D1 vs D7:
Period Labels     : D1 = {d1_label} | D7 = {d7_label}
Total Users       : D1={fmt(u_d1['total_users'])}   | D7={fmt(u_d7['total_users'])}   | WoW: {total_d1d7_u:+.1f}%
EQ Users          : D1={fmt(u_d1['eq_users'])}      | D7={fmt(u_d7['eq_users'])}      | WoW: {eq_d1d7_u:+.1f}%
F&O Users         : D1={fmt(u_d1['fo_users'])}      | D7={fmt(u_d7['fo_users'])}      | WoW: {fo_d1d7_u:+.1f}%
MTF Users         : D1={fmt(u_d1['mtf_users'])}     | D7={fmt(u_d7['mtf_users'])}     | WoW: {mtf_d1d7_u:+.1f}%
Intraday Users    : D1={fmt(u_d1['int_users'])}     | D7={fmt(u_d7['int_users'])}     | WoW: {int_d1d7_u:+.1f}%
NSE F&O Users     : D1={fmt(u_d1['nse_fo_users'])}  | D7={fmt(u_d7['nse_fo_users'])}  | WoW: {nse_d1d7_u:+.1f}%
BSE F&O Users     : D1={fmt(u_d1['bse_fo_users'])}  | D7={fmt(u_d7['bse_fo_users'])}  | WoW: {bse_d1d7_u:+.1f}%
F&O Orders/User   : D1={fo_opu_d1:.1f}              | D7={fo_opu_d7:.1f}              | WoW: {intensity_d1d7:+.1f}%
"""

if not d0_trading:
    user_facts += f"\nNOTE: Today ({d0_label}) is a non-trading day — use D1 vs D7 only.\n"

# ── Build Prompt & Call AI ─────────────────────────────────────────
script_run_time = datetime.now().strftime("%A, %d %B %Y  %H:%M")

d0_context = (
    "Today (D0) is a NON-TRADING DAY — generate all insights by comparing D1 vs D7 "
    "(last trading day vs same day last week). Do not mention D0 data."
    if not d0_trading else
    "All three periods D0/D1/D7 are available."
)

COMBINED_PROMPT = f"""
You are a senior trading analytics expert writing for C-suite executives.
Generate EXACTLY 10 concise, high-signal insights mixing both ORDER and USER activity.

IMPORTANT CONTEXT: {d0_context}

Rules:
- One line each, no bullet points, no bold, no markdown
- Every insight must follow: [What happened] + [compared to what benchmark] + [what it means for the business]
- Always mention actual period labels and numbers from the facts below
- Each insight should ideally combine an order metric WITH its corresponding user metric for richer context (e.g. F&O orders up 12% but F&O users flat — means same users trading more)
- Cover a mix across: total activity, F&O (NSE/BSE, OPTIDX/OPTSTK), EQ, MTF, intraday, trading intensity
- Flag any metric that moved more than 10% either way as significant
- Never calculate percentages yourself — use only pre-calculated facts below
- Do not use Rs symbol, **, bullet points, or numbering
- If day is a non-trading day, still generate 10 meaningful insights from available D(0,1,7) data

PRE-CALCULATED ORDER FACTS:
{order_facts}

PRE-CALCULATED USER FACTS:
{user_facts}
"""

combined_insights = get_insights(COMBINED_PROMPT, "Combined")

# ── Print ──────────────────────────────────────────────────────────
print("\n")
print("=" * 70)
print("       D0 / D1 / D7 TRADING INSIGHTS — EXECUTIVE BRIEFING")
print(f"       Generated : {script_run_time}")
print("=" * 70)

print("\n── TRADING INSIGHTS ───────────────────────────────────────────────\n")
for i, line in enumerate(combined_insights, 1):
    wrapped = textwrap.fill(f"{i}. {line}", width=70, subsequent_indent="   ")
    print(wrapped)
    print()

print("=" * 70)
print(f"  Periods  |  D0: {d0_label}  |  D1: {d1_label}  |  D7: {d7_label}")
print("=" * 70)
print(f"\n[{time.time()-t0:.2f}s] Total time")


# In[2]:


# ── Cell 1: Fetch Previous Close (run once) ───────────────────────
import yfinance as yf
from datetime import datetime
import pytz

ist = pytz.timezone("Asia/Kolkata")
today = datetime.now(ist).date()

nifty     = yf.Ticker("^NSEI")
banknifty = yf.Ticker("^NSEBANK")
indiavix  = yf.Ticker("^INDIAVIX")

def get_prev_close(ticker):
    hist = ticker.history(period="5d", interval="1d")
    hist.index = hist.index.tz_convert(ist)
    filtered = hist[hist.index.date < today]
    return round(filtered["Close"].iloc[-1], 2), filtered.index[-1].strftime("%d %b %Y")

nifty_prev,     nifty_prev_date     = get_prev_close(nifty)
banknifty_prev, banknifty_prev_date = get_prev_close(banknifty)
vix_prev,       vix_prev_date       = get_prev_close(indiavix)

print(f"✅ Prev closes loaded  |  Date: {nifty_prev_date}")
print(f"   NIFTY 50     prev close : {nifty_prev}")
print(f"   BANK NIFTY   prev close : {banknifty_prev}")
print(f"   INDIA VIX    prev close : {vix_prev}")


# In[3]:


# ── Cell 2: Live Price (Single Fetch) ─────────────────────────────
from datetime import datetime
import pytz

ist = pytz.timezone("Asia/Kolkata")

def arrow(pct):
    if pct > 0: return "▲"
    if pct < 0: return "▼"
    return "●"

def fmt_row(name, live, prev):
    chg  = round(live - prev, 2)
    pct  = round((chg / prev) * 100, 2) if prev else 0
    sign = "+" if chg >= 0 else ""
    arr  = arrow(pct)
    return (
        f"{name:<12}"
        f"Live: {live:>10,.2f}   "
        f"Prev: {prev:>10,.2f}   "
        f"{arr}  {sign}{chg:,.2f}  ({sign}{pct:.2f}%)"
    ), chg, pct

# ── Fetch ──────────────────────────────────────────────────────────
fetched_at = datetime.now(ist)

nifty_live     = round(nifty.history(period="1d", interval="1m")["Close"].iloc[-1], 2)
banknifty_live = round(banknifty.history(period="1d", interval="1m")["Close"].iloc[-1], 2)
vix_live       = round(indiavix.history(period="1d", interval="1m")["Close"].iloc[-1], 2)

nifty_row,     nifty_chg,     nifty_pct     = fmt_row("NIFTY 50",   nifty_live,     nifty_prev)
banknifty_row, banknifty_chg, banknifty_pct = fmt_row("BANK NIFTY", banknifty_live, banknifty_prev)
vix_row,       vix_chg,       vix_pct       = fmt_row("INDIA VIX",  vix_live,       vix_prev)

# ── Display ────────────────────────────────────────────────────────
print("📊 MARKET SNAPSHOT                  ", fetched_at.strftime("%d %b %Y  %H:%M:%S"))
print("─" * 65)
print(f"{'INDEX':<12}{'LIVE':>14}   {'PREV CLOSE':>14}   CHANGE")
print("─" * 65)
print(nifty_row)
print(banknifty_row)
print(vix_row)
print("─" * 65)


# In[5]:


# ── Cell 3: Push to Redshift ──────────────────────────────────────
# Depends on: Cell 0 (combined_insights)
#             Cell 1 (nifty_prev, banknifty_prev, vix_prev)
#             Cell 2 (nifty_live, banknifty_live, vix_live,
#                     nifty_chg, nifty_pct,
#                     banknifty_chg, banknifty_pct,
#                     vix_chg, vix_pct)

import redshift_connector
import time

t_push = time.time()

def fmt_change(chg, pct):
    sign = "+" if chg >= 0 else ""
    arr  = "▲" if pct > 0 else ("▼" if pct < 0 else "●")
    return f"{arr} {sign}{chg:,.2f} ({sign}{pct:.2f}%)"

# ── Step 1: Build rows ─────────────────────────────────────────────
print("⏳ Step 1: Building rows...")
try:
    # Insights — numbered, with blank row after each
    insights = (combined_insights + [""] * 10)[:10]
    insight_rows = []
    for i, ins in enumerate(insights, 1):
        text = f"{ins}"
        padded = text.ljust(499) + "."         # 499 spaces + period = 500 chars max
        insight_rows.append((padded,))

    # Market snapshot — 3 rows: Live, Prev Close, Change
    snapshot_rows = [
        (
            "Live",
            f"{nifty_live:,.2f}",
            f"{banknifty_live:,.2f}",
            f"{vix_live:,.2f}",
        ),
        (
            "Prev Close",
            f"{nifty_prev:,.2f}",
            f"{banknifty_prev:,.2f}",
            f"{vix_prev:,.2f}",
        ),
        (
            "Change",
            fmt_change(nifty_chg,     nifty_pct),
            fmt_change(banknifty_chg, banknifty_pct),
            fmt_change(vix_chg,       vix_pct),
        ),
    ]

    print(f"   ✅ {len(insight_rows)} insight rows ready (padded to 500 chars)")
    print(f"   ✅ {len(snapshot_rows)} snapshot rows ready")
    print()
    for (txt,) in insight_rows:
        print(f"   {txt}" if txt else "")
    print()
    for row in snapshot_rows:
        print(f"   {row}")

except Exception as e:
    print(f"   ❌ Failed to build rows: {e}")
    raise

# ── Step 2: Connect ────────────────────────────────────────────────
print("\n⏳ Step 2: Connecting to Redshift...")
try:
    conn = redshift_connector.connect(
        host=REDSHIFT_HOST,
        database=REDSHIFT_DB,
        user=REDSHIFT_USER,
        password=REDSHIFT_PWD,
        ssl=True,
        sslmode="verify-ca",
    )
    print(f"   ✅ Connected to {REDSHIFT_DB} on {REDSHIFT_HOST}")
except Exception as e:
    print(f"   ❌ Connection failed: {e}")
    raise

cursor = conn.cursor()

# ── Step 3: Truncate both tables ───────────────────────────────────
print("\n⏳ Step 3: Truncating tables...")
try:
    cursor.execute("TRUNCATE TABLE analytics_team.order_user_insight;")
    print("   ✅ order_user_insight truncated")
    cursor.execute("TRUNCATE TABLE analytics_team.market_snapshot;")
    print("   ✅ market_snapshot truncated")
except Exception as e:
    print(f"   ❌ Truncate failed: {e}")
    conn.rollback()
    cursor.close()
    conn.close()
    raise

# ── Step 4: Insert insights ────────────────────────────────────────
print("\n⏳ Step 4: Inserting insights...")
try:
    cursor.executemany(
        "INSERT INTO analytics_team.order_user_insight (insight_text) VALUES (%s)",
        insight_rows
    )
    print(f"   ✅ {len(insight_rows)} rows inserted")
except Exception as e:
    print(f"   ❌ Insert failed: {e}")
    conn.rollback()
    cursor.close()
    conn.close()
    raise

# ── Step 5: Insert snapshot ────────────────────────────────────────
print("\n⏳ Step 5: Inserting market snapshot...")
try:
    cursor.executemany(
        "INSERT INTO analytics_team.market_snapshot (metric, nifty, banknifty, india_vix) VALUES (%s, %s, %s, %s)",
        snapshot_rows
    )
    print(f"   ✅ {len(snapshot_rows)} rows inserted")
except Exception as e:
    print(f"   ❌ Insert failed: {e}")
    conn.rollback()
    cursor.close()
    conn.close()
    raise

# ── Commit & Close ─────────────────────────────────────────────────
conn.commit()
cursor.close()
conn.close()
print("\n   ✅ Committed & connection closed")

print(f"\n{'='*60}")
from datetime import datetime
import pytz
ist = pytz.timezone("Asia/Kolkata")
print(f"✅ REDSHIFT PUSH COMPLETE  [{time.time()-t_push:.2f}s]  |  {datetime.now(ist).strftime('%d %b %Y %H:%M:%S IST')}")
print(f"   Table 1 : analytics_team.order_user_insight")
print(f"   Table 2 : analytics_team.market_snapshot")
print(f"{'='*60}")


# In[11]:




