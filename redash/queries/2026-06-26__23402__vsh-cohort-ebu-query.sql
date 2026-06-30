-- Redash query export
-- id: 23402
-- name: VSH cohort ebu query
-- created_at: 2026-06-25T22:26:49.436Z
-- updated_at: 2026-06-26T07:12:43.429Z
-- tags: (none)
-- categories: retention, mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH

-- ── STEP 1: Base user + per-product order aggregation ────────────────────────
base AS (
    SELECT
        a.user_id,
        a.first_trade_date,
        a.last_trade_date,
        a.last_visited_date,
        a.cltv,
        a.tnc_accepted,                                                  -- *** ADDED
        a.first_trade_bucket,      -- NEW
        a.app_platform,            -- NEW
        a.app_version,             -- NEW
        a.eq_aum,

        -- FNO
        MAX(CASE WHEN o.segment = 'D'
            THEN CAST(o.good_till_days_date AS DATE) END)               AS fno_last_trade_dt,
        COUNT(DISTINCT CASE WHEN o.segment = 'D'
            THEN o.exch_order_no END)                                    AS fno_orders,

        -- Equity (excluding MTF)
        MAX(CASE WHEN o.segment = 'E'
                 AND (o.product_name IS NULL OR o.product_name <> 'MTF')
            THEN CAST(o.good_till_days_date AS DATE) END)               AS equity_last_trade_dt,
        COUNT(DISTINCT CASE WHEN o.segment = 'E'
                 AND (o.product_name IS NULL OR o.product_name <> 'MTF')
            THEN o.exch_order_no END)                                    AS equity_orders,

        -- MTF
        MAX(CASE WHEN o.product_name = 'MTF'
            THEN CAST(o.good_till_days_date AS DATE) END)               AS mtf_last_trade_dt,
        COUNT(DISTINCT CASE WHEN o.product_name = 'MTF'
            THEN o.exch_order_no END)                                    AS mtf_orders,

        -- Latest product traded (by most recent date)
        CASE
            WHEN MAX(o.good_till_days_date) = MAX(CASE WHEN o.segment = 'D'
                     THEN o.good_till_days_date END)                    THEN 'FNO'
            WHEN MAX(o.good_till_days_date) = MAX(CASE WHEN o.product_name = 'MTF'
                     THEN o.good_till_days_date END)                    THEN 'MTF'
            WHEN MAX(o.good_till_days_date) = MAX(CASE WHEN o.segment = 'E'
                     AND (o.product_name IS NULL OR o.product_name <> 'MTF')
                     THEN o.good_till_days_date END)                    THEN 'Equity'
            ELSE 'no_trade'
        END AS latest_product_flag,

        -- Original cohort (kept for reference)
        CASE
            WHEN COUNT(DISTINCT CASE WHEN o.segment = 'D' THEN o.exch_order_no END) > 0
                 AND a.cltv >= 100                                       THEN 'FNO_GT100'
            WHEN COUNT(DISTINCT CASE WHEN o.segment = 'D' THEN o.exch_order_no END) <= 0
                 AND COUNT(DISTINCT CASE WHEN o.product_name = 'MTF' THEN o.exch_order_no END) > 0
                 AND a.cltv >= 100                                       THEN 'MTF_GT100'
            WHEN COUNT(DISTINCT CASE WHEN o.segment = 'D' THEN o.exch_order_no END) <= 0
                 AND COUNT(DISTINCT CASE WHEN o.product_name = 'MTF' THEN o.exch_order_no END) <= 0
                 AND COUNT(DISTINCT CASE WHEN o.segment = 'E'
                     AND (o.product_name IS NULL OR o.product_name <> 'MTF')
                     THEN o.exch_order_no END) > 0
                 AND a.cltv >= 100                                       THEN 'EQ_GT100'
            WHEN COUNT(DISTINCT CASE WHEN o.segment = 'D' THEN o.exch_order_no END) > 0
                 AND a.cltv < 100                                        THEN 'FNO_LT100'
            WHEN COUNT(DISTINCT CASE WHEN o.segment = 'D' THEN o.exch_order_no END) <= 0
                 AND COUNT(DISTINCT CASE WHEN o.product_name = 'MTF' THEN o.exch_order_no END) > 0
                 AND a.cltv < 100                                        THEN 'MTF_LT100'
            WHEN COUNT(DISTINCT CASE WHEN o.segment = 'D' THEN o.exch_order_no END) <= 0
                 AND COUNT(DISTINCT CASE WHEN o.product_name = 'MTF' THEN o.exch_order_no END) <= 0
                 AND COUNT(DISTINCT CASE WHEN o.segment = 'E'
                     AND (o.product_name IS NULL OR o.product_name <> 'MTF')
                     THEN o.exch_order_no END) > 0
                 AND a.cltv < 100                                        THEN 'EQ_LT100'
        END AS original_cohort,

        TO_CHAR(a.first_trade_date, 'YYYY-MM')                          AS ftm,

        CASE
            WHEN a.first_trade_date IS NULL THEN NULL
            ELSE 'M' || DATEDIFF(month, a.first_trade_date, CURRENT_DATE)
        END AS tenure,

        CASE
            WHEN a.first_trade_date IS NULL THEN NULL
            WHEN DATEDIFF(month, a.first_trade_date, CURRENT_DATE) = 0  THEN 'M0'
            WHEN DATEDIFF(month, a.first_trade_date, CURRENT_DATE) = 1  THEN 'M1'
            WHEN DATEDIFF(month, a.first_trade_date, CURRENT_DATE) = 2  THEN 'M2'
            WHEN DATEDIFF(month, a.first_trade_date, CURRENT_DATE) = 3  THEN 'M3'
            WHEN DATEDIFF(month, a.first_trade_date, CURRENT_DATE) BETWEEN 4  AND 6  THEN 'M4-M6'
            WHEN DATEDIFF(month, a.first_trade_date, CURRENT_DATE) BETWEEN 7  AND 12 THEN 'M7-M12'
            WHEN DATEDIFF(month, a.first_trade_date, CURRENT_DATE) BETWEEN 13 AND 24 THEN 'M13-M24'
            ELSE 'M24+'
        END AS bucketization,

        CURRENT_DATE::DATE - a.last_trade_date::DATE                    AS ltd,
        CURRENT_DATE::DATE - a.last_visited_date::DATE                  AS lvd,
        CASE
            WHEN TO_CHAR(a.last_trade_date, 'YYYY-MM') = TO_CHAR(CURRENT_DATE, 'YYYY-MM')
            THEN 'MTU' ELSE 'NON-MTU'
        END AS mtu_nonmtu,

        CASE WHEN CURRENT_DATE::DATE - a.last_trade_date::DATE > 730
            THEN 'dormant' END                                           AS dormant,

        a.city,
        a.state

    FROM analytics_team.ever_traded_users_behavoiour4 a
    LEFT JOIN eq_summary.order_summary o
        ON  a.user_id = o.client_id
        AND o.traded_qty > 0
        AND o.good_till_days_date IS NOT NULL
    GROUP BY
        a.user_id, a.first_trade_date, a.last_trade_date,
        a.last_visited_date, a.cltv, a.city, a.state,
        a.tnc_accepted ,                                                  -- *** ADDED
        a.first_trade_bucket,      -- NEW
        a.app_platform,            -- NEW
        a.app_version,
        a.eq_aum                  -- NEW
),

-- ── STEP 2: Per-product LTD (days since last trade) ─────────────────────────
ltd_calc AS (
    SELECT
        *,
        -- LTD and LVD bucket labels (computed here where we can safely reference ltd/lvd from base)
        CASE
            WHEN ltd <= 7    THEN '<=7 days'
            WHEN ltd <= 15   THEN '7-15 days'
            WHEN ltd <= 30   THEN '16-30 days'
            WHEN ltd <= 60   THEN '30-60 days'
            WHEN ltd <= 180  THEN '60-180 days'
            WHEN ltd <= 360  THEN '180-360 days'
            WHEN ltd <= 730  THEN '360-720 days'
            ELSE '>720 days'
        END AS ltd_bucket,
        CASE
            WHEN lvd <= 7    THEN '<=7 days'
            WHEN lvd <= 15   THEN '7-15 days'
            WHEN lvd <= 30   THEN '16-30 days'
            WHEN lvd <= 60   THEN '30-60 days'
            WHEN lvd <= 180  THEN '60-180 days'
            WHEN lvd <= 360  THEN '180-360 days'
            WHEN lvd <= 730  THEN '360-720 days'
            ELSE '>720 days'
        END AS lvd_bucket,
        CASE WHEN fno_last_trade_dt   IS NOT NULL
            THEN CURRENT_DATE::DATE - fno_last_trade_dt   END           AS fno_ltd,
        CASE WHEN equity_last_trade_dt IS NOT NULL
            THEN CURRENT_DATE::DATE - equity_last_trade_dt END          AS eq_ltd,
        CASE WHEN mtf_last_trade_dt   IS NOT NULL
            THEN CURRENT_DATE::DATE - mtf_last_trade_dt   END           AS mtf_ltd,

        -- Product flags
        CASE WHEN fno_orders    > 0 THEN 'Y' ELSE 'N' END              AS has_fno,
        CASE WHEN equity_orders > 0 THEN 'Y' ELSE 'N' END              AS has_eq,
        CASE WHEN mtf_orders    > 0 THEN 'Y' ELSE 'N' END              AS has_mtf,

        fno_orders + equity_orders + mtf_orders                         AS total_orders,

        -- Tenure in months
        ROUND(DATEDIFF(day, first_trade_date, CURRENT_DATE) / 30.44, 1) AS tenure_months,

        -- Weighted revenues (FNO ×1.5, MTF ×1.2, EQ ×1.0 | Rs 20/order)
        fno_orders    * 20 * 1.5                                        AS fno_wrev,
        mtf_orders    * 20 * 1.2                                        AS mtf_wrev,
        equity_orders * 20 * 1.0                                        AS eq_wrev,
        GREATEST(fno_orders * 20 * 1.5
               + mtf_orders * 20 * 1.2
               + equity_orders * 20 * 1.0, 1)                          AS tot_wrev

    FROM base
),

-- ── STEP 3: Recentness scores per product (0-100) ───────────────────────────
-- Higher score = more recently traded in that product
recentness AS (
    SELECT
        *,

        -- FNO recentness (0-100)
        CASE
            WHEN fno_ltd IS NULL    THEN 0
            WHEN fno_ltd <= 3       THEN 100
            WHEN fno_ltd <= 7       THEN 90
            WHEN fno_ltd <= 15      THEN 75
            WHEN fno_ltd <= 30      THEN 55
            WHEN fno_ltd <= 60      THEN 35
            WHEN fno_ltd <= 180     THEN 15
            WHEN fno_ltd <= 360     THEN 5
            ELSE 0
        END AS fno_recentness,

        -- EQ recentness (0-100)
        CASE
            WHEN eq_ltd IS NULL     THEN 0
            WHEN eq_ltd <= 3        THEN 100
            WHEN eq_ltd <= 7        THEN 90
            WHEN eq_ltd <= 15       THEN 75
            WHEN eq_ltd <= 30       THEN 55
            WHEN eq_ltd <= 60       THEN 35
            WHEN eq_ltd <= 180      THEN 15
            WHEN eq_ltd <= 360      THEN 5
            ELSE 0
        END AS eq_recentness,

        -- MTF recentness (0-100)
        CASE
            WHEN mtf_ltd IS NULL    THEN 0
            WHEN mtf_ltd <= 3       THEN 100
            WHEN mtf_ltd <= 7       THEN 90
            WHEN mtf_ltd <= 15      THEN 75
            WHEN mtf_ltd <= 30      THEN 55
            WHEN mtf_ltd <= 60      THEN 35
            WHEN mtf_ltd <= 180     THEN 15
            WHEN mtf_ltd <= 360     THEN 5
            ELSE 0
        END AS mtf_recentness,

        -- App visit intent score (0-100) from LVD
        CASE
            WHEN lvd <= 1           THEN 100
            WHEN lvd <= 7           THEN 90
            WHEN lvd <= 15          THEN 70
            WHEN lvd <= 30          THEN 50
            WHEN lvd <= 60          THEN 30
            WHEN lvd <= 180         THEN 10
            ELSE 0
        END AS visit_score

    FROM ltd_calc
),

-- ── STEP 4: PAS (Product Affinity Score) per product (0-100) ────────────────
-- PAS = 40% order_share + 30% recentness + 20% revenue_share + 10% visit_intent
-- Weights: pas_ord=0.40, pas_rec=0.30, pas_rev=0.20, pas_vis=0.10
pas_calc AS (
    SELECT
        *,

        -- Order shares (0-100)
        CASE WHEN total_orders > 0
            THEN ROUND(fno_orders    * 100.0 / total_orders, 1) ELSE 0 END AS fno_order_share,
        CASE WHEN total_orders > 0
            THEN ROUND(equity_orders * 100.0 / total_orders, 1) ELSE 0 END AS eq_order_share,
        CASE WHEN total_orders > 0
            THEN ROUND(mtf_orders    * 100.0 / total_orders, 1) ELSE 0 END AS mtf_order_share,

        -- Revenue shares (0-100)
        ROUND(fno_wrev * 100.0 / tot_wrev, 1)                             AS fno_rev_share,
        ROUND(eq_wrev  * 100.0 / tot_wrev, 1)                             AS eq_rev_share,
        ROUND(mtf_wrev * 100.0 / tot_wrev, 1)                             AS mtf_rev_share,

        -- PAS scores (0 if never traded that product)
        CASE WHEN has_fno = 'Y' THEN ROUND(
            0.40 * CASE WHEN total_orders > 0 THEN fno_orders    * 100.0 / total_orders ELSE 0 END
          + 0.30 * CASE WHEN fno_ltd IS NULL THEN 0
                        WHEN fno_ltd <= 3   THEN 100 WHEN fno_ltd <= 7   THEN 90
                        WHEN fno_ltd <= 15  THEN 75  WHEN fno_ltd <= 30  THEN 55
                        WHEN fno_ltd <= 60  THEN 35  WHEN fno_ltd <= 180 THEN 15
                        WHEN fno_ltd <= 360 THEN 5   ELSE 0 END
          + 0.20 * (fno_wrev * 100.0 / tot_wrev)
          + 0.10 * CASE WHEN lvd <= 1  THEN 100 WHEN lvd <= 7   THEN 90
                        WHEN lvd <= 15 THEN 70  WHEN lvd <= 30  THEN 50
                        WHEN lvd <= 60 THEN 30  WHEN lvd <= 180 THEN 10 ELSE 0 END
        , 1) ELSE 0 END AS pas_fno,

        CASE WHEN has_eq = 'Y' THEN ROUND(
            0.40 * CASE WHEN total_orders > 0 THEN equity_orders * 100.0 / total_orders ELSE 0 END
          + 0.30 * CASE WHEN eq_ltd IS NULL  THEN 0
                        WHEN eq_ltd <= 3    THEN 100 WHEN eq_ltd <= 7   THEN 90
                        WHEN eq_ltd <= 15   THEN 75  WHEN eq_ltd <= 30  THEN 55
                        WHEN eq_ltd <= 60   THEN 35  WHEN eq_ltd <= 180 THEN 15
                        WHEN eq_ltd <= 360  THEN 5   ELSE 0 END
          + 0.20 * (eq_wrev * 100.0 / tot_wrev)
          + 0.10 * CASE WHEN lvd <= 1  THEN 100 WHEN lvd <= 7   THEN 90
                        WHEN lvd <= 15 THEN 70  WHEN lvd <= 30  THEN 50
                        WHEN lvd <= 60 THEN 30  WHEN lvd <= 180 THEN 10 ELSE 0 END
        , 1) ELSE 0 END AS pas_eq,

        CASE WHEN has_mtf = 'Y' THEN ROUND(
            0.40 * CASE WHEN total_orders > 0 THEN mtf_orders * 100.0 / total_orders ELSE 0 END
          + 0.30 * CASE WHEN mtf_ltd IS NULL  THEN 0
                        WHEN mtf_ltd <= 3    THEN 100 WHEN mtf_ltd <= 7   THEN 90
                        WHEN mtf_ltd <= 15   THEN 75  WHEN mtf_ltd <= 30  THEN 55
                        WHEN mtf_ltd <= 60   THEN 35  WHEN mtf_ltd <= 180 THEN 15
                        WHEN mtf_ltd <= 360  THEN 5   ELSE 0 END
          + 0.20 * (mtf_wrev * 100.0 / tot_wrev)
          + 0.10 * CASE WHEN lvd <= 1  THEN 100 WHEN lvd <= 7   THEN 90
                        WHEN lvd <= 15 THEN 70  WHEN lvd <= 30  THEN 50
                        WHEN lvd <= 60 THEN 30  WHEN lvd <= 180 THEN 10 ELSE 0 END
        , 1) ELSE 0 END AS pas_mtf

    FROM recentness
),

-- ── STEP 5: Affinity ranking + Layer outputs ─────────────────────────────────
layers AS (
    SELECT
        *,

        -- Primary affinity: highest PAS wins
        CASE
            WHEN pas_fno >= pas_eq AND pas_fno >= pas_mtf   THEN 'FNO'
            WHEN pas_mtf >= pas_fno AND pas_mtf >= pas_eq   THEN 'MTF'
            ELSE 'EQ'
        END AS primary_affinity,

        -- Secondary affinity
        CASE
            WHEN (CASE WHEN pas_fno >= pas_eq AND pas_fno >= pas_mtf THEN 'FNO'
                       WHEN pas_mtf >= pas_fno AND pas_mtf >= pas_eq THEN 'MTF'
                       ELSE 'EQ' END) = 'FNO'
                 THEN CASE WHEN pas_mtf >= pas_eq THEN 'MTF' ELSE 'EQ' END
            WHEN (CASE WHEN pas_fno >= pas_eq AND pas_fno >= pas_mtf THEN 'FNO'
                       WHEN pas_mtf >= pas_fno AND pas_mtf >= pas_eq THEN 'MTF'
                       ELSE 'EQ' END) = 'MTF'
                 THEN CASE WHEN pas_fno >= pas_eq THEN 'FNO' ELSE 'EQ' END
            ELSE CASE WHEN pas_fno >= pas_mtf THEN 'FNO' ELSE 'MTF' END
        END AS secondary_affinity,

        -- Value tier (CLTV percentile against full user base)
        CASE
            WHEN cltv >= PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY cltv)
                 OVER ()                                                  THEN 'Whale'
            WHEN cltv >= PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY cltv)
                 OVER ()                                                  THEN 'HNI Active'
            WHEN cltv >= PERCENTILE_CONT(0.80) WITHIN GROUP (ORDER BY cltv)
                 OVER ()                                                  THEN 'High Value'
            WHEN cltv >= PERCENTILE_CONT(0.60) WITHIN GROUP (ORDER BY cltv)
                 OVER ()                                                  THEN 'Mid Value'
            ELSE                                                               'Low Value'
        END AS value_tier,

        -- Product penetration: which combination has user ever traded
        CASE
            WHEN has_fno = 'Y' AND has_eq = 'Y' AND has_mtf = 'Y' THEN 'ALL_3'
            WHEN has_fno = 'Y' AND has_eq = 'Y'                    THEN 'EQ_FNO'
            WHEN has_fno = 'Y' AND has_mtf = 'Y'                   THEN 'FNO_MTF'
            WHEN has_eq  = 'Y' AND has_mtf = 'Y'                   THEN 'EQ_MTF'
            WHEN has_fno = 'Y'                                      THEN 'FNO_ONLY'
            WHEN has_mtf = 'Y'                                      THEN 'MTF_ONLY'
            ELSE                                                          'EQ_ONLY'
        END AS product_penetration,

        -- Lifecycle stage from tenure months
        CASE
            WHEN tenure_months IS NULL   THEN 'Unknown'
            WHEN tenure_months < 1       THEN 'New'
            WHEN tenure_months < 3       THEN 'Early_Activated'
            WHEN tenure_months < 12      THEN 'Habit_Formed'
            WHEN tenure_months < 24      THEN 'Mature_Trader'
            ELSE                              'Veteran'
        END AS lifecycle_stage,

        -- Per-product activity state (Hyper_Active → Churned)
        CASE
            WHEN has_fno  = 'N'  THEN 'Never'
            WHEN fno_ltd  IS NULL THEN 'Never'
            WHEN fno_ltd  <= 3   THEN 'Hyper_Active'
            WHEN fno_ltd  <= 7   THEN 'Active'
            WHEN fno_ltd  <= 15  THEN 'Cooling'
            WHEN fno_ltd  <= 30  THEN 'At_Risk'
            WHEN fno_ltd  <= 60  THEN 'Dormant'
            ELSE                      'Churned'
        END AS fno_state,

        CASE
            WHEN has_eq   = 'N'  THEN 'Never'
            WHEN eq_ltd   IS NULL THEN 'Never'
            WHEN eq_ltd   <= 3   THEN 'Hyper_Active'
            WHEN eq_ltd   <= 7   THEN 'Active'
            WHEN eq_ltd   <= 15  THEN 'Cooling'
            WHEN eq_ltd   <= 30  THEN 'At_Risk'
            WHEN eq_ltd   <= 60  THEN 'Dormant'
            ELSE                      'Churned'
        END AS eq_state,

        CASE
            WHEN has_mtf  = 'N'  THEN 'Never'
            WHEN mtf_ltd  IS NULL THEN 'Never'
            WHEN mtf_ltd  <= 3   THEN 'Hyper_Active'
            WHEN mtf_ltd  <= 7   THEN 'Active'
            WHEN mtf_ltd  <= 15  THEN 'Cooling'
            WHEN mtf_ltd  <= 30  THEN 'At_Risk'
            WHEN mtf_ltd  <= 60  THEN 'Dormant'
            ELSE                      'Churned'
        END AS mtf_state

    FROM pas_calc
),

-- ── STEP 6: UTS Score (0-100) ────────────────────────────────────────────────
-- UTS = Recency(30) + Frequency(25) + Monetisation(25) + Depth(10) + Engagement(10)
uts AS (
    SELECT
        *,

        -- Recency pts (0-30): based on overall LTD
        CASE
            WHEN ltd <= 3   THEN 30
            WHEN ltd <= 7   THEN 27
            WHEN ltd <= 15  THEN 22
            WHEN ltd <= 30  THEN 16
            WHEN ltd <= 60  THEN 10
            WHEN ltd <= 180 THEN 5
            WHEN ltd <= 360 THEN 2
            ELSE 0
        END AS recency_pts,

        -- Frequency pts (0-25): total_orders percentile vs full dataset
        CASE
            WHEN total_orders >= PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY total_orders) OVER () THEN 25
            WHEN total_orders >= PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY total_orders) OVER () THEN 21
            WHEN total_orders >= PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY total_orders) OVER () THEN 16
            WHEN total_orders >= PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY total_orders) OVER () THEN 10
            WHEN total_orders >= PERCENTILE_CONT(0.10) WITHIN GROUP (ORDER BY total_orders) OVER () THEN 6
            ELSE 2
        END AS freq_pts,

        -- Monetisation pts (0-25): weighted revenue score percentile
        CASE
            WHEN tot_wrev >= PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY tot_wrev) OVER () THEN 25
            WHEN tot_wrev >= PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY tot_wrev) OVER () THEN 21
            WHEN tot_wrev >= PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY tot_wrev) OVER () THEN 16
            WHEN tot_wrev >= PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY tot_wrev) OVER () THEN 10
            WHEN tot_wrev >= PERCENTILE_CONT(0.10) WITHIN GROUP (ORDER BY tot_wrev) OVER () THEN 6
            ELSE 2
        END AS mono_pts,

        -- Product depth pts (0-10)
        CASE
            WHEN has_fno = 'Y' AND has_eq = 'Y' AND has_mtf = 'Y' THEN 10
            WHEN (CASE WHEN has_fno='Y' THEN 1 ELSE 0 END
                + CASE WHEN has_eq='Y'  THEN 1 ELSE 0 END
                + CASE WHEN has_mtf='Y' THEN 1 ELSE 0 END) = 2     THEN 7
            ELSE 3
        END AS depth_pts,

        -- Engagement pts (0-10): LVD (days since last app visit)
        CASE
            WHEN lvd <= 1   THEN 10
            WHEN lvd <= 7   THEN 9
            WHEN lvd <= 15  THEN 7
            WHEN lvd <= 30  THEN 5
            WHEN lvd <= 60  THEN 3
            WHEN lvd <= 180 THEN 1
            ELSE 0
        END AS engagement_pts

    FROM layers
),

-- ── STEP 7: Final UTS score + segment + all output columns ──────────────────
scored AS (
    SELECT
        *,
        ROUND(recency_pts + freq_pts + mono_pts + depth_pts + engagement_pts, 1) AS uts_score,

        CASE
            WHEN ROUND(recency_pts + freq_pts + mono_pts + depth_pts + engagement_pts, 1) >= 80
                 THEN 'Power Trader'
            WHEN ROUND(recency_pts + freq_pts + mono_pts + depth_pts + engagement_pts, 1) >= 60
                 THEN 'Growth Trader'
            WHEN ROUND(recency_pts + freq_pts + mono_pts + depth_pts + engagement_pts, 1) >= 40
                 THEN 'Emerging Trader'
            WHEN ROUND(recency_pts + freq_pts + mono_pts + depth_pts + engagement_pts, 1) >= 20
                 THEN 'Casual Trader'
            ELSE 'Dormant'
        END AS uts_segment,

        -- Monetisation score (0-100): normalised WRS
        ROUND(tot_wrev * 100.0 / NULLIF(MAX(tot_wrev) OVER (), 0), 1) AS monetisation_score,

        -- Revival probability (0-100): app presence + depth + tenure + value
        LEAST(
            CASE WHEN lvd <= 7  THEN 35 WHEN lvd <= 30 THEN 25 WHEN lvd <= 90 THEN 10 ELSE 0 END
          + (CASE WHEN has_fno='Y' THEN 1 ELSE 0 END
           + CASE WHEN has_eq='Y'  THEN 1 ELSE 0 END
           + CASE WHEN has_mtf='Y' THEN 1 ELSE 0 END) * 8
          + CASE WHEN tenure_months >= 24 THEN 20 WHEN tenure_months >= 12 THEN 12
                 WHEN tenure_months >= 3  THEN 6  ELSE 0 END
          + CASE WHEN value_tier = 'Whale'      THEN 18
                 WHEN value_tier = 'HNI Active' THEN 14
                 WHEN value_tier = 'High Value' THEN 10
                 WHEN value_tier = 'Mid Value'  THEN 5  ELSE 0 END
        , 100) AS revival_probability

    FROM uts
),

-- ── STEP 8: Named cohort + CRM priority + channel + campaign ─────────────────
final AS (
    SELECT
        *,

        -- CRM Priority (P0 = highest)
        CASE
            WHEN primary_affinity = 'FNO'
                 AND fno_state IN ('Hyper_Active','Active')
                 AND value_tier IN ('Whale','HNI Active','High Value')   THEN 'P0'
            WHEN primary_affinity = 'FNO'
                 AND fno_state IN ('Dormant','Churned','At_Risk')         THEN 'P1'
            WHEN primary_affinity = 'MTF'
                 AND value_tier IN ('Whale','HNI Active','High Value','Mid Value') THEN 'P2'
            WHEN primary_affinity = 'FNO'
                 AND fno_state IN ('Hyper_Active','Active','Cooling')     THEN 'P2'
            WHEN primary_affinity = 'EQ'
                 AND value_tier IN ('High Value','Mid Value')             THEN 'P3'
            WHEN primary_affinity = 'MTF'                                 THEN 'P3'
            WHEN primary_affinity = 'EQ'
                 AND value_tier = 'Low Value'                             THEN 'P4'
            ELSE 'P5'
        END AS crm_priority,

        -- Next best product (cross-sell direction)
        CASE
            WHEN product_penetration = 'ALL_3'                           THEN 'FNO Frequency'
            WHEN primary_affinity = 'FNO' AND has_mtf = 'N'             THEN 'MTF'
            WHEN primary_affinity = 'MTF' AND has_fno = 'N'             THEN 'FNO'
            WHEN primary_affinity = 'EQ'  AND has_mtf = 'N'
                 AND has_fno = 'N'                                        THEN 'MTF'
            WHEN primary_affinity IN ('EQ','MTF') AND has_mtf = 'Y'
                 AND has_fno = 'N'                                        THEN 'FNO'
            ELSE 'FNO Frequency'
        END AS next_best_product,

        -- Named cohort (19 cohorts — exact match to Excel framework)
        CASE
            WHEN value_tier IN ('Whale','HNI Active')
                 AND primary_affinity = 'FNO'
                 AND fno_state IN ('Hyper_Active','Active')               THEN 'FNO_Whale_Active'
            WHEN value_tier IN ('Whale','HNI Active')
                 AND primary_affinity = 'FNO'                             THEN 'FNO_Whale_Revival'
            WHEN value_tier IN ('Whale','HNI Active')                     THEN 'HNI_Non_FNO'
            WHEN primary_affinity = 'FNO'
                 AND fno_state IN ('Hyper_Active','Active')
                 AND value_tier = 'High Value'                            THEN 'FNO_HighVal_Active'
            WHEN primary_affinity = 'FNO'
                 AND fno_state IN ('Dormant','Churned','At_Risk')
                 AND eq_state IN ('Hyper_Active','Active','Cooling')      THEN 'FNO_Dormant_EQ_Active'
            WHEN primary_affinity = 'FNO'
                 AND fno_state IN ('Dormant','Churned','At_Risk')
                 AND mtf_state IN ('Hyper_Active','Active','Cooling')     THEN 'FNO_Dormant_MTF_Active'
            WHEN primary_affinity = 'FNO'
                 AND fno_state IN ('Dormant','Churned')                   THEN 'FNO_Churned_WinBack'
            WHEN primary_affinity = 'FNO'
                 AND fno_state = 'At_Risk'                                THEN 'FNO_AtRisk_Save'
            WHEN primary_affinity = 'FNO'
                 AND fno_state = 'Cooling'                                THEN 'FNO_Cooling_Retain'
            WHEN primary_affinity = 'FNO'                                 THEN 'FNO_Active'
            WHEN primary_affinity = 'MTF'
                 AND mtf_state IN ('Hyper_Active','Active')
                 AND value_tier IN ('High Value','Mid Value')             THEN 'MTF_Active_Upsell'
            WHEN primary_affinity = 'MTF'
                 AND product_penetration = 'EQ_MTF'
                 AND value_tier IN ('High Value','Mid Value')             THEN 'MTF_EQ_FNO_Ready'
            WHEN primary_affinity = 'MTF'
                 AND mtf_state IN ('Dormant','Churned')                   THEN 'MTF_Revival'
            WHEN primary_affinity = 'MTF'                                 THEN 'MTF_Active'
            WHEN primary_affinity = 'EQ'
                 AND product_penetration = 'EQ_ONLY'
                 AND value_tier IN ('High Value','Mid Value')             THEN 'EQ_MTF_Upgrade_Ready'
            WHEN primary_affinity = 'EQ'
                 AND product_penetration = 'EQ_MTF'                      THEN 'EQ_MTF_FNO_Upgrade_Ready'
            WHEN primary_affinity = 'EQ'
                 AND eq_state IN ('Dormant','Churned')                    THEN 'EQ_WinBack'
            WHEN primary_affinity = 'EQ'
                 AND eq_state IN ('At_Risk','Cooling')                    THEN 'EQ_AtRisk_Retain'
            ELSE 'EQ_Active_Retain'
        END AS named_cohort,

        -- Recommended channel
        CASE
            WHEN (CASE
                    WHEN primary_affinity = 'FNO'
                         AND fno_state IN ('Hyper_Active','Active')
                         AND value_tier IN ('Whale','HNI Active','High Value') THEN 'P0'
                    WHEN primary_affinity = 'FNO'
                         AND fno_state IN ('Dormant','Churned','At_Risk')       THEN 'P1'
                    WHEN primary_affinity = 'MTF'
                         AND value_tier IN ('Whale','HNI Active','High Value','Mid Value') THEN 'P2'
                    WHEN primary_affinity = 'FNO'
                         AND fno_state IN ('Hyper_Active','Active','Cooling')   THEN 'P2'
                    WHEN primary_affinity = 'EQ'
                         AND value_tier IN ('High Value','Mid Value')           THEN 'P3'
                    WHEN primary_affinity = 'MTF'                               THEN 'P3'
                    WHEN primary_affinity = 'EQ' AND value_tier = 'Low Value'   THEN 'P4'
                    ELSE 'P5'
                  END) = 'P0'
                 THEN 'InApp Story + Push + WhatsApp'
            WHEN (CASE
                    WHEN primary_affinity = 'FNO'
                         AND fno_state IN ('Hyper_Active','Active')
                         AND value_tier IN ('Whale','HNI Active','High Value') THEN 'P0'
                    WHEN primary_affinity = 'FNO'
                         AND fno_state IN ('Dormant','Churned','At_Risk')       THEN 'P1'
                    ELSE 'other' END) = 'P1' AND lvd <= 7
                 THEN 'Push + WhatsApp + InApp Banner'
            WHEN (CASE
                    WHEN primary_affinity = 'FNO'
                         AND fno_state IN ('Dormant','Churned','At_Risk') THEN 'P1'
                    ELSE 'other' END) = 'P1'
                 THEN 'WhatsApp + RCS'
            WHEN (CASE
                    WHEN primary_affinity = 'MTF'
                         AND value_tier IN ('Whale','HNI Active','High Value','Mid Value') THEN 'P2'
                    WHEN primary_affinity = 'FNO'
                         AND fno_state IN ('Hyper_Active','Active','Cooling') THEN 'P2'
                    ELSE 'other' END) = 'P2' AND lvd <= 15
                 THEN 'Push + InApp Banner'
            WHEN (CASE
                    WHEN primary_affinity = 'MTF'
                         AND value_tier IN ('Whale','HNI Active','High Value','Mid Value') THEN 'P2'
                    WHEN primary_affinity = 'FNO'
                         AND fno_state IN ('Hyper_Active','Active','Cooling') THEN 'P2'
                    ELSE 'other' END) = 'P2'
                 THEN 'WhatsApp + Push'
            WHEN (CASE
                    WHEN primary_affinity = 'EQ'
                         AND value_tier IN ('High Value','Mid Value') THEN 'P3'
                    WHEN primary_affinity = 'MTF' THEN 'P3'
                    ELSE 'other' END) = 'P3' AND lvd <= 30
                 THEN 'Push + WhatsApp'
            WHEN (CASE
                    WHEN primary_affinity = 'EQ'
                         AND value_tier IN ('High Value','Mid Value') THEN 'P3'
                    WHEN primary_affinity = 'MTF' THEN 'P3'
                    ELSE 'other' END) = 'P3'
                 THEN 'WhatsApp + RCS'
            ELSE 'RCS / SMS / Paytm Promo'
        END AS recommended_channel

    FROM scored
)

-- ── FINAL SELECT ──────────────────────────────────────────────────────────────
SELECT
    -- Original fields
    user_id,
    first_trade_date,
    last_trade_date,
    last_visited_date,
    cltv,
    fno_last_trade_dt,
    fno_orders,
    equity_last_trade_dt,
    equity_orders,
    mtf_last_trade_dt,
    mtf_orders,
    latest_product_flag,
    original_cohort,
    ftm,
    tenure,
    bucketization,
    ltd,
    ltd_bucket,
    lvd,
    lvd_bucket,
    mtu_nonmtu,
    dormant,
    city,
    state,

    -- UTS Framework outputs
    pas_fno,
    pas_eq,
    pas_mtf,
    primary_affinity,
    secondary_affinity,
    value_tier,
    product_penetration,
    lifecycle_stage,
    fno_state,
    eq_state,
    mtf_state,
    recency_pts,
    freq_pts,
    mono_pts,
    depth_pts,
    engagement_pts,
    uts_score,
    uts_segment,
    monetisation_score,
    revival_probability,
    crm_priority,
    next_best_product,
    named_cohort,
    recommended_channel,

    tnc_accepted,                                                         -- *** ADDED (last column; values: YES / NO)
    first_trade_bucket,      -- NEW
    app_platform,            -- NEW
    app_version ,
    eq_aum                   -- NEW

FROM final

-- ── TEST LIMIT — remove for full run ─────────────────────────────────────────
ORDER BY uts_score DESC
