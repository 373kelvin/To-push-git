-- Redash query export
-- id: 22599
-- name: AGENT QUERY: scheme month aggregation pattern
-- created_at: 2026-05-20T05:59:01.873Z
-- updated_at: 2026-05-20T05:59:01.873Z
-- tags: agent-query, silver-redesign
-- categories: mf
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- description: Agent validation — validates if a scheme-month Silver table would be useful. Checks scheme-level query patterns found in top 34% of queries. DO NOT EDIT.
-- Validating scheme-grain Silver 4 usefulness
-- Top 34% of queries do GROUP BY scheme_code/isin
SELECT
    DATE_TRUNC('month', transaction_date)::DATE             AS txn_month,
    isin,
    scheme_name,
    pm_amc_code,
    COUNT(DISTINCT pm_user_id)                              AS unique_investors,
    COUNT(DISTINCT ucc)                                     AS unique_ucc,
    COUNT(pm_transaction_id)                                AS txn_count,
    SUM(CASE WHEN pm_investment_type ILIKE '%SIP%' THEN 1 ELSE 0 END) AS sip_txns,
    SUM(CASE WHEN pm_transaction_type = 'PURCHASE' AND pm_investment_type NOT ILIKE '%SIP%' THEN 1 ELSE 0 END) AS lumpsum_txns,
    SUM(CASE WHEN pm_transaction_type IN ('REDEMPTION','SELL') THEN 1 ELSE 0 END) AS redemption_txns,
    SUM(amount)                                             AS total_invested,
    SUM(units)                                              AS total_units,
    AVG(nav)                                                AS avg_nav
FROM mf_transaction.mf_transaction
WHERE pm_transaction_status NOT IN ('FAILED','REJECTED')
  AND transaction_date >= DATE_TRUNC('month', CURRENT_DATE)
GROUP BY 1, 2, 3, 4
ORDER BY 5 DESC
LIMIT 50
