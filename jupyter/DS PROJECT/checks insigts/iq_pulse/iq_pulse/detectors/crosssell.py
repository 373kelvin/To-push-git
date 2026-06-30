"""Cross-sell detector (ML): which single-product users are about to expand.

Trains a propensity model on a historical observation/label split, scores the
current single-product base, and reports the size + ₹ value of the opportunity,
plus the most likely 'next product'. Also runs feature-drift (PSI) to decide if
a retrain is warranted - the self-learning hook.
"""
from __future__ import annotations

import numpy as np
import pandas as pd
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import roc_auc_score

from .base import Detector, DetectorContext
from .features import build_user_features, products_in_window, FEATURE_COLS
from ..insights.model import Insight, Severity
from ..learning.drift import drift_report


class CrossSellDetector(Detector):
    name = "crosssell"
    enabled_key = "detectors.crosssell.enabled"

    def detect(self, ctx: DetectorContext) -> list[Insight]:
        thr = float(ctx.cfg("detectors.crosssell.propensity_threshold", 0.65))
        ltv = float(ctx.cfg("economics.crosssell_ltv_uplift_inr", 2180))
        ev = ctx.events
        asof = ctx.asof
        obs = 60  # observation window length (days)

        # historical split for training
        train_obs_end = asof - pd.Timedelta(days=obs)
        train_obs_start = train_obs_end - pd.Timedelta(days=obs)
        lbl_start = train_obs_end + pd.Timedelta(days=1)
        if train_obs_start < ev["traded_date"].min():
            return []

        try:
            Xtr, ytr, _ = self._make_training(ev, train_obs_start, train_obs_end, lbl_start, asof)
            if Xtr is None or len(Xtr) < 300 or ytr.sum() < 20:
                return []
            model = RandomForestClassifier(
                n_estimators=200, max_depth=10, min_samples_leaf=15,
                class_weight="balanced", random_state=42, n_jobs=-1)
            model.fit(Xtr, ytr)
            try:
                auc = roc_auc_score(ytr, model.predict_proba(Xtr)[:, 1])
            except Exception:
                auc = float("nan")

            # score current single-product users
            cur_start = asof - pd.Timedelta(days=obs)
            prods = products_in_window(ev, cur_start, asof)
            single = prods[prods.apply(len) == 1]
            if single.empty:
                return []
            feats = build_user_features(ev, cur_start, asof).reindex(single.index).dropna()
            if feats.empty:
                return []
            proba = model.predict_proba(feats[FEATURE_COLS])[:, 1]
            scored = pd.Series(proba, index=feats.index)
            hot = scored[scored >= thr]

            # which product do expanders most often adopt (historical)?
            next_prod, next_share = self._popular_next_product(
                ev, train_obs_start, train_obs_end, lbl_start, asof)

            drift = drift_report(Xtr, feats[FEATURE_COLS], FEATURE_COLS)

            n_hot = int(len(hot))
            opportunity = n_hot * ltv
            importances = pd.Series(model.feature_importances_, index=FEATURE_COLS)
            top_feat = importances.sort_values(ascending=False).head(3)
            sev = Severity.WARN if n_hot > 0 else Severity.INFO

            ins = Insight(
                area="Product Mix",
                detector=self.name,
                metric="cross_sell_opportunity",
                title=f"{n_hot:,} single-product users primed to add a 2nd product "
                      f"(likely {next_prod})",
                narrative=(f"Model (train AUC {auc:.2f}) scored {len(scored):,} current "
                           f"single-product traders; {n_hot:,} have ≥{thr:.0%} expansion "
                           f"propensity. Historically {next_share:.0%} of expanders adopt "
                           f"{next_prod} next. Top drivers: "
                           f"{', '.join(top_feat.index)}. Est. upside ≈ ₹{opportunity/1e5:,.1f}L "
                           f"(@₹{ltv:,.0f} 6-mo uplift/user)."),
                direction="up",
                magnitude=round(n_hot / max(len(scored), 1), 3),
                value=float(n_hot),
                baseline=0.0,
                severity=sev,
                impact_inr=opportunity,
                confidence=0.6 if np.isnan(auc) else round(min(0.95, max(0.4, auc)), 2),
                recommended_action=(f"Hand the {n_hot:,} high-propensity users to CRM with a "
                                    f"{next_prod} nudge (education + first-trade incentive)."),
                segment={"cohort": "single_product"},
                evidence={"train_auc": None if np.isnan(auc) else round(float(auc), 3),
                          "threshold": thr, "scored_users": int(len(scored)),
                          "hot_users": n_hot, "likely_next_product": next_prod,
                          "next_product_share": round(float(next_share), 3),
                          "top_features": {k: round(float(v), 3) for k, v in top_feat.items()},
                          "drift": drift},
                cadence=ctx.cadence,
                asof=str(asof.date()),
            )
            out = [ins]
            if drift.get("retrain_recommended"):
                out.append(self._drift_insight(drift, asof, ctx))
            return out
        except Exception as e:  # keep the engine resilient
            return [Insight(area="Product Mix", detector=self.name,
                            metric="cross_sell_opportunity",
                            title="Cross-sell model skipped (insufficient/edge data)",
                            narrative=f"Detector could not train this run: {e}",
                            severity=Severity.INFO, confidence=0.2,
                            cadence=ctx.cadence, asof=str(asof.date()))]

    def _make_training(self, ev, obs_start, obs_end, lbl_start, lbl_end):
        prods_obs = products_in_window(ev, obs_start, obs_end)
        single = prods_obs[prods_obs.apply(len) == 1]
        if single.empty:
            return None, None, None
        feats = build_user_features(ev, obs_start, obs_end).reindex(single.index).dropna()
        prods_lbl = products_in_window(ev, lbl_start, lbl_end)
        y = []
        for uid in feats.index:
            before = prods_obs.get(uid, set())
            after = prods_lbl.get(uid, set())
            y.append(int(len(after - before) > 0))
        return feats[FEATURE_COLS], pd.Series(y, index=feats.index), single

    @staticmethod
    def _popular_next_product(ev, obs_start, obs_end, lbl_start, lbl_end):
        prods_obs = products_in_window(ev, obs_start, obs_end)
        single = prods_obs[prods_obs.apply(len) == 1]
        prods_lbl = products_in_window(ev, lbl_start, lbl_end)
        adopted = []
        for uid in single.index:
            new = prods_lbl.get(uid, set()) - prods_obs.get(uid, set())
            adopted.extend(list(new))
        if not adopted:
            return "MTF", 0.0
        vc = pd.Series(adopted).value_counts(normalize=True)
        return str(vc.index[0]), float(vc.iloc[0])

    @staticmethod
    def _drift_insight(drift, asof, ctx):
        return Insight(
            area="Product Mix", detector="crosssell",
            metric="model_drift",
            title="Cross-sell model: feature drift detected - retrain recommended",
            narrative=(f"PSI breached on {list(drift['drifted_features'])} "
                       f"(max PSI {drift['max_psi']:.2f}). Scoring distribution has moved "
                       f"away from training - schedule a retrain."),
            direction="up", magnitude=round(float(drift["max_psi"]), 3),
            severity=Severity.WARN, impact_inr=0.0, confidence=0.7,
            recommended_action="Trigger weekly retrain job on the latest window.",
            segment={"model": "crosssell"}, evidence=drift,
            cadence=ctx.cadence, asof=str(asof.date()))
