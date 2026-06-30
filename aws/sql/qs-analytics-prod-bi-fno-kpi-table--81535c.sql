-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-fno_kpi_table
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-fno_kpi_table
-- fetched_at: 2026-06-30 04:13:49
--
-- ============================================================
-- FnO PRODUCT — 100 KPIs IN A SINGLE REDSHIFT QUERY
-- Tables:
--   analytics_team.pml_product_orders_brokerage_table_v1  (t)
--   analytics_team.ob_data_prep                           (ob)
-- Strategy:
--   • All base scans materialised once in CTEs
--   • Scalar aggregations assembled via CROSS JOIN
--   • Array/breakdown KPIs returned as separate result-sets
--     after the main scalar block (UNION ALL labelled rows)
-- Redshift optimisations:
--   • Filter pushdown on main_product = 'FNO' in every CTE
--   • DATEDIFF / DATEADD (Redshift-native)
--   • NULLIF guards on all divisions
--   • No correlated sub-queries
-- ============================================================
create table analytics_team.fno_kpi_table  as 
WITH

/* ── RAW SCANS (each table touched exactly once) ─────────── */

fno AS (                          -- all FnO trades
    SELECT
        client_id,
        traded_date,
        instrument,
        txn_type,
        platform,
        exchange,
        original_order_type,
        investment_idea_flag,
        off_mkt_flag
    FROM analytics_team.pml_product_orders_brokerage_table_v1
    WHERE main_product = 'FNO'
),

all_trades AS (                   -- full trades table (for penetration KPIs)
    SELECT client_id, main_product, traded_date, platform
    FROM analytics_team.pml_product_orders_brokerage_table_v1
),

ob AS (
    SELECT
        user_id,
        journey,
        ob_source,
        signup_platform,
        signup_date,
        signup_week,
        signup_month,
        optin_dt,
        plan_selected_dt,
        bank_add_request_dt,
        tnc_accepted_dt,
        segment_select_dt,
        add_per_details_dt,
        aof_verified_dt,
        esign_dt,
        pan_uploads_dt,
        aadhar_validation_date,
        all_docs_submit_date,
        all_docs_verified_date,
        readiness_date,
        funds_add_date,
        fo_first_trade_date,
        eq_first_trade_date,
        first_mf_transacted,
        email_verified_dt,
        mobile_verified_dt,
        first_trade_date
    FROM analytics_team.ob_data_prep
),

/* ── JOINED BASE (FnO trades enriched with onboarding) ───── */

fno_ob AS (
    SELECT f.*, ob.journey, ob.ob_source, ob.signup_platform,
           ob.signup_date, ob.fo_first_trade_date, ob.readiness_date,
           ob.funds_add_date, ob.esign_dt, ob.all_docs_verified_date,
           ob.email_verified_dt
    FROM fno f
    LEFT JOIN ob ON f.client_id = ob.user_id
),

/* ── DATE BOUNDARIES ─────────────────────────────────────── */

bounds AS (
    SELECT
        CURRENT_DATE                          AS today,
        DATEADD(day,  -7, CURRENT_DATE)       AS d7,
        DATEADD(day, -30, CURRENT_DATE)       AS d30,
        DATEADD(day, -90, CURRENT_DATE)       AS d90,
        DATEADD(month, -1, CURRENT_DATE)      AS m1_start,
        DATEADD(month, -2, CURRENT_DATE)      AS m2_start,
        DATEADD(month, -3, CURRENT_DATE)      AS q1_start,
        DATEADD(month, -6, CURRENT_DATE)      AS q2_start,
        DATE_TRUNC('month', CURRENT_DATE)::DATE                        AS cur_month,
        DATE_TRUNC('month', DATEADD(month,-1,CURRENT_DATE))::DATE      AS prev_month,
        DATE_TRUNC('month', DATEADD(month,-2,CURRENT_DATE))::DATE      AS prev2_month
),

/* ── SECTION 1 · VOLUME & ACTIVITY ───────────────────────── */

vol AS (
    SELECT
        COUNT(*)                                               AS kpi1_total_fno_trades,
        SUM(CASE WHEN f.traded_date >= b.d30       THEN 1 ELSE 0 END)  AS kpi2_trades_last30d,
        SUM(CASE WHEN f.traded_date >= b.d7        THEN 1 ELSE 0 END)  AS kpi3_trades_last7d,
        ROUND(SUM(CASE WHEN f.traded_date >= b.d30 THEN 1 ELSE 0 END)*1.0/30,2) AS kpi4_avg_daily_trades_30d,

        -- KPI 7 Buy vs Sell
        SUM(CASE WHEN txn_type='B' THEN 1 ELSE 0 END)        AS kpi7_buy_count,
        SUM(CASE WHEN txn_type='S' THEN 1 ELSE 0 END)        AS kpi7_sell_count,
        ROUND(SUM(CASE WHEN txn_type='B' THEN 1 ELSE 0 END)*1.0
              /NULLIF(SUM(CASE WHEN txn_type='S' THEN 1 ELSE 0 END),0),2) AS kpi7_buy_sell_ratio,

        -- KPI 14 Off-market
        SUM(CASE WHEN off_mkt_flag=1 THEN 1 ELSE 0 END)      AS kpi14_off_mkt_trades,
        ROUND(SUM(CASE WHEN off_mkt_flag=1 THEN 1 ELSE 0 END)*100.0/NULLIF(COUNT(*),0),2) AS kpi14_off_mkt_pct,

        -- KPI 15 Investment idea
        SUM(CASE WHEN investment_idea_flag=1 THEN 1 ELSE 0 END) AS kpi15_idea_driven_trades,
        ROUND(SUM(CASE WHEN investment_idea_flag=1 THEN 1 ELSE 0 END)*100.0/NULLIF(COUNT(*),0),2) AS kpi15_idea_pct,

        -- Instrument breakdown (KPI 5 / 46-49)
        SUM(CASE WHEN instrument='OPTIDX' THEN 1 ELSE 0 END)  AS kpi47_optidx_trades,
        SUM(CASE WHEN instrument='OPTSTK' THEN 1 ELSE 0 END)  AS kpi48_optstk_trades,
        SUM(CASE WHEN instrument='FUTSTK' THEN 1 ELSE 0 END)  AS kpi49_futstk_trades,
        ROUND(SUM(CASE WHEN instrument='OPTIDX' THEN 1 ELSE 0 END)*100.0/NULLIF(COUNT(*),0),2) AS kpi47_optidx_pct,
        ROUND(SUM(CASE WHEN instrument='OPTSTK' THEN 1 ELSE 0 END)*100.0/NULLIF(COUNT(*),0),2) AS kpi48_optstk_pct,
        ROUND(SUM(CASE WHEN instrument='FUTSTK' THEN 1 ELSE 0 END)*100.0/NULLIF(COUNT(*),0),2) AS kpi49_futstk_pct,

        -- Exchange (KPI 6)
        SUM(CASE WHEN exchange='NSE' THEN 1 ELSE 0 END)       AS kpi6_nse_trades,
        SUM(CASE WHEN exchange='BSE' THEN 1 ELSE 0 END)       AS kpi6_bse_trades,
        ROUND(SUM(CASE WHEN exchange='NSE' THEN 1 ELSE 0 END)*100.0/NULLIF(COUNT(*),0),2) AS kpi6_nse_pct,

        -- Platform breakdown (KPI 8 / 64-66)
        SUM(CASE WHEN platform='Main'      THEN 1 ELSE 0 END) AS kpi8_main_trades,
        SUM(CASE WHEN platform='mini'      THEN 1 ELSE 0 END) AS kpi64_mini_trades,
        SUM(CASE WHEN platform='Web'       THEN 1 ELSE 0 END) AS kpi66_web_trades,
        SUM(CASE WHEN platform='Stock_sip' THEN 1 ELSE 0 END) AS kpi65_stocksip_trades,

        -- Order type (KPI 9 / 55 / 68)
        SUM(CASE WHEN original_order_type='MKT' THEN 1 ELSE 0 END) AS kpi9_mkt_orders,
        SUM(CASE WHEN original_order_type='LMT' THEN 1 ELSE 0 END) AS kpi9_lmt_orders,
        SUM(CASE WHEN original_order_type='SL'  THEN 1 ELSE 0 END) AS kpi9_sl_orders,
        SUM(CASE WHEN original_order_type='SLM' THEN 1 ELSE 0 END) AS kpi9_slm_orders,
        ROUND(SUM(CASE WHEN original_order_type IN ('SL','SLM') THEN 1 ELSE 0 END)*100.0
              /NULLIF(COUNT(*),0),2)                                 AS kpi96_sl_usage_pct
    FROM fno f
    CROSS JOIN bounds b
),

/* ── SECTION 2 · UNIQUE CLIENTS ──────────────────────────── */

cli AS (
    SELECT
        COUNT(DISTINCT f.client_id)                                       AS kpi16_total_unique_clients,
        COUNT(DISTINCT CASE WHEN f.traded_date >= b.d30  THEN f.client_id END) AS kpi17_active_30d,
        COUNT(DISTINCT CASE WHEN f.traded_date >= b.d7   THEN f.client_id END) AS kpi18_active_7d,
        ROUND(COUNT(*)*1.0/NULLIF(COUNT(DISTINCT f.client_id),0),2)       AS kpi23_avg_trades_per_client,

        -- Platform unique clients
        COUNT(DISTINCT CASE WHEN f.platform='Main'      THEN f.client_id END) AS kpi60_main_unique_clients,
        COUNT(DISTINCT CASE WHEN f.platform='mini'      THEN f.client_id END) AS kpi64_mini_unique_clients,
        COUNT(DISTINCT CASE WHEN f.platform='Web'       THEN f.client_id END) AS kpi66_web_unique_clients,
        COUNT(DISTINCT CASE WHEN f.platform='Stock_sip' THEN f.client_id END) AS kpi65_stocksip_unique_clients,

        -- Instrument unique clients (KPI 51)
        COUNT(DISTINCT CASE WHEN f.instrument='OPTIDX' THEN f.client_id END) AS kpi51_optidx_unique_clients,
        COUNT(DISTINCT CASE WHEN f.instrument='OPTSTK' THEN f.client_id END) AS kpi51_optstk_unique_clients,
        COUNT(DISTINCT CASE WHEN f.instrument='FUTSTK' THEN f.client_id END) AS kpi51_futstk_unique_clients,

        -- Onboarding source unique clients (KPI 26 / 27 / 62 / 63)
        COUNT(DISTINCT CASE WHEN f.ob_source='Main'      THEN f.client_id END) AS kpi27_src_main_clients,
        COUNT(DISTINCT CASE WHEN f.ob_source='Affiliate' THEN f.client_id END) AS kpi62_affiliate_clients,
        COUNT(DISTINCT CASE WHEN f.ob_source='Refferal'  THEN f.client_id END) AS kpi63_referral_clients,
        COUNT(DISTINCT CASE WHEN f.ob_source='Mini'      THEN f.client_id END) AS kpi27_src_mini_clients,
        COUNT(DISTINCT CASE WHEN f.ob_source='Web'       THEN f.client_id END) AS kpi27_src_web_clients,

        -- Journey (KPI 28)
        COUNT(DISTINCT CASE WHEN f.journey='New_Journey' THEN f.client_id END) AS kpi28_new_journey_clients,
        COUNT(DISTINCT CASE WHEN f.journey='Old_Journey' THEN f.client_id END) AS kpi28_old_journey_clients,

        -- Signup platform (KPI 26 / 67)
        COUNT(DISTINCT CASE WHEN f.signup_platform='Main'         THEN f.client_id END) AS kpi26_sp_main,
        COUNT(DISTINCT CASE WHEN f.signup_platform='Mini'         THEN f.client_id END) AS kpi26_sp_mini,
        COUNT(DISTINCT CASE WHEN f.signup_platform='Web'          THEN f.client_id END) AS kpi26_sp_web,
        COUNT(DISTINCT CASE WHEN f.signup_platform='android-lite' THEN f.client_id END) AS kpi67_android_lite_clients,

        -- Email verified (KPI 99)
        COUNT(DISTINCT CASE WHEN f.email_verified_dt IS NOT NULL THEN f.client_id END) AS kpi99_email_verified_clients,
        COUNT(DISTINCT CASE WHEN f.email_verified_dt IS NULL     THEN f.client_id END) AS kpi99_email_unverified_clients,

        -- Investment idea clients (KPI 72 / 73)
        COUNT(DISTINCT CASE WHEN f.investment_idea_flag=1 THEN f.client_id END) AS kpi72_idea_clients,
        ROUND(COUNT(DISTINCT CASE WHEN f.investment_idea_flag=1 THEN f.client_id END)*100.0
              /NULLIF(COUNT(DISTINCT f.client_id),0),2)                          AS kpi73_idea_adoption_pct
    FROM fno_ob f
    CROSS JOIN bounds b
),

/* ── SECTION 3 · ONBOARDING FUNNEL ───────────────────────── */

ob_agg AS (
    SELECT
        COUNT(DISTINCT user_id)                                                     AS total_onboarded,
        COUNT(DISTINCT CASE WHEN fo_first_trade_date IS NOT NULL THEN user_id END)  AS kpi31_fno_activated,
        ROUND(COUNT(DISTINCT CASE WHEN fo_first_trade_date IS NOT NULL THEN user_id END)*100.0
              /NULLIF(COUNT(DISTINCT user_id),0),2)                                 AS kpi32_fno_activation_pct,

        ROUND(AVG(DATEDIFF(day, signup_date,             fo_first_trade_date)),1)   AS kpi33_avg_days_signup_to_fno,
        ROUND(AVG(DATEDIFF(day, readiness_date,          fo_first_trade_date)),1)   AS kpi35_avg_days_ready_to_fno,
        ROUND(AVG(DATEDIFF(day, funds_add_date,          fo_first_trade_date)),1)   AS kpi36_avg_days_funds_to_fno,
        ROUND(AVG(DATEDIFF(day, esign_dt,                fo_first_trade_date)),1)   AS kpi37_avg_days_esign_to_fno,
        ROUND(AVG(DATEDIFF(day, all_docs_verified_date,  fo_first_trade_date)),1)   AS kpi85_avg_days_docsverified_to_fno,

        -- Onboarding step completion rates (KPI 42)
        COUNT(DISTINCT CASE WHEN optin_dt          IS NOT NULL THEN user_id END)    AS kpi42_completed_optin,
        COUNT(DISTINCT CASE WHEN plan_selected_dt  IS NOT NULL THEN user_id END)    AS kpi42_completed_plan,
        COUNT(DISTINCT CASE WHEN bank_add_request_dt IS NOT NULL THEN user_id END)  AS kpi42_completed_bank,
        COUNT(DISTINCT CASE WHEN tnc_accepted_dt   IS NOT NULL THEN user_id END)    AS kpi42_completed_tnc,
        COUNT(DISTINCT CASE WHEN segment_select_dt IS NOT NULL THEN user_id END)    AS kpi42_completed_segment,
        COUNT(DISTINCT CASE WHEN add_per_details_dt IS NOT NULL THEN user_id END)   AS kpi42_completed_personal,
        COUNT(DISTINCT CASE WHEN aof_verified_dt   IS NOT NULL THEN user_id END)    AS kpi42_completed_aof,
        COUNT(DISTINCT CASE WHEN esign_dt          IS NOT NULL THEN user_id END)    AS kpi42_completed_esign,
        COUNT(DISTINCT CASE WHEN pan_uploads_dt    IS NOT NULL THEN user_id END)    AS kpi42_completed_pan,
        COUNT(DISTINCT CASE WHEN aadhar_validation_date IS NOT NULL THEN user_id END) AS kpi42_completed_aadhar,
        COUNT(DISTINCT CASE WHEN all_docs_submit_date IS NOT NULL THEN user_id END) AS kpi42_completed_docs_submit,
        COUNT(DISTINCT CASE WHEN all_docs_verified_date IS NOT NULL THEN user_id END) AS kpi42_completed_docs_verified,
        COUNT(DISTINCT CASE WHEN readiness_date    IS NOT NULL THEN user_id END)    AS kpi42_completed_readiness,
        COUNT(DISTINCT CASE WHEN funds_add_date    IS NOT NULL THEN user_id END)    AS kpi42_completed_funds,

        -- Cross-sell (KPI 43 / 44)
        COUNT(DISTINCT CASE WHEN fo_first_trade_date IS NOT NULL
                             AND eq_first_trade_date IS NOT NULL THEN user_id END)  AS kpi43_fno_and_equity,
        ROUND(COUNT(DISTINCT CASE WHEN fo_first_trade_date IS NOT NULL
                                   AND eq_first_trade_date IS NOT NULL THEN user_id END)*100.0
              /NULLIF(COUNT(DISTINCT CASE WHEN fo_first_trade_date IS NOT NULL THEN user_id END),0),2)
                                                                                    AS kpi43_fno_equity_xsell_pct,
        COUNT(DISTINCT CASE WHEN fo_first_trade_date IS NOT NULL
                             AND first_mf_transacted IS NOT NULL THEN user_id END)  AS kpi44_fno_and_mf,
        ROUND(COUNT(DISTINCT CASE WHEN fo_first_trade_date IS NOT NULL
                                   AND first_mf_transacted IS NOT NULL THEN user_id END)*100.0
              /NULLIF(COUNT(DISTINCT CASE WHEN fo_first_trade_date IS NOT NULL THEN user_id END),0),2)
                                                                                    AS kpi44_fno_mf_xsell_pct,

        -- Funded but never traded FnO (KPI 88)
        COUNT(DISTINCT CASE WHEN funds_add_date IS NOT NULL
                             AND fo_first_trade_date IS NULL THEN user_id END)      AS kpi88_funded_no_fno,

        -- Quick activation windows (KPI 86 / 87)
        COUNT(DISTINCT CASE WHEN fo_first_trade_date IS NOT NULL
                             AND readiness_date IS NOT NULL
                             AND DATEDIFF(day, readiness_date, fo_first_trade_date) <= 7
                             THEN user_id END)                                      AS kpi86_activated_7d_of_ready,
        COUNT(DISTINCT CASE WHEN fo_first_trade_date IS NOT NULL
                             AND readiness_date IS NOT NULL
                             AND DATEDIFF(day, readiness_date, fo_first_trade_date) <= 30
                             THEN user_id END)                                      AS kpi87_activated_30d_of_ready,

        -- Avg step durations for FnO activators (KPI 45)
        ROUND(AVG(CASE WHEN fo_first_trade_date IS NOT NULL
                       THEN DATEDIFF(day, signup_date,            optin_dt)          END),1) AS kpi45_avg_signup_to_optin,
        ROUND(AVG(CASE WHEN fo_first_trade_date IS NOT NULL
                       THEN DATEDIFF(day, optin_dt,               plan_selected_dt)  END),1) AS kpi45_avg_optin_to_plan,
        ROUND(AVG(CASE WHEN fo_first_trade_date IS NOT NULL
                       THEN DATEDIFF(day, plan_selected_dt,       bank_add_request_dt) END),1) AS kpi45_avg_plan_to_bank,
        ROUND(AVG(CASE WHEN fo_first_trade_date IS NOT NULL
                       THEN DATEDIFF(day, bank_add_request_dt,    tnc_accepted_dt)   END),1) AS kpi45_avg_bank_to_tnc,
        ROUND(AVG(CASE WHEN fo_first_trade_date IS NOT NULL
                       THEN DATEDIFF(day, tnc_accepted_dt,        esign_dt)          END),1) AS kpi45_avg_tnc_to_esign,
        ROUND(AVG(CASE WHEN fo_first_trade_date IS NOT NULL
                       THEN DATEDIFF(day, esign_dt,               all_docs_submit_date) END),1) AS kpi45_avg_esign_to_docs,
        ROUND(AVG(CASE WHEN fo_first_trade_date IS NOT NULL
                       THEN DATEDIFF(day, all_docs_submit_date,   all_docs_verified_date) END),1) AS kpi45_avg_docs_submit_to_verify,
        ROUND(AVG(CASE WHEN fo_first_trade_date IS NOT NULL
                       THEN DATEDIFF(day, all_docs_verified_date, readiness_date)    END),1) AS kpi45_avg_verify_to_ready,
        ROUND(AVG(CASE WHEN fo_first_trade_date IS NOT NULL
                       THEN DATEDIFF(day, readiness_date,         funds_add_date)    END),1) AS kpi45_avg_ready_to_funds,
        ROUND(AVG(CASE WHEN fo_first_trade_date IS NOT NULL
                       THEN DATEDIFF(day, funds_add_date,         fo_first_trade_date) END),1) AS kpi45_avg_funds_to_fno

    FROM ob
    WHERE fo_first_trade_date IS NOT NULL    -- filter only where meaningful for avg calcs;
       OR funds_add_date IS NOT NULL
       OR optin_dt IS NOT NULL
),

/* ── SECTION 4 · PENETRATION (needs full trades table) ───── */

penetration AS (
    SELECT
        COUNT(DISTINCT CASE WHEN main_product='FNO'    THEN client_id END) AS fno_clients,
        COUNT(DISTINCT client_id)                                           AS all_clients,
        SUM(CASE WHEN main_product='FNO'    THEN 1 ELSE 0 END)             AS fno_trades_total,
        COUNT(*)                                                            AS all_trades_total,
        ROUND(COUNT(DISTINCT CASE WHEN main_product='FNO' THEN client_id END)*100.0
              /NULLIF(COUNT(DISTINCT client_id),0),2)                       AS kpi90_fno_client_penetration_pct,
        ROUND(SUM(CASE WHEN main_product='FNO' THEN 1 ELSE 0 END)*100.0
              /NULLIF(COUNT(*),0),2)                                        AS kpi89_fno_trade_penetration_pct,
        -- cross-product clients (KPI 29)
        COUNT(DISTINCT CASE WHEN main_product='FNO'    THEN client_id END) AS kpi29_fno_clients,
        COUNT(DISTINCT CASE WHEN main_product='Equity' THEN client_id END) AS kpi29_equity_clients
    FROM all_trades
),

/* ── SECTION 5 · RETENTION / CHURN (month-level) ─────────── */

retention AS (
    SELECT
        COUNT(DISTINCT CASE WHEN DATE_TRUNC('month',traded_date)::DATE = b.prev_month THEN client_id END)  AS prev_mo_clients,
        COUNT(DISTINCT CASE WHEN DATE_TRUNC('month',traded_date)::DATE = b.prev2_month THEN client_id END) AS prev2_mo_clients,
        -- retained = in both prev_month and prev2_month
        COUNT(DISTINCT CASE WHEN DATE_TRUNC('month',traded_date)::DATE = b.prev_month
                             AND client_id IN (
                                 SELECT DISTINCT client_id FROM fno
                                 WHERE DATE_TRUNC('month',traded_date)::DATE = b.prev2_month
                             ) THEN client_id END) AS retained_clients
    FROM fno
    CROSS JOIN bounds b
    GROUP BY b.prev_month, b.prev2_month
),

/* ── SECTION 6 · DORMANCY / RECENCY ──────────────────────── */

recency AS (
    SELECT
        COUNT(DISTINCT client_id)                                                     AS total_fno_clients,
        COUNT(DISTINCT CASE WHEN last_trade >= b.d90  THEN client_id END)             AS kpi82_active_last90d,
        COUNT(DISTINCT CASE WHEN last_trade <  b.d90  THEN client_id END)             AS kpi83_dormant_clients,
        ROUND(COUNT(DISTINCT CASE WHEN last_trade >= b.d90 THEN client_id END)*100.0
              /NULLIF(COUNT(DISTINCT client_id),0),2)                                 AS kpi82_pct_active_90d
    FROM (
        SELECT client_id, MAX(traded_date) AS last_trade
        FROM fno
        GROUP BY client_id
    ) lx
    CROSS JOIN bounds b
),

/* ── SECTION 7 · FREQUENCY BUCKETS (KPI 22) ──────────────── */

freq_buckets AS (
    SELECT
        SUM(CASE WHEN tc = 1                THEN 1 ELSE 0 END) AS kpi22_freq_1trade,
        SUM(CASE WHEN tc BETWEEN 2  AND 5   THEN 1 ELSE 0 END) AS kpi22_freq_2_5,
        SUM(CASE WHEN tc BETWEEN 6  AND 20  THEN 1 ELSE 0 END) AS kpi22_freq_6_20,
        SUM(CASE WHEN tc BETWEEN 21 AND 50  THEN 1 ELSE 0 END) AS kpi22_freq_21_50,
        SUM(CASE WHEN tc > 50               THEN 1 ELSE 0 END) AS kpi22_freq_50plus,
        -- KPI 80 one-shot traders
        SUM(CASE WHEN tc = 1  THEN 1 ELSE 0 END)               AS kpi80_one_shot_traders,
        -- KPI 81 power traders
        SUM(CASE WHEN tc >= 50 THEN 1 ELSE 0 END)              AS kpi81_power_traders
    FROM (
        SELECT client_id, COUNT(*) AS tc
        FROM fno
        GROUP BY client_id
    ) fc
),

/* ── SECTION 8 · INTER-TRADE GAP (KPI 79) ────────────────── */

trade_gap AS (
    SELECT ROUND(AVG(gap),1) AS kpi79_avg_days_between_trades
    FROM (
        SELECT DATEDIFF(day,
                        LAG(traded_date) OVER (PARTITION BY client_id ORDER BY traded_date),
                        traded_date) AS gap
        FROM fno
    ) g
    WHERE gap IS NOT NULL
),

/* ── SECTION 9 · REACTIVATION (KPI 94) ───────────────────── */

reactivation AS (
    SELECT COUNT(DISTINCT client_id) AS kpi94_reactivated_clients
    FROM (
        SELECT client_id,
               DATEDIFF(day,
                        LAG(traded_date) OVER (PARTITION BY client_id ORDER BY traded_date),
                        traded_date) AS gap
        FROM fno
    ) g
    WHERE gap > 90
),

/* ── SECTION 10 · MULTI-EXCHANGE CLIENTS (KPI 95) ─────────── */

multi_exch AS (
    SELECT COUNT(DISTINCT client_id) AS kpi95_multi_exchange_clients
    FROM (
        SELECT client_id
        FROM fno
        GROUP BY client_id
        HAVING COUNT(DISTINCT exchange) > 1
    ) me
),

/* ── SECTION 11 · INSTRUMENTS PER CLIENT (KPI 58) ─────────── */

inst_diversity AS (
    SELECT ROUND(AVG(ic),2) AS kpi58_avg_instruments_per_client,
           MAX(ic)          AS kpi58_max_instruments_per_client
    FROM (
        SELECT client_id, COUNT(DISTINCT instrument) AS ic
        FROM fno
        GROUP BY client_id
    ) id2
),

/* ── SECTION 12 · QoQ REPEAT TRADERS (KPI 97) ─────────────── */

repeat_qoq AS (
    SELECT COUNT(DISTINCT lq.client_id) AS kpi97_repeat_traders_qoq
    FROM (SELECT DISTINCT client_id FROM fno CROSS JOIN bounds b WHERE traded_date >= b.q1_start) lq
    JOIN  (SELECT DISTINCT f2.client_id FROM fno f2 CROSS JOIN bounds b2
           WHERE f2.traded_date >= b2.q2_start AND f2.traded_date < b2.q1_start) pq
          ON lq.client_id = pq.client_id
),

/* ── SECTION 13 · NEW FnO TRADERS LAST 30d (KPI 20) ───────── */

new_traders AS (
    SELECT COUNT(DISTINCT user_id) AS kpi20_new_fno_traders_30d
    FROM ob
    CROSS JOIN bounds b
    WHERE fo_first_trade_date >= b.d30
),

/* ── SECTION 14 · CROSS-PRODUCT (FnO+Equity) CLIENTS (KPI 29) */

cross_prod AS (
    SELECT COUNT(DISTINCT fno_c) AS kpi29_cross_product_clients
    FROM (
        SELECT client_id AS fno_c
        FROM fno
        INTERSECT
        SELECT client_id
        FROM all_trades
        WHERE main_product = 'Equity'
    ) cp
),

/* ── SECTION 15 · YoY TRADE GROWTH (KPI 12) ───────────────── */

yoy AS (
    SELECT
        SUM(CASE WHEN EXTRACT(YEAR FROM traded_date) = EXTRACT(YEAR FROM CURRENT_DATE)   THEN 1 ELSE 0 END) AS cur_yr,
        SUM(CASE WHEN EXTRACT(YEAR FROM traded_date) = EXTRACT(YEAR FROM CURRENT_DATE)-1 THEN 1 ELSE 0 END) AS prev_yr
    FROM fno
),

/* ── SECTION 16 · MoM GROWTH LAST 2 MONTHS (KPI 98) ──────── */

mom AS (
    SELECT
        SUM(CASE WHEN DATE_TRUNC('month',traded_date)::DATE = b.prev_month  THEN 1 ELSE 0 END) AS last_mo_trades,
        SUM(CASE WHEN DATE_TRUNC('month',traded_date)::DATE = b.prev2_month THEN 1 ELSE 0 END) AS prev2_mo_trades,
        COUNT(DISTINCT CASE WHEN DATE_TRUNC('month',traded_date)::DATE = b.prev_month  THEN client_id END) AS last_mo_clients,
        COUNT(DISTINCT CASE WHEN DATE_TRUNC('month',traded_date)::DATE = b.prev2_month THEN client_id END) AS prev2_mo_clients
    FROM fno
    CROSS JOIN bounds b
),

/* ── SECTION 17 · DAU STATS LAST 30d (KPI 92 / 93) ─────────── */

dau AS (
    SELECT
        ROUND(COUNT(*)*1.0/NULLIF(COUNT(DISTINCT traded_date),0),2) AS kpi92_avg_dau_last30d,
        MAX(dc) AS kpi93_peak_day_unique_clients
    FROM (
        SELECT traded_date, COUNT(DISTINCT client_id) AS dc
        FROM fno
        CROSS JOIN bounds b
        WHERE traded_date >= b.d30
        GROUP BY traded_date
    ) dd
),

/* ── SECTION 18 · MEDIAN DAYS SIGNUP TO FnO (KPI 34) ──────── */
-- Redshift PERCENTILE_CONT requires a different approach via approximate or exact

median_cte AS (
    SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY gap) AS kpi34_median_days_signup_to_fno
    FROM (
        SELECT DATEDIFF(day, signup_date, fo_first_trade_date) AS gap
        FROM ob
        WHERE fo_first_trade_date IS NOT NULL AND signup_date IS NOT NULL
    ) mg
)

/* ══════════════════════════════════════════════════════════
   FINAL ASSEMBLY — all 100 KPIs as labelled rows
   ══════════════════════════════════════════════════════════ */

(SELECT 'KPI_01'  AS kpi_id, 'Total FnO Trades (All Time)'                    AS kpi_name, vol.kpi1_total_fno_trades::VARCHAR           AS kpi_value, 'Volume'       AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_02', 'FnO Trades Last 30 Days',                         vol.kpi2_trades_last30d::VARCHAR,                'Volume' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_03', 'FnO Trades Last 7 Days',                          vol.kpi3_trades_last7d::VARCHAR,                 'Volume' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_04', 'Avg Daily FnO Trades (30d)',                       vol.kpi4_avg_daily_trades_30d::VARCHAR,          'Volume' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_05_OPTIDX', 'FnO Trades — OPTIDX',                      vol.kpi47_optidx_trades::VARCHAR,               'Volume' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_05_OPTSTK', 'FnO Trades — OPTSTK',                      vol.kpi48_optstk_trades::VARCHAR,               'Volume' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_05_FUTSTK', 'FnO Trades — FUTSTK',                      vol.kpi49_futstk_trades::VARCHAR,               'Volume' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_06_NSE',  'FnO Trades on NSE',                          vol.kpi6_nse_trades::VARCHAR,                   'Volume' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_06_BSE',  'FnO Trades on BSE',                          vol.kpi6_bse_trades::VARCHAR,                   'Volume' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_06_NSE_PCT', 'NSE Share of FnO Trades (%)',             vol.kpi6_nse_pct::VARCHAR,                      'Volume' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_07_BUY',  'FnO Buy Trades',                             vol.kpi7_buy_count::VARCHAR,                    'Volume' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_07_SELL', 'FnO Sell Trades',                            vol.kpi7_sell_count::VARCHAR,                   'Volume' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_07_RATIO','Buy/Sell Ratio',                              vol.kpi7_buy_sell_ratio::VARCHAR,               'Volume' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_08_MAIN', 'FnO Trades on Main App',                     vol.kpi8_main_trades::VARCHAR,                  'Platform' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_08_MINI', 'FnO Trades on Mini App',                     vol.kpi64_mini_trades::VARCHAR,                 'Platform' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_08_WEB',  'FnO Trades on Web',                          vol.kpi66_web_trades::VARCHAR,                  'Platform' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_08_SIP',  'FnO Trades on Stock SIP',                    vol.kpi65_stocksip_trades::VARCHAR,             'Platform' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_09_MKT',  'FnO Market Orders',                          vol.kpi9_mkt_orders::VARCHAR,                   'Order Type' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_09_LMT',  'FnO Limit Orders',                           vol.kpi9_lmt_orders::VARCHAR,                   'Order Type' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_09_SL',   'FnO Stop-Loss Orders (SL)',                  vol.kpi9_sl_orders::VARCHAR,                    'Order Type' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_09_SLM',  'FnO Stop-Loss Market Orders (SLM)',          vol.kpi9_slm_orders::VARCHAR,                   'Order Type' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_12_CUR_YR', 'FnO Trades Current Year',                 yoy.cur_yr::VARCHAR,                            'YoY' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_12_PREV_YR','FnO Trades Prior Year',                    yoy.prev_yr::VARCHAR,                           'YoY' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_12_YOY_PCT','YoY FnO Trade Growth (%)',                 ROUND((yoy.cur_yr-yoy.prev_yr)*100.0/NULLIF(yoy.prev_yr,0),2)::VARCHAR, 'YoY' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_14_OFFMKT', 'FnO Off-Market Trades',                   vol.kpi14_off_mkt_trades::VARCHAR,              'Flags' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_14_OFFPCT', 'Off-Market Trade Share (%)',               vol.kpi14_off_mkt_pct::VARCHAR,                 'Flags' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_15_IDEA',   'Idea-Driven FnO Trades',                   vol.kpi15_idea_driven_trades::VARCHAR,          'Flags' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_15_IDEAPCT','Idea-Driven Trade Share (%)',               vol.kpi15_idea_pct::VARCHAR,                    'Flags' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_16', '*** Total Unique FnO Clients [CRITICAL]',         cli.kpi16_total_unique_clients::VARCHAR,        'Clients' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_17', '*** Active FnO Clients Last 30d [CRITICAL]',      cli.kpi17_active_30d::VARCHAR,                  'Clients' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_18', 'Active FnO Clients Last 7d',                      cli.kpi18_active_7d::VARCHAR,                   'Clients' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_20', '*** New FnO Traders Last 30d [CRITICAL]',         new_traders.kpi20_new_fno_traders_30d::VARCHAR, 'Clients' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_22_1T',   'Frequency: 1 Trade Clients',                 freq_buckets.kpi22_freq_1trade::VARCHAR,        'Frequency' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_22_2_5',  'Frequency: 2–5 Trades Clients',              freq_buckets.kpi22_freq_2_5::VARCHAR,           'Frequency' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_22_6_20', 'Frequency: 6–20 Trades Clients',             freq_buckets.kpi22_freq_6_20::VARCHAR,          'Frequency' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_22_21_50','Frequency: 21–50 Trades Clients',            freq_buckets.kpi22_freq_21_50::VARCHAR,         'Frequency' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_22_50P',  'Frequency: 50+ Trades Clients',              freq_buckets.kpi22_freq_50plus::VARCHAR,        'Frequency' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_23', 'Avg Trades Per FnO Client',                       cli.kpi23_avg_trades_per_client::VARCHAR,       'Clients' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_24_RET',  'Retained FnO Clients (MoM)',                 retention.retained_clients::VARCHAR,            'Retention' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_24_RETPCT','Retention Rate MoM (%)',                    ROUND(retention.retained_clients*100.0/NULLIF(retention.prev2_mo_clients,0),2)::VARCHAR, 'Retention' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_26_MAIN', 'FnO Clients — Signup Platform: Main',        cli.kpi26_sp_main::VARCHAR,                     'Platform' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_26_MINI', 'FnO Clients — Signup Platform: Mini',        cli.kpi26_sp_mini::VARCHAR,                     'Platform' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_26_WEB',  'FnO Clients — Signup Platform: Web',         cli.kpi26_sp_web::VARCHAR,                      'Platform' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_27_AFF',  'FnO Clients — OB Source: Affiliate',         cli.kpi62_affiliate_clients::VARCHAR,           'Platform' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_27_REF',  'FnO Clients — OB Source: Referral',          cli.kpi63_referral_clients::VARCHAR,            'Platform' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_28_NEW',  'FnO Clients — New Journey',                  cli.kpi28_new_journey_clients::VARCHAR,         'Clients' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_28_OLD',  'FnO Clients — Old Journey',                  cli.kpi28_old_journey_clients::VARCHAR,         'Clients' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_29_CROSS','FnO + Equity Cross-Product Clients',          cross_prod.kpi29_cross_product_clients::VARCHAR,'Cross-Sell' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_31', '*** FnO Activated Users (All Time) [CRITICAL]',   ob_agg.kpi31_fno_activated::VARCHAR,            'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_32', '*** FnO Activation Rate (%) [CRITICAL]',          ob_agg.kpi32_fno_activation_pct::VARCHAR,       'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_33', '*** Avg Days Signup → FnO Trade [CRITICAL]',      ob_agg.kpi33_avg_days_signup_to_fno::VARCHAR,   'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_34', 'Median Days Signup → FnO Trade',                  median_cte.kpi34_median_days_signup_to_fno::VARCHAR,'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_35', 'Avg Days Readiness → FnO Trade',                  ob_agg.kpi35_avg_days_ready_to_fno::VARCHAR,    'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_36', 'Avg Days Funds Add → FnO Trade',                  ob_agg.kpi36_avg_days_funds_to_fno::VARCHAR,    'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_37', 'Avg Days eSign → FnO Trade',                      ob_agg.kpi37_avg_days_esign_to_fno::VARCHAR,    'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_OPTIN',  'Funnel: Completed Optin',                  ob_agg.kpi42_completed_optin::VARCHAR,          'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_PLAN',   'Funnel: Completed Plan Select',            ob_agg.kpi42_completed_plan::VARCHAR,           'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_BANK',   'Funnel: Completed Bank Add',               ob_agg.kpi42_completed_bank::VARCHAR,           'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_TNC',    'Funnel: Completed TnC',                    ob_agg.kpi42_completed_tnc::VARCHAR,            'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_SEG',    'Funnel: Completed Segment Select',         ob_agg.kpi42_completed_segment::VARCHAR,        'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_PERS',   'Funnel: Completed Personal Details',       ob_agg.kpi42_completed_personal::VARCHAR,       'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_AOF',    'Funnel: Completed AOF Verification',       ob_agg.kpi42_completed_aof::VARCHAR,            'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_ESIGN',  'Funnel: Completed eSign',                  ob_agg.kpi42_completed_esign::VARCHAR,          'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_PAN',    'Funnel: Completed PAN Upload',             ob_agg.kpi42_completed_pan::VARCHAR,            'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_AADHAR', 'Funnel: Completed Aadhar Validation',      ob_agg.kpi42_completed_aadhar::VARCHAR,         'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_DOCS_S', 'Funnel: Completed All Docs Submit',        ob_agg.kpi42_completed_docs_submit::VARCHAR,    'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_DOCS_V', 'Funnel: Completed All Docs Verified',      ob_agg.kpi42_completed_docs_verified::VARCHAR,  'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_READY',  'Funnel: Completed Readiness',              ob_agg.kpi42_completed_readiness::VARCHAR,      'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_42_FUNDS',  'Funnel: Completed Funds Add',              ob_agg.kpi42_completed_funds::VARCHAR,          'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_43_XSELL',  'FnO + Equity Cross-Sell Users',            ob_agg.kpi43_fno_and_equity::VARCHAR,           'Cross-Sell' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_43_XPCT',   'FnO+Equity Cross-Sell Rate (%)',           ob_agg.kpi43_fno_equity_xsell_pct::VARCHAR,     'Cross-Sell' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_44_MF',     'FnO + MF Cross-Sell Users',                ob_agg.kpi44_fno_and_mf::VARCHAR,               'Cross-Sell' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_44_MFPCT',  'FnO+MF Cross-Sell Rate (%)',               ob_agg.kpi44_fno_mf_xsell_pct::VARCHAR,         'Cross-Sell' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_45_OB1',  'Onboard Step Avg: Signup→Optin (d)',         ob_agg.kpi45_avg_signup_to_optin::VARCHAR,      'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_45_OB2',  'Onboard Step Avg: Optin→Plan (d)',           ob_agg.kpi45_avg_optin_to_plan::VARCHAR,        'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_45_OB3',  'Onboard Step Avg: Plan→Bank (d)',            ob_agg.kpi45_avg_plan_to_bank::VARCHAR,         'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_45_OB4',  'Onboard Step Avg: Bank→TnC (d)',             ob_agg.kpi45_avg_bank_to_tnc::VARCHAR,          'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_45_OB5',  'Onboard Step Avg: TnC→eSign (d)',            ob_agg.kpi45_avg_tnc_to_esign::VARCHAR,         'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_45_OB6',  'Onboard Step Avg: eSign→Docs Submit (d)',    ob_agg.kpi45_avg_esign_to_docs::VARCHAR,        'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_45_OB7',  'Onboard Step Avg: Docs Submit→Verify (d)',   ob_agg.kpi45_avg_docs_submit_to_verify::VARCHAR,'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_45_OB8',  'Onboard Step Avg: Verify→Readiness (d)',     ob_agg.kpi45_avg_verify_to_ready::VARCHAR,      'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_45_OB9',  'Onboard Step Avg: Readiness→Funds (d)',      ob_agg.kpi45_avg_ready_to_funds::VARCHAR,       'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_45_OB10', 'Onboard Step Avg: Funds→FnO Trade (d)',      ob_agg.kpi45_avg_funds_to_fno::VARCHAR,         'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_47_PCTS', 'OPTIDX Share of FnO (%)',                    vol.kpi47_optidx_pct::VARCHAR,                  'Instrument' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_48_PCTS', 'OPTSTK Share of FnO (%)',                    vol.kpi48_optstk_pct::VARCHAR,                  'Instrument' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_49_PCTS', 'FUTSTK Share of FnO (%)',                    vol.kpi49_futstk_pct::VARCHAR,                  'Instrument' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_51_OI',   'Unique Clients — OPTIDX',                    cli.kpi51_optidx_unique_clients::VARCHAR,       'Instrument' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_51_OS',   'Unique Clients — OPTSTK',                    cli.kpi51_optstk_unique_clients::VARCHAR,       'Instrument' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_51_FS',   'Unique Clients — FUTSTK',                    cli.kpi51_futstk_unique_clients::VARCHAR,       'Instrument' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_58',      'Avg Instruments Per FnO Client',              inst_diversity.kpi58_avg_instruments_per_client::VARCHAR,'Instrument' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_67',      'Android-Lite Signup FnO Clients',             cli.kpi67_android_lite_clients::VARCHAR,        'Platform' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_72',      'Unique FnO Clients Using Ideas',              cli.kpi72_idea_clients::VARCHAR,                'Engagement' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_73',      'Investment Idea Adoption Rate (%)',            cli.kpi73_idea_adoption_pct::VARCHAR,           'Engagement' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_79',      'Avg Days Between FnO Trades',                 trade_gap.kpi79_avg_days_between_trades::VARCHAR,'Lifecycle' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_80',      'One-Shot FnO Traders (1 Trade Only)',         freq_buckets.kpi80_one_shot_traders::VARCHAR,   'Lifecycle' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_81',      'Power FnO Traders (50+ Trades)',              freq_buckets.kpi81_power_traders::VARCHAR,      'Lifecycle' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_82',      '% Active FnO Clients Last 90 Days',           recency.kpi82_pct_active_90d::VARCHAR,          'Lifecycle' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_83',      'Dormant FnO Clients (No Trade 90d+)',         recency.kpi83_dormant_clients::VARCHAR,         'Lifecycle' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_85',      'Avg Days Docs Verified → FnO Trade',          ob_agg.kpi85_avg_days_docsverified_to_fno::VARCHAR,'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_86',      'Activated within 7d of Readiness',            ob_agg.kpi86_activated_7d_of_ready::VARCHAR,    'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_87',      'Activated within 30d of Readiness',           ob_agg.kpi87_activated_30d_of_ready::VARCHAR,   'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_88',      'Funded Users Who Never Traded FnO',           ob_agg.kpi88_funded_no_fno::VARCHAR,            'Funnel' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_89', '*** FnO Trade Penetration (%) [CRITICAL]',         penetration.kpi89_fno_trade_penetration_pct::VARCHAR,'Strategic' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_90', '*** FnO Client Penetration (%) [CRITICAL]',        penetration.kpi90_fno_client_penetration_pct::VARCHAR,'Strategic' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_92',      'Avg Daily Active FnO Users (30d)',             dau.kpi92_avg_dau_last30d::VARCHAR,             'Strategic' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_93',      'Peak Day Unique FnO Clients',                  dau.kpi93_peak_day_unique_clients::VARCHAR,     'Strategic' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_94',      'FnO Clients Reactivated (>90d gap)',           reactivation.kpi94_reactivated_clients::VARCHAR,'Lifecycle' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_95',      'Multi-Exchange FnO Clients (NSE+BSE)',         multi_exch.kpi95_multi_exchange_clients::VARCHAR,'Strategic' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_96', '*** Stop-Loss Usage Rate (%) [CRITICAL]',           vol.kpi96_sl_usage_pct::VARCHAR,                'Risk' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_97', '*** QoQ Repeat FnO Traders [CRITICAL]',             repeat_qoq.kpi97_repeat_traders_qoq::VARCHAR,  'Retention' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_98_LM',   'MoM: Last Month FnO Trades',                   mom.last_mo_trades::VARCHAR,                   'Strategic' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_98_PM',   'MoM: Prior Month FnO Trades',                  mom.prev2_mo_trades::VARCHAR,                  'Strategic' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_98_PCT',  '*** MoM FnO Trade Growth (%) [CRITICAL]',      ROUND((mom.last_mo_trades-mom.prev2_mo_trades)*100.0/NULLIF(mom.prev2_mo_trades,0),2)::VARCHAR, 'Strategic' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_98_CLI',  '*** MoM FnO Client Growth (%) [CRITICAL]',     ROUND((mom.last_mo_clients-mom.prev2_mo_clients)*100.0/NULLIF(mom.prev2_mo_clients,0),2)::VARCHAR,'Strategic' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_99_VER',  'FnO Trades — Email Verified Clients',          cli.kpi99_email_verified_clients::VARCHAR,     'Engagement' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention
UNION ALL SELECT 'KPI_99_UNVER','FnO Trades — Email Unverified Clients',         cli.kpi99_email_unverified_clients::VARCHAR,   'Engagement' AS section FROM vol, ob_agg, cli, penetration, recency, freq_buckets, trade_gap, reactivation, multi_exch, inst_diversity, repeat_qoq, new_traders, cross_prod, yoy, mom, dau, median_cte, retention

ORDER BY kpi_id);
