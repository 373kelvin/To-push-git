"""IQ Pulse - a self-learning insight engine for PML trading/brokerage data."""

__version__ = "0.1.0"


def run_on_dataframe(events, cadence="weekly", asof=None, area=None,
                     config_path=None, write_back=False, persist=True):
    """Notebook-friendly entry point.

    Feed an events DataFrame you already pulled (must match the data contract in
    data/schema.py) and get back a RunResult with .insights / .markdown / .json.

    Example (in company Jupyter):
        import pandas as pd, iq_pulse
        events = pd.read_sql(my_query, conn)        # your own warehouse connection
        res = iq_pulse.run_on_dataframe(events, cadence="weekly")
        print(res.markdown)
        df_insights = pd.DataFrame([i.to_dict() for i in res.insights])
    """
    from .config import Config
    from .engine import Engine

    cfg = Config.load(config_path)
    eng = Engine(cfg)
    try:
        return eng.run(cadence=cadence, asof=asof, area=area, events=events,
                       write_back=write_back, persist=persist, write_files=False)
    finally:
        eng.close()
