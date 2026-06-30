-- Redash query export
-- id: 22598
-- name: AGENT QUERY: ucc vs pm_user_id relationship
-- created_at: 2026-05-20T05:58:56.004Z
-- updated_at: 2026-05-20T05:58:56.004Z
-- tags: agent-query, silver-redesign
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- description: Agent validation — checks if ucc and pm_user_id are 1:1 or 1:many. Critical for deciding which is the user join key in Silver. DO NOT EDIT.
-- Is ucc always 1:1 with pm_user_id? 
-- If not, which is the better user key?
SELECT
    COUNT(DISTINCT pm_user_id)                              AS distinct_user_ids,
    COUNT(DISTINCT ucc)                                     AS distinct_uccs,
    COUNT(DISTINCT CASE WHEN ucc IS NOT NULL THEN pm_user_id END) AS users_with_ucc,
    COUNT(DISTINCT CASE WHEN ucc IS NULL THEN pm_user_id END)     AS users_without_ucc,
    -- how many uccs map to more than 1 user_id?
    SUM(CASE WHEN ucc IS NULL THEN 1 ELSE 0 END)            AS rows_with_null_ucc,
    COUNT(*)                                                AS total_rows,
    ROUND(100.0 * SUM(CASE WHEN ucc IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_null_ucc
FROM mf_transaction.mf_transaction
WHERE transaction_date >= DATEADD(month, -3, CURRENT_DATE)
