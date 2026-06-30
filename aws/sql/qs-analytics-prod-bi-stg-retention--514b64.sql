-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-stg_retention
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-stg_retention
-- fetched_at: 2026-06-30 04:25:16
--
DROP TABLE IF EXISTS stg_retention;

CREATE TEMP TABLE stg_retention AS
SELECT
    LOWER(TRIM(flag)) AS flag_norm,
    TO_DATE(first_trade_month || '-01','YYYY-MM-DD') AS first_trade_month,
    TO_DATE('01-' || trade_cohort,'DD-Mon-YYYY') AS trade_month,
    kra_flag,
    gender,
    age AS age_bucket,
    income_range AS income_bucket,
    LOWER(TRIM(state)) AS state,
    tier AS city_tier,
    users,
    orders,
    turnover,
    brokerage
FROM analytics_team.ever_traded_summery_new_v3
WHERE LOWER(TRIM(flag)) IN ('eq','mtf','fo','overall');


-- EQUITY
DELETE FROM analytics_gold.equity_monthly_retention;

INSERT INTO analytics_gold.equity_monthly_retention
(
    product_flag,
    first_trade_month,
    trade_month,
    kra_flag,
    gender,
    age_bucket,
    income_bucket,
    state,
    city_tier,
    users,
    orders,
    turnover,
    brokerage,
    updated_at
)
SELECT
    'equity',
    first_trade_month,
    trade_month,
    kra_flag,
    gender,
    age_bucket,
    income_bucket,
    state,
    city_tier,
    users,
    orders,
    turnover,
    brokerage,
    CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())
FROM stg_retention
WHERE flag_norm = 'eq';


-- MTF
DELETE FROM analytics_gold.mtf_monthly_retention;

INSERT INTO analytics_gold.mtf_monthly_retention
SELECT
    'mtf',
    first_trade_month,
    trade_month,
    kra_flag,
    gender,
    age_bucket,
    income_bucket,
    state,
    city_tier,
    users,
    orders,
    turnover,
    brokerage,
    CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())
FROM stg_retention
WHERE flag_norm = 'mtf';


-- FNO
DELETE FROM analytics_gold.fno_monthly_retention;

INSERT INTO analytics_gold.fno_monthly_retention
SELECT
    'fno',
    first_trade_month,
    trade_month,
    kra_flag,
    gender,
    age_bucket,
    income_bucket,
    state,
    city_tier,
    users,
    orders,
    turnover,
    brokerage,
    CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())
FROM stg_retention
WHERE flag_norm = 'fo';


-- OVERALL EQ + FNO
DELETE FROM analytics_gold.overall_eq_fno_monthly_retention;

INSERT INTO analytics_gold.overall_eq_fno_monthly_retention
SELECT
    'overall_eq_fno',
    first_trade_month,
    trade_month,
    kra_flag,
    gender,
    age_bucket,
    income_bucket,
    state,
    city_tier,
    users,
    orders,
    turnover,
    brokerage,
    CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())
FROM stg_retention
WHERE flag_norm = 'overall';


ANALYZE analytics_gold.equity_monthly_retention;
ANALYZE analytics_gold.mtf_monthly_retention;
ANALYZE analytics_gold.fno_monthly_retention;
ANALYZE analytics_gold.overall_eq_fno_monthly_retention;


-- Verification
SELECT 'equity' AS product, COUNT(*) AS rows_loaded
FROM analytics_gold.equity_monthly_retention

UNION ALL
SELECT 'mtf', COUNT(*)
FROM analytics_gold.mtf_monthly_retention

UNION ALL
SELECT 'fno', COUNT(*)
FROM analytics_gold.fno_monthly_retention

UNION ALL
SELECT 'overall', COUNT(*)
FROM analytics_gold.overall_eq_fno_monthly_retention

ORDER BY product;
