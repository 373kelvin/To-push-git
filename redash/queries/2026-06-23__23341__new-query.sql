-- Redash query export
-- id: 23341
-- name: New Query
-- created_at: 2026-06-23T07:42:21.250Z
-- updated_at: 2026-06-23T07:42:21.250Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select exch_order_time::date ,status, reason_description ,count(order_no)  from eq_summary.order_summary 
   WHERE exch_order_time::date >= DATE_TRUNC('month', CURRENT_DATE)::date
      AND exch_order_time::date <= CURRENT_DATE
      --status = 'Cancelled'
      group by 1 ,2,3 order by 1 
      limit 1000
