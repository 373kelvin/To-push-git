# IQ Pulse — Self-Learning Insight Engine

**Owner:** Pratham Chowdhury (Analytics, Paytm Money)
**Status:** v0.1 — runnable reference implementation
**One-liner:** A continuously-learning engine that watches PML trading/brokerage data, detects what changed and why across many business areas, and emits ranked insights, flags, and early-warnings on daily / weekly / monthly cadence — without being told what to look for.

---

## 1. Why this exists

Dashboards answer questions you already thought to ask. They don't tell you *"FNO brokerage from Web users dropped 27% this week, 3σ below trend, ~₹4.1L at risk, and 80% of it came from Tier-2 traders who went quiet after the 21st."*

IQ Pulse is the layer on top of the data marts that:

1. **Computes** a wide panel of metrics across areas (revenue, users, product mix, trading behavior, cross-sell, churn).
2. **Detects** meaningful changes using a battery of independent detectors (not one model — many).
3. **Explains** each change (which segment / product / platform drove it) and quantifies **₹ impact**.
4. **Learns** what "normal" looks like (adaptive seasonal baselines), **remembers** what it already reported (novelty/dedup so you don't get the same insight twice), and **adapts** to analyst feedback (down-weights noisy detectors).
5. **Delivers** a ranked digest per cadence, and answers ad-hoc "what's interesting this week?" queries.

It is intentionally **not** a single supervised model. It is an ensemble of detectors whose outputs are normalized into a common `Insight` object, scored, deduped, and ranked.

---

## 2. Data contract — what the engine needs

The engine consumes a long ("event") fact table at **user × day × product** grain. This maps 1:1 to your existing `analytics_team.pml_product_orders_brokerage_table_v2`.

### 2.1 Required columns (the contract)

| Column | Type | Example | Notes |
|---|---|---|---|
| `client_id` | string/int | `1144704146` | user identifier |
| `traded_date` | date | `2026-05-29` | event day |
| `main_product` | category | `Equity`, `FNO` | top-level product |
| `sub_product` | category | `Delivery`, `Intraday`, `MTF`, `T5`, `FNO` | product line |
| `etf_flag` | int(0/1) | `1` | ETF instrument flag |
| `platform` | category | `Main`, `Web`, `Stock_sip` | order origin |
| `txn_type` | category | `B`, `S` | buy/sell |
| `original_order_type` | category | `MKT`, `LMT` | market vs limit |
| `investment_idea_flag` | int(0/1) | `0` | research-led order |
| `orders` | int | `2` | order count |
| `brokerage` | float | `20.0` | ₹ revenue |
| `turnover` | float | `3575850.0` | ₹ traded value |

### 2.2 Optional enrichments (improve insight quality if present)

| Column | Source | Used by |
|---|---|---|
| `first_trade_date` | `analytics_team.user_wise_onboarding` | tenure features, cohort drift |
| `acquisition_channel` | onboarding mart | acquisition-area insights |
| `city_tier` | user PII mart | segment-shift attribution |
| `mtf_interest` | `user_wise_brokerage_daily_v2` | revenue completeness |

### 2.3 Data sources (pluggable)

- `RedashSource` — pulls via the Redash API (same warehouse the MCP hits, **data source id 45 / Redshift - Analytics Team**). Reads only; creates **new** scratch queries, never edits existing ones.
- `CSVSource` — reads a local extract (for offline/dev).
- `SyntheticSource` — generates a realistic panel mirroring the contract (ships with the repo so the engine runs with zero credentials).

Switching sources is a one-line config change; the rest of the engine is source-agnostic.

---

## 3. Metric layer

Raw events are rolled up into a **daily metric panel**: one row per `(date, metric, segment)` with a numeric `value`.

### 3.1 Areas & example metrics

| Area | Metrics |
|---|---|
| **Revenue** | total_brokerage, eq_brokerage, fno_brokerage, mtf_brokerage, intraday_brokerage, delivery_brokerage, etf_brokerage, sip_brokerage, brokerage_per_order |
| **Users** | mtu (active users), new_traders, returning_traders, single_product_users, multi_product_users |
| **Product mix** | cross_sell_rate (multi/total), product_share_* , avg_products_per_user |
| **Trading behavior** | orders, turnover, avg_ticket, buy_sell_ratio, mkt_lmt_ratio, investment_idea_share |
| **Acquisition** | first_trade_conversions, days_to_first_trade |
| **Churn/retention** | active_30d, dormant_rate, reactivations |

### 3.2 Segmentation

Every metric can be sliced by any combination of: `main_product`, `sub_product`, `platform`, `etf_flag`, `txn_type`, `original_order_type` (+ optional enrichments). The panel is built at total + key 1-dimensional slices by default; the **segment-shift detector** drills deeper on demand.

---

## 4. Detectors (the "many models")

Each detector is a class implementing `detect(panel, context) -> list[Insight]`. They are independent and run in parallel. New detectors are added by dropping a class in `detectors/` and registering it.

| Detector | Technique | Example insight |
|---|---|---|
| **AnomalyDetector** | Seasonal baseline (weekday median over trailing window) + robust MAD z-score on residual | "FNO brokerage = ₹3.1L, 3.2σ below expected ₹4.4L." |
| **ChangepointDetector** | Rolling-window mean-shift / CUSUM scan | "Cross-sell rate stepped down from 18%→14% around May 12 and held." |
| **SegmentShiftDetector** | Contribution decomposition (Δmetric attributed to each segment) | "72% of the brokerage drop came from Web-platform FNO." |
| **TrendDetector** | Robust linear slope over trailing window + significance | "MTF brokerage trending +6%/week for 4 weeks." |
| **CrossSellDetector** | ML: multi-class next-best-product propensity (RandomForest) | "8,400 Delivery-only users have >70% MTF-adoption propensity (~₹1.8Cr opportunity)." |
| **ChurnDetector** | ML: 30-day inactivity propensity on active high-value users | "1,250 high-brokerage users entered high churn-risk this week." |
| **DriverDetector** | Rolling correlation / mutual-information discovery between metrics | "Drop in investment_idea_share leads FNO brokerage decline by ~3 days." |

All detector outputs are normalized to the common `Insight` schema (§6).

---

## 5. Self-learning loop

This is what makes it more than a cron of SQL alerts.

1. **Adaptive baselines** (`learning/baselines.py`)
   - The "normal" band for every metric is re-estimated each run from a trailing window, capturing weekday seasonality and recent level. As the business grows, thresholds move with it — no hardcoded limits.

2. **Novelty & memory** (`insights/store.py`)
   - Every emitted insight is fingerprinted (area+metric+segment+direction) and stored in SQLite. A near-duplicate fired recently → its **novelty** score decays, so you don't get the same warning daily. Re-escalates only if it worsens materially.

3. **Feedback re-weighting** (`learning/feedback.py`)
   - Analysts mark insights useful / not useful (`iqpulse feedback <id> up|down`). Each detector carries a **trust weight** updated from its hit-rate (a simple Beta/Thompson-style update). Noisy detectors get quieter; reliable ones rank higher.

4. **Model & data drift** (`learning/drift.py`)
   - ML detectors (cross-sell, churn) track input-feature distribution drift (PSI) and label/score drift. When drift breaches a threshold, the engine flags "retrain needed" and the scheduled job retrains on the latest window — the models keep learning from themselves.

5. **Retraining cadence**
   - Cross-sell / churn models retrain weekly on a rolling observation/label split (same pattern as the existing F&O churn draft). Baselines update every run.

---

## 6. The `Insight` object (common currency)

```text
Insight(
  id, ts_generated, cadence,
  area, detector, metric, segment,
  title, narrative,
  direction (up|down|flat), magnitude (Δ% or σ),
  value, baseline,
  severity (info|warn|critical), severity_score [0..1],
  impact_inr,                      # estimated ₹ at stake
  confidence [0..1],
  recommended_action,
  evidence {..raw numbers..},
  novelty [0..1],                  # filled by store
  score                            # final rank = f(severity, impact, novelty, trust, confidence)
)
```

### Ranking

```
score = w1*severity_score + w2*norm(impact_inr) + w3*novelty
        + w4*confidence + w5*detector_trust
```
Weights live in `config.yaml` and are themselves nudged by feedback over time.

---

## 7. Cadence & delivery

| Cadence | What runs | Output |
|---|---|---|
| **Daily** | anomaly, segment-shift, churn-watch on yesterday | Top-N daily digest |
| **Weekly** | + changepoint, trend, cross-sell refresh, WoW attribution | Weekly digest + model retrain |
| **Monthly** | + cohort/retention drift, MoM structural review | Monthly executive brief |
| **Ad-hoc** | `iqpulse ask --window 14d --area revenue` | On-demand ranked insights |

Outputs: structured `JSON` (for pipelines / Redash ingestion / Slack), human-readable `Markdown` digest, and optional charts. A digest can be pushed back into Redash as a table or sent to Slack/email.

---

## 8. Architecture

```
            ┌─────────────┐
            │  Data source │  Redash(RA-45) | CSV | Synthetic
            └──────┬──────┘
                   │ events (user×day×product)
            ┌──────▼──────┐
            │ Metric panel │  catalog + builder  → (date, metric, segment, value)
            └──────┬──────┘
                   │
   ┌───────────────┼───────────────────────────┐
   │        Detector ensemble (parallel)        │
   │ anomaly changepoint trend segshift         │
   │ crosssell(ML) churn(ML) driver             │
   └───────────────┬───────────────────────────┘
                   │ Insight[]
        ┌──────────▼───────────┐    ┌──────────────────┐
        │ Store (SQLite)        │◄──►│ Self-learning     │
        │ dedup + novelty +     │    │ baselines/feedback│
        │ feedback + drift log  │    │ /drift            │
        └──────────┬───────────┘    └──────────────────┘
                   │ ranked
            ┌──────▼──────┐
            │  Renderer    │  Markdown / JSON / charts
            └─────────────┘
```

## 9. Tech stack

- Python 3.11+, pandas, numpy, scipy, scikit-learn (all already installed in this project)
- SQLite (stdlib) for the insight + feedback + baseline store
- PyYAML for config
- matplotlib for optional digest charts
- No heavyweight/uninstallable deps (no Prophet/ruptures) — changepoint & seasonality are implemented from first principles so it runs anywhere.

## 10. Roadmap

- v0.1 (this repo): full engine on synthetic + CSV; Redash adapter; daily/weekly/monthly/adhoc; anomaly/changepoint/trend/segshift/crosssell/churn/driver; store+novelty+feedback+drift.
- v0.2: Slack delivery, Redash write-back table, parameterized backfill.
- v0.3: causal attribution (uplift) for actions; auto-generated SQL for any flagged segment.
