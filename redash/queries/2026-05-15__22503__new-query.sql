-- Redash query export
-- id: 22503
-- name: New Query
-- created_at: 2026-05-15T06:20:52.565Z
-- updated_at: 2026-05-15T06:20:52.565Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT DISTINCT
    uod.equity_ucc,
    os.exch_order_no,
    os.client_id::varchar,
    os.product,
    os.segment
FROM eq_summary.order_summary os
JOIN mf_paytmmoney.user_onboarding_details uod
    ON os.client_id::varchar = uod.user_id::varchar
WHERE os.traded_qty > 0
  AND os.segment = 'E'
  AND os.product IN ('I', 'B', 'V')
  AND os.exch_order_no = '1000000017642364'
--  AND date(os.good_till_days_date) BETWEEN '2026-03-01' AND '2026-03-31';
