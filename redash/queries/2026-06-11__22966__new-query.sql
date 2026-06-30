-- Redash query export
-- id: 22966
-- name: New Query
-- created_at: 2026-06-10T09:31:25.610Z
-- updated_at: 2026-06-11T14:03:35.187Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
with monthly_activity AS (
    SELECT DATE_TRUNC('month', good_till_days_date)::date AS month,
    COUNT(DISTINCT CASE WHEN segment = 'E' and product not in('F') THEN order_no END) as eq_trade_count,
    COUNT(DISTINCT CASE WHEN segment = 'D' THEN order_no END) AS fno_trade_count,
    COUNT(DISTINCT CASE WHEN product_name = 'MTF' THEN order_no END) as mtf_trade_count,
    COUNT(DISTINCT order_no) as total_successful_txn
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    AND good_till_days_date >= '2026-05-01' 
    AND good_till_days_date < '2026-07-01' 
    GROUP BY 1
),
all_orders AS (
    SELECT DATE_TRUNC('month', good_till_days_date)::date AS month,
    COUNT(DISTINCT order_no) as total_txn
    FROM eq_summary.order_summary
    WHERE good_till_days_date >= '2026-05-01'
    AND good_till_days_date < '2026-07-01'
    GROUP BY 1
),
mf_monthly AS (
    SELECT date_trunc('month', created_at)::date AS month,
    COUNT(DISTINCT pm_transaction_id) as mf_total_txn,   
    COUNT(DISTINCT CASE WHEN pm_transaction_type = 'PURCHASE' AND pm_payment_status = 'PAYMENTDONE' 
          AND pm_transaction_status = 'SUCCESS' THEN pm_transaction_id END) AS mf_purchase_count,
    COUNT(DISTINCT CASE WHEN pm_transaction_type = 'NORMAL_REDEEM' THEN pm_transaction_id END) AS mf_sell_count
    FROM mf_transaction.mf_transaction
    WHERE created_at >= '2026-05-01'
    AND created_at < '2026-07-01'
    GROUP BY 1
),
ir_active AS (
    SELECT 
        DATE_TRUNC('month', created_at)::date AS month,  
        COUNT(DISTINCT user_id) AS ir_active_count
    FROM mf_paytmmoney.ir_users
    WHERE status = 'ACTIVE' 
      AND financial_product = 'EQUITY' 
      AND sub_product = 'CASH'
      AND created_at >= '2026-05-01'   
      AND created_at < '2026-07-01'
    GROUP BY 1
)
SELECT
a.month,
c.total_txn + b.mf_total_txn AS total_txn,
--a.total_successful_txn + b.mf_purchase_count AS total_successful_txn,
a.eq_trade_count,
a.fno_trade_count,
a.mtf_trade_count,
b.mf_purchase_count,
b.mf_sell_count,
i.ir_active_count
FROM monthly_activity a
LEFT JOIN mf_monthly b ON a.month = b.month
LEFT JOIN ir_active i ON a.month = i.month
LEFT JOIN all_orders c ON a.month = c.month
ORDER BY a.month
