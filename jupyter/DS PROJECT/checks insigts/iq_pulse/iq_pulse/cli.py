"""IQ Pulse command-line interface.

Examples:
  python -m iq_pulse.cli gen-data --days 200 --users 6000
  python -m iq_pulse.cli run --cadence daily
  python -m iq_pulse.cli run --cadence weekly --asof 2026-05-29
  python -m iq_pulse.cli ask --window 21 --area Revenue
  python -m iq_pulse.cli feedback <insight_id> up
"""
from __future__ import annotations

import argparse
import sys

from .config import Config
from .data.synth import generate_events


def _cmd_gen_data(args):
    cfg = Config.load(args.config)
    df = generate_events(days=args.days, users=args.users, seed=args.seed)
    out = cfg.path("data/events.csv")
    out.parent.mkdir(parents=True, exist_ok=True)
    df.to_csv(out, index=False)
    print(f"Wrote {len(df):,} events for {df['client_id'].nunique():,} users -> {out}")
    print(f"Date range: {df['traded_date'].min().date()} .. {df['traded_date'].max().date()}")


def _cmd_run(args):
    from .engine import Engine
    cfg = Config.load(args.config)
    eng = Engine(cfg)
    res = eng.run(cadence=args.cadence, asof=args.asof, area=args.area,
                  write_back=True if args.write else None)
    print(res.markdown)
    print(f"\n[saved digest -> digests/{args.cadence}_{res.asof.date()}.md]")
    eng.close()


def _cmd_ask(args):
    from .engine import Engine
    cfg = Config.load(args.config)
    eng = Engine(cfg)
    res = eng.run(cadence="adhoc", asof=args.asof, area=args.area,
                  window_days=args.window, persist=False, write_files=False)
    print(res.markdown)
    eng.close()


def _cmd_feedback(args):
    from .engine import Engine
    cfg = Config.load(args.config)
    eng = Engine(cfg)
    print(eng.feedback(args.insight_id, args.vote))
    eng.close()


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(prog="iqpulse", description="IQ Pulse insight engine")
    p.add_argument("--config", default=None, help="path to config.yaml")
    sub = p.add_subparsers(dest="cmd", required=True)

    g = sub.add_parser("gen-data", help="generate a synthetic event panel")
    g.add_argument("--days", type=int, default=200)
    g.add_argument("--users", type=int, default=6000)
    g.add_argument("--seed", type=int, default=7)
    g.set_defaults(func=_cmd_gen_data)

    r = sub.add_parser("run", help="run a cadence digest")
    r.add_argument("--cadence", choices=["daily", "weekly", "monthly"], default="daily")
    r.add_argument("--asof", default=None, help="YYYY-MM-DD (defaults to latest date)")
    r.add_argument("--area", default=None, help="filter to one area")
    r.add_argument("--write", action="store_true",
                   help="write insights to the warehouse table (date-wise insight log)")
    r.set_defaults(func=_cmd_run)

    a = sub.add_parser("ask", help="ad-hoc insight query")
    a.add_argument("--window", type=int, default=14)
    a.add_argument("--asof", default=None)
    a.add_argument("--area", default=None)
    a.set_defaults(func=_cmd_ask)

    f = sub.add_parser("feedback", help="teach the engine (up/down a detector)")
    f.add_argument("insight_id")
    f.add_argument("vote", choices=["up", "down"])
    f.set_defaults(func=_cmd_feedback)
    return p


def main(argv=None):
    args = build_parser().parse_args(argv if argv is not None else sys.argv[1:])
    args.func(args)


if __name__ == "__main__":
    main()
