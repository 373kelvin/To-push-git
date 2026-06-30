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
pip install -r requirements.txt

# 1) generate a realistic sample panel (mirrors pml_product_orders_brokerage_table_v2)
python -m iq_pulse.cli gen-data --days 200 --users 6000

# 2) run a daily digest
python -m iq_pulse.cli run --cadence daily

# 3) weekly / monthly
python -m iq_pulse.cli run --cadence weekly
python -m iq_pulse.cli run --cadence monthly

# 4) ask ad-hoc
python -m iq_pulse.cli ask --window 21 --area Revenue

# 5) give feedback (self-learning)
python -m iq_pulse.cli feedback <insight_id> up
```

Digests are written to `digests/` as Markdown + JSON.

## Point it at real data (Redash)

Edit `config.yaml` → `source.kind: redash`, set `REDASH_API_KEY` in your env, then run
the same commands. The Redash adapter only **reads** and creates **new** scratch queries;
it never edits your existing queries.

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
