-- Redash query export
-- id: 22502
-- name: New Query
-- created_at: 2026-05-15T06:20:38.075Z
-- updated_at: 2026-05-15T06:20:38.075Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    exch_order_no,
    client_id::varchar,
    ucc_code,
    segment,
    product,
    product_name,
    traded_qty,
    txn_type,
    date(good_till_days_date) as trade_date
FROM eq_summary.order_summary
WHERE exch_order_no = '1000000017642364'
--  AND date(good_till_days_date) BETWEEN '2026-03-01' AND '2026-03-31';
