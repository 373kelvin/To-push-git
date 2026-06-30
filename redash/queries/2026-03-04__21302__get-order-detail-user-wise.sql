-- Redash query export
-- id: 21302
-- name: get order detail user wise
-- created_at: 2026-03-04T10:13:38.839Z
-- updated_at: 2026-03-04T10:13:38.839Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select 
    client_id as user_id,
    to_char(date_trunc('month', exch_order_time), 'YYYY-MM') as trade_month,
    count(*) as order_count
from eq_summary.order_summary
where client_id = 1000042515
  and traded_qty > 0
group by client_id, date_trunc('month', exch_order_time)
order by trade_month;
