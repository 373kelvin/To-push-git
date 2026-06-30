-- Redash query export
-- id: 22597
-- name: AGENT QUERY: MAU MTU monthly pattern validation
-- created_at: 2026-05-20T05:58:50.600Z
-- updated_at: 2026-05-20T05:58:50.600Z
-- tags: agent-query, silver-redesign
-- categories: mf
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- description: Agent validation — confirms how analysts compute MAU/MTU. Replicates the most common pattern found in top 30 queries. DO NOT EDIT.
-- Replicating the core MAU/MTU pattern found in 87% of top queries
-- Analysts always: COUNT(DISTINCT ucc or pm_user_id) GROUP BY month
SELECT
    DATE_TRUNC('month', transaction_date)::DATE            AS txn_month,
    COUNT(DISTINCT ucc)                                     AS mau_by_ucc,
    COUNT(DISTINCT pm_user_id)                              AS mau_by_user_id,
    -- check if ucc and pm_user_id are 1:1 or 1:many
    COUNT(DISTINCT pm_user_id) - COUNT(DISTINCT ucc)        AS user_id_minus_ucc,
    COUNT(DISTINCT CASE WHEN pm_investment_type ILIKE '%SIP%' THEN pm_user_id END) AS sip_mau,
    COUNT(DISTINCT CASE WHEN pm_investment_type ILIKE '%LUMPSUM%' OR pm_transaction_type = 'PURCHASE' THEN pm_user_id END) AS lumpsum_mau,
    COUNT(DISTINCT CASE WHEN pm_transaction_type IN ('REDEMPTION','SELL') THEN pm_user_id END) AS redeeming_mau,
    COUNT(pm_transaction_id)                                AS total_txns,
    SUM(amount)                                             AS total_amount
FROM mf_transaction.mf_transaction
WHERE pm_transaction_status NOT IN ('FAILED','REJECTED')
  AND transaction_date >= DATEADD(month, -6, DATE_TRUNC('month', CURRENT_DATE))
GROUP BY 1
ORDER BY 1 DESC
