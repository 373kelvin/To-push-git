# IQ Pulse — Jupyter

Run the insight engine from your company Jupyter (Python 3.12).

## One-time setup (in Jupyter terminal or first cell)

```bash
pip install -r requirements.txt
```

Set Redshift credentials (same as your other notebooks):

```python
import os
os.environ["REDSHIFT_URI"] = "redshift+redshift_connector://jupyter_user_ro:PASSWORD@analytics-prod-bi.c75vxyvniarw.ap-south-1.redshift.amazonaws.com:5439/analytics_bi"
# URL-encode # as %23 and * as %2A in the password
```

Or copy `~/.cursor/db.env` values into a notebook cell.

## Open the notebook

`iq_pulse_run.ipynb` — run cells top to bottom.

## Paths

The notebook auto-finds the `iq_pulse/` package one folder up (`../iq_pulse`).
If you move folders, edit `IQ_PULSE_DIR` in cell 1.
