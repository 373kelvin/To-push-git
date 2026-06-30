# IQ Pulse

A self-learning **insight engine** for Paytm Money PML trading/brokerage data.

It watches your data, finds what changed and *why* across many business areas,
quantifies the ₹ impact, learns what "normal" looks like, remembers what it already
told you, adapts to your feedback, and emits ranked **daily / weekly / monthly**
insight digests (plus on-demand answers).

> Full design: see [`SPEC.md`](./SPEC.md).

---

## Quickstart (zero credentials — runs on synthetic data)

```bash
cd iq_pulse
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt

# 1) generate a realistic sample panel (mirrors pml_product_orders_brokerage_table_v2)
.venv/bin/python -m iq_pulse.cli gen-data --days 200 --users 6000

# 2) run a daily digest (offline — uses generated CSV)
.venv/bin/python -m iq_pulse.cli --config config.local.yaml run --cadence daily

# 3) weekly / monthly
.venv/bin/python -m iq_pulse.cli --config config.local.yaml run --cadence weekly
.venv/bin/python -m iq_pulse.cli --config config.local.yaml run --cadence monthly

# 4) ask ad-hoc
.venv/bin/python -m iq_pulse.cli --config config.local.yaml ask --window 21 --area Revenue

# 5) give feedback (self-learning)
.venv/bin/python -m iq_pulse.cli --config config.local.yaml feedback <insight_id> up
```

Digests are written to `digests/` as Markdown + JSON.

## Point it at real data (Redshift — preferred)

Direct warehouse read is **much faster** than pulling millions of rows through Redash.

1. Copy `db.env.example` → `~/.cursor/db.env` and set `REDSHIFT_URI`
   (same connection string as your Jupyter notebooks).
2. In `config.yaml` set `source.kind: redshift` (default).
3. First run downloads into `data/events_live.parquet`; later runs reuse the cache
   for 12h (`cache_ttl_hours`).
4. Set `lookback_days` ≥ `baselines.min_history_days` (default 21).

```bash
.venv/bin/python -m iq_pulse.cli run --cadence daily
```

## Point it at real data (Redash — fallback)

Use Redash only for small extracts or when Redshift URI is unavailable.
Set `source.kind: redash`, put `REDASH_API_KEY` in `~/.cursor/redash.env`, and use
`https://redash-mf.paytmmoney.com`.

## Write insights back to a warehouse table (Redash dashboard source)

Add `--write` to any run, or set `writeback.enabled: true` in `config.yaml`:

```bash
python -m iq_pulse.cli run --cadence weekly --write
```

This upserts each run's insights into a **date-wise** table
(`analytics_team.iqpulse_insights`, one row per insight with an `asof` date),
so you can build a Redash dashboard on top of it. It is idempotent per
`(asof, cadence)` — re-running a date replaces that slice instead of duplicating.
A paste-ready `digests/writeback_<cadence>_<asof>.sql` is always emitted too, in
case API writes are blocked by permissions (just run it once in Redash).

In local/synthetic mode it writes a CSV mirror at `digests/iqpulse_insights.csv`.

## Use it inside a Jupyter notebook (no CLI needed)

If you already pull data in a notebook (e.g. via your warehouse connection), feed
that DataFrame straight in:

```python
import pandas as pd
import iq_pulse                      # ensure the iq_pulse/ folder is importable

events = pd.read_sql(my_query, conn) # must match the schema in data/schema.py
res = iq_pulse.run_on_dataframe(events, cadence="weekly")

print(res.markdown)                  # human digest
df = pd.DataFrame([i.to_dict() for i in res.insights])   # insights as a DataFrame
```

## Layout

```
iq_pulse/
  SPEC.md            full specification
  config.yaml        all knobs
  iq_pulse/
    data/            schema contract, sources, synthetic generator
    metrics/         KPI catalog + daily panel builder
    detectors/       anomaly, changepoint, trend, segment-shift, crosssell, churn, driver
    learning/        adaptive baselines, feedback weighting, drift
    insights/        Insight model, SQLite store (dedup+novelty), ranker, renderer
    engine.py        orchestrator
    cli.py           command-line interface
```
