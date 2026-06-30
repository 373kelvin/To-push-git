-- Redash query export
-- id: 22497
-- name: New Query
-- created_at: 2026-05-15T06:18:24.161Z
-- updated_at: 2026-05-15T06:18:24.161Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT *
FROM eq_summary.order_summary
WHERE client_id::varchar = '295434473'
  AND segment = 'E'
 -- AND product NOT IN ('F')
  AND traded_qty > 0
  AND date(good_till_days_date) BETWEEN '2026-03-01' AND '2026-03-31'
ORDER BY good_till_days_date DESC;
