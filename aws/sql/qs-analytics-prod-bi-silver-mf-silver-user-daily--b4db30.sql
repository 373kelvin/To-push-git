-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-silver_mf_silver_user_daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-silver_mf_silver_user_daily
-- fetched_at: 2026-06-30 04:25:03
--
drop table if exists analytics_silver.mf_silver_user_dtu
;

CREATE TABLE analytics_silver.mf_silver_user_dtu AS

WITH txn AS (
    SELECT
        CAST(transaction_date AS DATE) AS txn_date,
        pm_user_id,
        pm_transaction_type,
        pm_investment_type,
        pm_transaction_id,
        amount
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_status IN ('SUCCESS','UPLOADED','AMOUNTCREDITED')
      AND pm_transaction_id NOT LIKE 'E%'
)

SELECT
    txn_date,

    count(distinct pm_user_id) daily_transacted_user_mf,

    /* Any MF Activity */
    1 AS active_user,

    /* Lumpsum */
    COUNT(DISTINCT CASE
        WHEN pm_transaction_type = 'PURCHASE'
         AND pm_investment_type = 'LUMPSUM'
        THEN pm_transaction_id
    END) AS lumpsum_txn,

    SUM(CASE
        WHEN pm_transaction_type = 'PURCHASE'
         AND pm_investment_type = 'LUMPSUM'
        THEN amount ELSE 0
    END) AS lumpsum_amount,

    /* SIP */
    COUNT(DISTINCT CASE
        WHEN pm_transaction_type = 'PURCHASE'
         AND pm_investment_type = 'SIP'
        THEN pm_transaction_id
    END) AS sip_txn,

    SUM(CASE
        WHEN pm_transaction_type = 'PURCHASE'
         AND pm_investment_type = 'SIP'
        THEN amount ELSE 0
    END) AS sip_amount,

    /* Redemption */
    COUNT(DISTINCT CASE
        WHEN pm_transaction_type IN ('INSTANT_REDEEM','NORMAL_REDEEM')
        THEN pm_transaction_id
    END) AS redemption_txn,

    SUM(CASE
        WHEN pm_transaction_type IN ('INSTANT_REDEEM','NORMAL_REDEEM')
        THEN amount ELSE 0
    END) AS redemption_amount,

    /* Total Purchase */
    COUNT(DISTINCT CASE
        WHEN pm_transaction_type = 'PURCHASE'
        THEN pm_transaction_id
    END) AS purchase_txn,

    SUM(CASE
        WHEN pm_transaction_type = 'PURCHASE'
        THEN amount ELSE 0
    END) AS purchase_amount,

    /* Net Amount Addition */
    SUM(CASE
        WHEN pm_transaction_type = 'PURCHASE' THEN amount
        WHEN pm_transaction_type IN ('INSTANT_REDEEM','NORMAL_REDEEM') THEN -amount
        ELSE 0
    END) AS net_amount_addition

FROM txn 
GROUP BY 1 
-- having COUNT(DISTINCT CASE
--         WHEN pm_transaction_type = 'PURCHASE'
--          AND pm_investment_type = 'SIP'
--         THEN pm_transaction_id
--     END) > 0
ORDER BY txn_date DESC
