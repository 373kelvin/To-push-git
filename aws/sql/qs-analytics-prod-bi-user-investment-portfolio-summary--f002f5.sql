-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_investment_portfolio_summary
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_investment_portfolio_summary
-- fetched_at: 2026-06-30 04:28:18
--
drop table analytics_team.user_investment_portfolio_summary
 
CREATE TABLE analytics_team.user_investment_portfolio_summary AS

WITH IrUsers AS (
    SELECT
        user_id::VARCHAR,
        MIN(readiness_date::DATE) AS IR_ready_date
    FROM mf_paytmmoney.ir_users
    WHERE financial_product = 'EQUITY' AND status = 'ACTIVE'
    GROUP BY user_id
),
MfAum AS (
    SELECT
        a.user_id::VARCHAR,
        SUM(a.total_allocated_units * b.nav) AS mf_aum,
        SUM(a.total_invested_amount) AS mf_invested_amount,
        CASE
            WHEN SUM(a.total_allocated_units * b.nav) BETWEEN 1 AND 10000 THEN '1.0-10K'
            WHEN SUM(a.total_allocated_units * b.nav) BETWEEN 10001 AND 25000 THEN '2.10-25K'
            WHEN SUM(a.total_allocated_units * b.nav) BETWEEN 25001 AND 75000 THEN '3.25-75K'
            WHEN SUM(a.total_allocated_units * b.nav) BETWEEN 75001 AND 200000 THEN '4.75-200K'
            WHEN SUM(a.total_allocated_units * b.nav) BETWEEN 200001 AND 750000 THEN '5.2-7.5L'
            WHEN SUM(a.total_allocated_units * b.nav) BETWEEN 750001 AND 2500000 THEN '6.7.5-25L'
            WHEN SUM(a.total_allocated_units * b.nav) > 2500000 THEN '7.25+'
            ELSE 'NA/0'
        END AS mf_aum_bucket
    FROM mf_portfolio.portfolio_schemeview a
    LEFT JOIN mf_portfolio.portfolio_latest_nav_info b ON a.isin = b.isin
    WHERE a.total_allocated_units > 0
    GROUP BY a.user_id::VARCHAR
),
EqAum AS (
    SELECT
        client_id::VARCHAR AS user_id,
        SUM(qty * cost_price) AS eq_invested_amount,
        SUM(qty * previous_close) AS eq_aum,
        CASE
            WHEN SUM(qty * previous_close) BETWEEN 1 AND 5000 THEN '1.0-5K'
            WHEN SUM(qty * previous_close) BETWEEN 5001 AND 20000 THEN '2.5-20K'
            WHEN SUM(qty * previous_close) BETWEEN 20001 AND 50000 THEN '3.20-50K'
            WHEN SUM(qty * previous_close) BETWEEN 50001 AND 100000 THEN '4.50K-1L'
            WHEN SUM(qty * previous_close) BETWEEN 100001 AND 200000 THEN '5.1-2L'
            WHEN SUM(qty * previous_close) BETWEEN 200001 AND 500000 THEN '6.2-5L'
            WHEN SUM(qty * previous_close) > 7.500000 THEN '5L+'
            ELSE 'NA/0'
        END AS eq_aum_bucket
    FROM eq_oms.rms_client_security_limit
    GROUP BY client_id::VARCHAR
),
ActivityStatus AS (
    SELECT
        COALESCE(mf_users.user_id::VARCHAR, eq_users.user_id::VARCHAR) AS user_id,
        CASE
            WHEN mf_users.user_id IS NOT NULL AND eq_users.user_id IS NOT NULL THEN 'Both Active'
            WHEN mf_users.user_id IS NOT NULL THEN 'Only MF Active'
            WHEN eq_users.user_id IS NOT NULL THEN 'Only Equity Active'
            ELSE 'Not Active'
        END AS activity_status
    FROM (
        SELECT DISTINCT pm_user_id::VARCHAR AS user_id
        FROM mf_transaction.mf_transaction
        WHERE pm_transaction_type = 'PURCHASE'
          AND pm_transaction_status = 'SUCCESS'
          AND pm_payment_status = 'PAYMENTDONE'
          AND transaction_date > '2024-04-01'
    ) AS mf_users
    FULL OUTER JOIN (
        SELECT DISTINCT client_id::VARCHAR AS user_id
        FROM eq_summary.order_summary
        WHERE traded_qty > 0 AND good_till_days_date > '2024-04-01'
    ) AS eq_users ON mf_users.user_id = eq_users.user_id
),
SipData AS (
    SELECT
        pm_user_id::VARCHAR AS user_id,
        MIN(CASE WHEN pm_transaction_status = 'SUCCESS' THEN transaction_date::DATE END) AS first_mf_date,
        MIN(CASE WHEN pm_investment_type = 'SIP' THEN transaction_date::DATE END) AS first_sip_date,
        MIN(CASE WHEN pm_investment_type = 'SIP' AND sip_frequency = 'DAILY' THEN transaction_date::DATE END) AS first_Daily_sip_date,
        MIN(CASE WHEN pm_investment_type = 'SIP' AND sip_frequency = 'MONTHLY' THEN transaction_date::DATE END) AS first_Monthly_sip_date,
        MIN(CASE WHEN pm_investment_type = 'LUMPSUM' THEN transaction_date::DATE END) AS first_lumpsum_date
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_status = 'SUCCESS'
    GROUP BY pm_user_id::VARCHAR
)
SELECT
    COALESCE(ir.user_id, mf.user_id, eq.user_id, act.user_id, sip.user_id) AS user_id,
    ir.IR_ready_date,
    COALESCE(mf.mf_aum, 0) AS mf_aum,
    COALESCE(mf.mf_aum_bucket, 'NA/0') AS mf_aum_bucket,
    COALESCE(eq.eq_aum, 0) AS eq_aum,
    COALESCE(eq.eq_aum_bucket, 'NA/0') AS eq_aum_bucket,
    act.activity_status AS mf_eq_1_year_activity,
    sip.first_sip_date,
    sip.first_mf_date,
    sip.first_Daily_sip_date,
    sip.first_Monthly_sip_date,
    sip.first_lumpsum_date
FROM IrUsers ir
FULL OUTER JOIN MfAum mf ON ir.user_id = mf.user_id
FULL OUTER JOIN EqAum eq ON COALESCE(ir.user_id, mf.user_id) = eq.user_id
FULL OUTER JOIN ActivityStatus act ON COALESCE(ir.user_id, mf.user_id, eq.user_id) = act.user_id
FULL OUTER JOIN SipData sip ON COALESCE(ir.user_id, mf.user_id, eq.user_id, act.user_id) = sip.user_id;
