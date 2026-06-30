-- Redash query export
-- id: 21189
-- name: corr mf user existing in os
-- created_at: 2026-02-23T04:04:15.801Z
-- updated_at: 2026-02-23T04:04:15.801Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- first trade mf user existing in order summary table 
WITH eq_first AS (
    SELECT 
        client_id
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    GROUP BY client_id
    HAVING MIN(good_till_days_date) >= '2025-12-01'
       AND MIN(good_till_days_date) <  '2026-01-01'
)

SELECT COUNT(DISTINCT mf.pm_user_id) AS user_count
FROM mf_transaction.mf_transaction mf
JOIN eq_first eq
    ON mf.pm_user_id = eq.client_id;
