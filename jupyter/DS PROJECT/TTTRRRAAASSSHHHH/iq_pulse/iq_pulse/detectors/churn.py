"""Churn early-warning detector (ML): active high-value users likely to go inactive.

Label = no trade for `inactivity_days` after the observation window. Trains on a
historical split where the label window is fully observable, then scores the
current active base and flags high-value users entering high churn risk.
"""
from __future__ import annotations

import numpy as np
import pandas as pd
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import roc_auc_score

from .base import Detector, DetectorContext
from .features import build_user_features, products_in_window, FEATURE_COLS
from ..insights.model import Insight, Severity


class ChurnDetector(Detector):
    name = "churn"
    enabled_key = "detectors.churn.enabled"

    def detect(self, ctx: DetectorContext) -> list[Insight]:
        inactivity = int(ctx.cfg("detectors.churn.inactivity_days", 30))
        risk_thr = float(ctx.cfg("detectors.churn.risk_threshold", 0.6))
        ltv = float(ctx.cfg("economics.churn_ltv_inr", 1500))
        ev = ctx.events
        asof = ctx.asof
        obs = 60

        # training: observation window ends `inactivity` days before asof so the
        # churn label is fully observable within the data.
        tr_obs_end = asof - pd.Timedelta(days=inactivity)
        tr_obs_start = tr_obs_end - pd.Timedelta(days=obs)
        if tr_obs_start < ev["traded_date"].min():
            return []

        try:
            feats_tr = build_user_features(ev, tr_obs_start, tr_obs_end)
            if feats_tr.empty or len(feats_tr) < 300:
                return []
            future = ev[(ev["traded_date"] > tr_obs_end)
                        & (ev["traded_date"] <= tr_obs_end + pd.Timedelta(days=inactivity))]
            traded_after = set(future["client_id"].unique())
            y = pd.Series([int(uid not in traded_after) for uid in feats_tr.index],
                          index=feats_tr.index)
            if y.sum() < 20 or (len(y) - y.sum()) < 20:
                return []

            model = RandomForestClassifier(
                n_estimators=200, max_depth=10, min_samples_leaf=15,
                class_weight="balanced", random_state=42, n_jobs=-1)
            model.fit(feats_tr[FEATURE_COLS], y)
            try:
                auc = roc_auc_score(y, model.predict_proba(feats_tr[FEATURE_COLS])[:, 1])
            except Exception:
                auc = float("nan")

            # score current active base
            cur_start = asof - pd.Timedelta(days=obs)
            feats_now = build_user_features(ev, cur_start, asof)
            if feats_now.empty:
                return []
            risk = pd.Series(model.predict_proba(feats_now[FEATURE_COLS])[:, 1],
                             index=feats_now.index)
            # focus on high-value users (top quartile of brokerage)
            brok = feats_now["total_brokerage"]
            hv_cut = brok.quantile(0.75)
            high_value = feats_now[brok >= hv_cut]
            hv_risk = risk.reindex(high_value.index)
            at_risk = hv_risk[hv_risk >= risk_thr]
            n = int(len(at_risk))
            value_at_risk = float(high_value.loc[at_risk.index, "total_brokerage"].sum()) \
                if n else 0.0
            impact = max(value_at_risk, n * ltv)

            importances = pd.Series(model.feature_importances_, index=FEATURE_COLS)
            top_feat = importances.sort_values(ascending=False).head(3)
            sev = Severity.CRITICAL if n > 0 and value_at_risk > 5e5 else (
                Severity.WARN if n > 0 else Severity.INFO)

            return [Insight(
                area="Churn",
                detector=self.name,
                metric="churn_risk",
                title=f"{n:,} high-value traders at high {inactivity}-day churn risk",
                narrative=(f"Model (train AUC {auc:.2f}) flags {n:,} top-quartile-brokerage "
                           f"users with ≥{risk_thr:.0%} probability of no trade in the next "
                           f"{inactivity} days. Recent brokerage at stake ≈ "
                           f"₹{value_at_risk/1e5:,.1f}L. Top risk drivers: "
                           f"{', '.join(top_feat.index)}."),
                direction="down",
                magnitude=round(n / max(len(high_value), 1), 3),
                value=float(n),
                baseline=0.0,
                severity=sev,
                impact_inr=impact,
                confidence=0.6 if np.isnan(auc) else round(min(0.95, max(0.4, auc)), 2),
                recommended_action=("Trigger win-back (callbacks / targeted offers / research "
                                    "nudges) for these users this week, prioritised by ₹ value."),
                segment={"cohort": "high_value_active"},
                evidence={"train_auc": None if np.isnan(auc) else round(float(auc), 3),
                          "risk_threshold": risk_thr, "high_value_users": int(len(high_value)),
                          "at_risk": n, "brokerage_at_risk": round(value_at_risk, 0),
                          "top_features": {k: round(float(v), 3) for k, v in top_feat.items()}},
                cadence=ctx.cadence,
                asof=str(asof.date()),
            )]
        except Exception as e:
            return [Insight(area="Churn", detector=self.name, metric="churn_risk",
                            title="Churn model skipped (insufficient/edge data)",
                            narrative=f"Detector could not train this run: {e}",
                            severity=Severity.INFO, confidence=0.2,
                            cadence=ctx.cadence, asof=str(asof.date()))]
