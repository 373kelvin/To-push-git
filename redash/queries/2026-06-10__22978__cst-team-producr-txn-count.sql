-- Redash query export
-- id: 22978
-- name: CST TEAM , Producr Txn Count
-- created_at: 2026-06-10T14:47:07.348Z
-- updated_at: 2026-06-10T16:23:01.514Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH eq_monthly AS (
    SELECT
        DATE_TRUNC('month', good_till_days_date)::date AS month,
        COUNT(DISTINCT CASE WHEN segment = 'E' AND product not in ('F') THEN order_no END) AS eq_txns,
        COUNT(DISTINCT CASE WHEN segment = 'D' THEN order_no END) AS fno_txns,
        COUNT(DISTINCT CASE WHEN product in ('F') THEN order_no END) AS mtf_txns
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    AND good_till_days_date >= '2026-05-01'
    AND good_till_days_date < '2026-07-01'
    GROUP BY 1
),
mf_monthly AS (
    SELECT
        DATE_TRUNC('month', created_at)::date AS month,
COUNT(DISTINCT CASE WHEN 
    (pm_transaction_type = 'PURCHASE' AND pm_payment_status = 'PAYMENTDONE' AND pm_investment_type IN ('SIP', 'LUMPSUM'))
    OR (pm_transaction_type IN ('NORMAL_REDEEM', 'INSTANT_REDEEM') AND pm_transaction_status IN ('SUCCESS', 'AMOUNTCREDITED'))
    THEN pm_transaction_id END) AS mf_txns,

COUNT(DISTINCT CASE WHEN pm_investment_type = 'SIP'
      AND pm_transaction_type = 'PURCHASE'
    AND pm_payment_status = 'PAYMENTDONE' THEN pm_transaction_id END) AS mf_sip_txns,
    
COUNT(DISTINCT CASE WHEN pm_investment_type = 'LUMPSUM' 
       AND pm_transaction_type = 'PURCHASE'
        AND pm_payment_status = 'PAYMENTDONE' THEN pm_transaction_id END) AS mf_lumpsum_txns,
        
COUNT(DISTINCT CASE WHEN pm_transaction_type IN ('NORMAL_REDEEM', 'INSTANT_REDEEM')
    AND pm_transaction_status IN ('SUCCESS', 'AMOUNTCREDITED')
    THEN pm_transaction_id END) AS mf_redeem_txns
FROM mf_transaction.mf_transaction
WHERE created_at >= '2026-05-01'
AND created_at < '2026-07-01'
GROUP BY 1
),
ir_monthly AS (
    SELECT
        DATE_TRUNC('month', created_at)::date AS month,
        COUNT(DISTINCT user_id) AS ir_users
    FROM mf_paytmmoney.ir_users
    WHERE readiness_date is not null
    AND financial_product = 'EQUITY'
    AND sub_product = 'CASH'
    AND created_at >= '2026-05-01'
    AND created_at < '2026-07-01'
    GROUP BY 1
)
SELECT
    e.month,
    m.mf_txns,
    e.eq_txns,
    e.fno_txns,
    e.mtf_txns,
    m.mf_sip_txns + m.mf_lumpsum_txns AS mf_sip_lumpsum_txns,
    m.mf_redeem_txns,
    i.ir_users
FROM eq_monthly e
LEFT JOIN mf_monthly m ON e.month = m.month
LEFT JOIN ir_monthly i ON e.month = i.month
ORDER BY e.month
