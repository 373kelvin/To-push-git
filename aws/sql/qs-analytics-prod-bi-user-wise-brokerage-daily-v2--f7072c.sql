-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_wise_brokerage_daily_v2
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_wise_brokerage_daily_v2
-- fetched_at: 2026-06-30 04:29:22
--
-- =============================================
-- STEP 1: Drop and recreate staging table
-- =============================================
BEGIN;
DROP TABLE IF EXISTS analytics_team.stg_user_wise_brokerage_daily_v2;
SELECT * INTO analytics_team.stg_user_wise_brokerage_daily_v2
FROM analytics_team.user_wise_brokerage_daily_v2
LIMIT 0;
COMMIT;
-- =============================================
-- STEP 2: Load last 7 days into staging
-- =============================================
BEGIN;
INSERT INTO analytics_team.stg_user_wise_brokerage_daily_v2
WITH orders_daily AS (
    SELECT
        a.client_id::bigint                          AS user_id,
        u.equity_ucc::varchar                        AS ucc,
        a.traded_date::date                          AS order_date,
        SUM(a.brokerage)                             AS total_brokerage,
        SUM(CASE WHEN a.main_product = 'FNO' THEN a.brokerage END)        AS fno_brokerage,
        SUM(CASE WHEN a.main_product = 'Equity' AND a.sub_product NOT IN ('MTF') THEN a.brokerage END) AS eq_brokerage,
        SUM(CASE WHEN a.sub_product = 'MTF' THEN a.brokerage END)         AS mtf_brokerage,
        SUM(CASE WHEN a.etf_flag = 1 THEN a.brokerage END)                AS etf_brokerage,
        SUM(CASE WHEN a.sub_product = 'Intraday' THEN a.brokerage END)    AS int_brokerage,
        SUM(CASE WHEN a.sub_product = 'T5' THEN a.brokerage END)          AS t5_brokerage
    FROM analytics_team.pml_product_orders_brokerage_table_daily a
    JOIN mf_paytmmoney.user_onboarding_details u
        ON a.client_id = u.user_id::varchar
    WHERE a.traded_date >= DATEADD(day, -7, CURRENT_DATE)
      AND a.traded_date < CURRENT_DATE
    GROUP BY 1, 2, 3
),
mtf_interest_daily AS (
    SELECT
        b.user_id::bigint                AS user_id,
        i.ucc::varchar                   AS ucc,
        DATE(i.dpc_date)::date           AS order_date,
        SUM(i.interest_charges)          AS mtf_interest
    FROM dbo.staging_accrual_charges_mtf_history i
    JOIN mf_paytmmoney.user_onboarding_details b
        ON i.ucc = b.equity_ucc
    WHERE DATE(i.dpc_date) >= DATEADD(day, -7, CURRENT_DATE)
      AND DATE(i.dpc_date) < CURRENT_DATE
    GROUP BY 1, 2, 3
),
combined AS (
    SELECT
        user_id, ucc, order_date,
        total_brokerage, fno_brokerage, eq_brokerage, mtf_brokerage,
        NULL::numeric AS mtf_interest,
        etf_brokerage, int_brokerage, t5_brokerage
    FROM orders_daily
    UNION ALL
    SELECT
        user_id, ucc, order_date,
        NULL, NULL, NULL, NULL,
        mtf_interest,
        NULL, NULL, NULL
    FROM mtf_interest_daily
)
SELECT
    user_id,
    ucc,
    order_date,
    NULL::numeric         AS total_revenue,
    SUM(total_brokerage)  AS total_brokerage,
    SUM(fno_brokerage)    AS fno_brokerage,
    SUM(eq_brokerage)     AS eq_brokerage,
    SUM(mtf_brokerage)    AS mtf_brokerage,
    SUM(mtf_interest)     AS mtf_interest,
    SUM(etf_brokerage)    AS etf_brokerage,
    SUM(int_brokerage)    AS int_brokerage,
    SUM(t5_brokerage)     AS t5_brokerage
FROM combined
GROUP BY 1, 2, 3;
COMMIT;
-- =============================================
-- STEP 3: Delete last 7 days from main, reload from staging
-- =============================================
BEGIN;
DELETE FROM analytics_team.user_wise_brokerage_daily_v2
WHERE order_date >= DATEADD(day, -7, CURRENT_DATE)
  AND order_date < CURRENT_DATE;
INSERT INTO analytics_team.user_wise_brokerage_daily_v2
SELECT *
FROM analytics_team.stg_user_wise_brokerage_daily_v2;
COMMIT;
