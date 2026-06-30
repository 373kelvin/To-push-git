-- Redash query export
-- id: 22504
-- name: New Query
-- created_at: 2026-05-15T06:24:17.050Z
-- updated_at: 2026-05-15T06:24:17.050Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select
--count(distinct(case when segment='E' and product not in ('I','B','V','F') and traded_qty>0 then exch_order_no end)) as Eq_orders,

count(distinct order_no)
from eq_summary.order_summary
where good_till_days_date::date between '2026-02-01' and '2026-02-28'
and segment = 'E'
and product not in ('I', 'B', 'V', 'F')
--and product_name != 'F'
--and product != 'MTF'
and traded_qty>0



select
--count(distinct(case when segment='E' and product not in ('I','B','V','F') and traded_qty>0 then exch_order_no end)) as Eq_orders,

count(distinct order_no)
from eq_summary.order_summary
where good_till_days_date::date between '2026-02-01' and '2026-02-28'
and segment = 'E'
and product not in ('I', 'B', 'V')
--and product_name != 'F'
and product_name not in  ('MTF')
and traded_qty>0



select
--count(distinct(case when segment='E' and product not in ('I','B','V','F') and traded_qty>0 then exch_order_no end)) as Eq_orders,

count(distinct order_no)
from eq_summary.order_summary
where good_till_days_date::date between '2026-02-01' and '2026-02-28'
and segment = 'E'
--and product not in ('I', 'B', 'V')
and product != 'F'
--and product_name not in  ('MTF')
and traded_qty>0


select
--count(distinct(case when segment='E' and product not in ('I','B','V','F') and traded_qty>0 then exch_order_no end)) as Eq_orders,

count(distinct order_no)
from eq_summary.order_summary
where good_till_days_date::date between '2026-02-01' and '2026-02-28'
and segment = 'E'
--and product not in ('I', 'B', 'V','F','T')
and product_name != 'MTF'
--and product_name not in  ('MTF')
and traded_qty>0
