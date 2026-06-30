-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-silver_mf_silver_user_monthly
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-silver_mf_silver_user_monthly
-- fetched_at: 2026-06-30 04:25:10
--
TRUNCATE TABLE analytics_gold.mf_gold_user_mtu;

INSERT INTO analytics_gold.mf_gold_user_mtu

WITH txn AS (
    SELECT
        date_trunc('month', transaction_date)::date AS txn_month,
        pm_user_id,
        pm_transaction_type,
        pm_investment_type,
        pm_transaction_id,
        amount
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_status IN ('SUCCESS', 'UPLOADED', 'AMOUNTCREDITED')
      AND pm_transaction_id NOT LIKE 'E%'
)

SELECT
    txn_month,
    TO_CHAR(txn_month, 'Mon YYYY') AS month,

    /* MTU */
    COUNT(DISTINCT pm_user_id) AS mf_mtu,

    /* Lumpsum Users */
    COUNT(DISTINCT CASE
        WHEN pm_transaction_type = 'PURCHASE'
         AND pm_investment_type = 'LUMPSUM'
        THEN pm_user_id
    END) AS lumpsum_users,

    /* Lumpsum Transactions */
    COUNT(DISTINCT CASE
        WHEN pm_transaction_type = 'PURCHASE'
         AND pm_investment_type = 'LUMPSUM'
        THEN pm_transaction_id
    END) AS lumpsum_txn,

    /* SIP Users */
    COUNT(DISTINCT CASE
        WHEN pm_transaction_type = 'PURCHASE'
         AND pm_investment_type = 'SIP'
        THEN pm_user_id
    END) AS sip_users,

    /* SIP Transactions */
    COUNT(DISTINCT CASE
        WHEN pm_transaction_type = 'PURCHASE'
         AND pm_investment_type = 'SIP'
        THEN pm_transaction_id
    END) AS sip_txn,

    /* Redemption Users */
    COUNT(DISTINCT CASE
        WHEN pm_transaction_type IN ('INSTANT_REDEEM', 'NORMAL_REDEEM')
        THEN pm_user_id
    END) AS redemption_users,

    /* Redemption Transactions */
    COUNT(DISTINCT CASE
        WHEN pm_transaction_type IN ('INSTANT_REDEEM', 'NORMAL_REDEEM')
        THEN pm_transaction_id
    END) AS redemption_txn,

    /* Lumpsum Amount */
    SUM(CASE
        WHEN pm_transaction_type = 'PURCHASE'
         AND pm_investment_type = 'LUMPSUM'
        THEN amount
        ELSE 0
    END) AS lumpsum_amount,

    /* SIP Amount */
    SUM(CASE
        WHEN pm_transaction_type = 'PURCHASE'
         AND pm_investment_type = 'SIP'
        THEN amount
        ELSE 0
    END) AS sip_amount,

    /* Total Purchase Amount */
    SUM(CASE
        WHEN pm_transaction_type = 'PURCHASE'
        THEN amount
        ELSE 0
    END) AS purchase_amount,

    /* Redemption Amount */
    SUM(CASE
        WHEN pm_transaction_type IN ('INSTANT_REDEEM', 'NORMAL_REDEEM')
        THEN amount
        ELSE 0
    END) AS redemption_amount,

    /* Net AUM Addition */
    SUM(CASE
        WHEN pm_transaction_type = 'PURCHASE'
        THEN amount
        WHEN pm_transaction_type IN ('INSTANT_REDEEM', 'NORMAL_REDEEM')
        THEN -amount
        ELSE 0
    END) AS net_amount_addition

FROM txn

GROUP BY 1, 2
ORDER BY txn_month DESC;
