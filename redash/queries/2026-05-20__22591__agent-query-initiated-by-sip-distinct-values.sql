-- Redash query export
-- id: 22591
-- name: AGENT QUERY: initiated_by_sip distinct values
-- created_at: 2026-05-20T05:11:59.881Z
-- updated_at: 2026-05-20T05:11:59.881Z
-- tags: agent-query, silver-validation
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- description: Agent validation query — checks what values exist in initiated_by_sip to confirm VARCHAR handling in Silver 1 is correct. DO NOT EDIT.
SELECT
    initiated_by_sip,
    COUNT(*)                                            AS row_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct
FROM mf_transaction.mf_transaction
WHERE transaction_date >= '2025-01-01'
GROUP BY 1
ORDER BY 2 DESC
LIMIT 20
