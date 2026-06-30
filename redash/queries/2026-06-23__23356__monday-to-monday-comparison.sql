-- Redash query export
-- id: 23356
-- name: monday to monday comparison
-- created_at: 2026-06-23T18:29:56.553Z
-- updated_at: 2026-06-23T18:30:16.011Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select
    date_part(hour, exch_order_time) as order_hour,
    count(distinct case when exch_order_time::date = '2026-06-15' then order_no end) as orders_15_jun,
    count(distinct case when exch_order_time::date = '2026-06-19' then order_no end) as orders_19_jun,
    count(distinct case when exch_order_time::date = '2026-06-22' then order_no end) as orders_22_jun
from eq_summary.order_summary
where traded_qty > 0
  and exch_order_time::date in ('2026-06-15', '2026-06-19', '2026-06-22')
group by 1
order by 1;
