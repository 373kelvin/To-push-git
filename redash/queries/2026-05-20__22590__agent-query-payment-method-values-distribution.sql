-- Redash query export
-- id: 22590
-- name: AGENT QUERY: payment method values distribution
-- created_at: 2026-05-20T05:11:57.254Z
-- updated_at: 2026-05-20T05:11:57.254Z
-- tags: agent-query, silver-validation
-- categories: payments
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- description: Agent validation query — checks distinct pm_payment_method values and payment lag column coverage for Silver 3 design. DO NOT EDIT.
SELECT
    UPPER(TRIM(pm_payment_method))                         AS payment_method,
    COUNT(*)                                               AS txn_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)    AS pct_of_total,
    SUM(CASE WHEN debit_date IS NOT NULL THEN 1 ELSE 0 END)          AS has_debit_date,
    SUM(CASE WHEN amount_credited_date IS NOT NULL THEN 1 ELSE 0 END) AS has_credit_date,
    SUM(CASE WHEN refund_requested_date IS NOT NULL THEN 1 ELSE 0 END) AS has_refund_req,
    SUM(CASE WHEN utr_no IS NOT NULL THEN 1 ELSE 0 END)              AS has_utr
FROM mf_transaction.mf_transaction
WHERE transaction_date >= '2025-01-01'
GROUP BY 1
ORDER BY 2 DESC
LIMIT 30
